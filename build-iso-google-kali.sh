#!/usr/bin/env bash
# =============================================================================
#  build-iso-google.sh — Custom Linux ISO Builder  (v3 — Google Edition)
#  Host:      Kali Linux (or Ubuntu 22.04 / Debian 12)
#  Base:      Ubuntu 22.04 LTS (Jammy) + XFCE4
#  Phone UI:  Qt Quick / QML shell  (LockScreen + HomeView-Google + PhoneShell)
#  Wallpaper: Dark geometric abstract (bundled via bundle-wallpaper.sh)
#  Apps:      Full Google / Android 16 suite — Search/Gemini, Chrome, Gmail,
#             Maps, YouTube, Drive, Photos, Play Store, Messages, Meet, Phone,
#             Contacts + Settings, Safety, Quick Share, Photo Picker,
#             Health Connect, Wallpaper & Style, Files, Assistant/Gemini,
#             Calendar, Keep, Translate, Docs
#  Extras:    Wine, Proton-GE, WireGuard, Python/GTK3 Settings Manager,
#             LightDM custom greeter
#
#  Usage:
#    chmod +x build-iso-google.sh
#    sudo bash build-iso-google.sh [--output my-linux.iso]
#
#  Files needed in same directory:
#    wallpaper.jpg            (run bundle-wallpaper.sh first)
#    build-iso-google.sh      (this file)
#
#  Kali-specific notes:
#    - Kali ships debootstrap but may need the Ubuntu keyring
#    - Script auto-installs all missing host deps via apt-get
#    - If running inside Kali VM, allocate ≥25 GB disk + ≥4 GB RAM
# =============================================================================
set -euo pipefail
IFS=$'\n\t'

RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'
CYAN='\033[0;36m'; BOLD='\033[1m'; NC='\033[0m'
info()  { echo -e "${CYAN}[INFO]${NC}  $*"; }
ok()    { echo -e "${GREEN}[ OK ]${NC}  $*"; }
warn()  { echo -e "${YELLOW}[WARN]${NC}  $*"; }
die()   { echo -e "${RED}[ERR ]${NC}  $*" >&2; exit 1; }
step()  { echo -e "\n${BOLD}━━━  $* ${NC}"; }

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WORK_DIR="${SCRIPT_DIR}/iso-workdir"
CHROOT="${WORK_DIR}/chroot"
ISO_STAGE="${WORK_DIR}/iso-stage"
OUTPUT_ISO="${SCRIPT_DIR}/custom-linux-google.iso"
WALLPAPER_SRC="${SCRIPT_DIR}/wallpaper.jpg"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --output|-o) OUTPUT_ISO="$2"; shift 2 ;;
    --wallpaper) WALLPAPER_SRC="$2"; shift 2 ;;
    --help|-h) echo "Usage: sudo bash build-iso.sh [--output path.iso] [--wallpaper img.jpg]"; exit 0 ;;
    *) die "Unknown argument: $1" ;;
  esac
done

[[ $EUID -eq 0 ]] || die "Run as root: sudo bash build-iso.sh"
[[ -f "$WALLPAPER_SRC" ]] || die "Wallpaper not found: ${WALLPAPER_SRC}  — run bundle-wallpaper.sh first"

HOST_DEPS=(debootstrap squashfs-tools xorriso grub-pc-bin grub-efi-amd64-bin mtools wget curl python3)
MISSING=()
for d in "${HOST_DEPS[@]}"; do command -v "$d" &>/dev/null || dpkg -l "$d" &>/dev/null || MISSING+=("$d"); done
if [[ ${#MISSING[@]} -gt 0 ]]; then
  info "Installing host deps: ${MISSING[*]}"
  apt-get update -qq && apt-get install -y "${MISSING[@]}"
fi

# ── Kali: install Ubuntu archive keyring so debootstrap can verify packages ──
if grep -qi kali /etc/os-release 2>/dev/null; then
  info "Kali host detected — installing Ubuntu keyring for debootstrap"
  apt-get install -y ubuntu-keyring 2>/dev/null || {
    # Fallback: fetch keyring manually
    warn "ubuntu-keyring not in apt — fetching manually"
    wget -qO /tmp/ubuntu-keyring.deb \
      "http://archive.ubuntu.com/ubuntu/pool/main/u/ubuntu-keyring/ubuntu-keyring_2021.03.26_all.deb" \
      && dpkg -i /tmp/ubuntu-keyring.deb && rm /tmp/ubuntu-keyring.deb || true
  }
  # Add Ubuntu signing key to debootstrap keyring location
  UBUNTU_KEY="/usr/share/keyrings/ubuntu-archive-keyring.gpg"
  if [[ ! -f "$UBUNTU_KEY" ]]; then
    warn "Ubuntu keyring not found at ${UBUNTU_KEY} — attempting gpg import"
    gpg --no-default-keyring \
        --keyring gnupg-ring:"${UBUNTU_KEY}" \
        --keyserver hkp://keyserver.ubuntu.com:80 \
        --recv-keys 3B4FE6ACC0B21F32 871920D1991BC93C 2>/dev/null || true
    chmod 644 "${UBUNTU_KEY}" 2>/dev/null || true
  fi
  ok "Ubuntu keyring ready"
fi

_cleanup() {
  for mp in dev/pts dev proc sys run; do
    mountpoint -q "${CHROOT}/${mp}" && umount -lf "${CHROOT}/${mp}" 2>/dev/null || true
  done
}
trap _cleanup EXIT INT TERM

# =============================================================================
step "PHASE 1 — Workspace"
mkdir -p "${CHROOT}" "${ISO_STAGE}/boot/grub" "${ISO_STAGE}/live"
ok "Workspace at ${WORK_DIR}"

# =============================================================================
step "PHASE 2 — Debootstrap Ubuntu 22.04 base"
if [[ ! -f "${CHROOT}/etc/os-release" ]]; then
  # Use explicit keyring path so it works on both Kali and Ubuntu hosts
  KEYRING_FLAG=""
  if [[ -f "/usr/share/keyrings/ubuntu-archive-keyring.gpg" ]]; then
    KEYRING_FLAG="--keyring=/usr/share/keyrings/ubuntu-archive-keyring.gpg"
  fi
  debootstrap --arch=amd64 ${KEYRING_FLAG} jammy "${CHROOT}" \
    http://archive.ubuntu.com/ubuntu && ok "Debootstrap done"
else
  ok "Chroot exists — skipping debootstrap"
fi

for mp in dev dev/pts proc sys; do
  mountpoint -q "${CHROOT}/${mp}" || mount --bind "/${mp}" "${CHROOT}/${mp}"
done
cp /etc/resolv.conf "${CHROOT}/etc/resolv.conf"

# =============================================================================
step "PHASE 3 — Package installation"
cat > "${CHROOT}/etc/apt/sources.list" <<'SOURCES'
deb http://archive.ubuntu.com/ubuntu jammy           main restricted universe multiverse
deb http://archive.ubuntu.com/ubuntu jammy-updates   main restricted universe multiverse
deb http://archive.ubuntu.com/ubuntu jammy-security  main restricted universe multiverse
SOURCES

chroot "${CHROOT}" /bin/bash -s <<'CHROOTEOF'
set -e
export DEBIAN_FRONTEND=noninteractive LANG=C
apt-get update -qq

apt-get install -y --no-install-recommends \
  linux-image-generic live-boot systemd systemd-sysv grub-pc grub-efi-amd64 shim-signed

apt-get install -y \
  sudo locales tzdata bash-completion network-manager dbus curl wget git ca-certificates \
  apt-transport-https gnupg lsb-release software-properties-common

locale-gen en_US.UTF-8 && update-locale LANG=en_US.UTF-8

# XFCE4
apt-get install -y --no-install-recommends \
  xorg xinit xfce4 xfce4-goodies xfce4-settings xfce4-session \
  xfwm4 xfdesktop4 xfce4-panel xfce4-terminal xfce4-notifyd \
  xfce4-screenshooter xfce4-taskmanager \
  lightdm lightdm-gtk-greeter lightdm-gtk-greeter-settings \
  thunar thunar-archive-plugin gvfs gvfs-backends mousepad ristretto

# Audio
apt-get install -y pulseaudio pavucontrol alsa-utils

# Themes + Fonts
apt-get install -y papirus-icon-theme greybird-gtk-theme \
  fonts-noto fonts-noto-color-emoji fonts-firacode qt5ct qt5-style-plugins

# Qt5 / QML runtime — Phone Shell
apt-get install -y \
  qml-module-qtquick2 qml-module-qtquick-controls2 qml-module-qtquick-layouts \
  qml-module-qtquick-window2 qt5-qmake qtdeclarative5-dev qtbase5-dev \
  libqt5quick5 libqt5qml5 qmlscene

# Browser (web-app shortcuts)
apt-get install -y chromium-browser || apt-get install -y chromium

# Discord
wget -qO /tmp/discord.deb "https://discord.com/api/download?platform=linux&format=deb" \
  && dpkg -i /tmp/discord.deb || true
apt-get install -f -y && rm -f /tmp/discord.deb

# WireGuard
apt-get install -y wireguard wireguard-tools resolvconf

# Wine stable
dpkg --add-architecture i386
curl -fsSL https://dl.winehq.org/wine-builds/winehq.key | gpg --dearmor -o /etc/apt/trusted.gpg.d/winehq.gpg
echo 'deb [arch=amd64,i386] https://dl.winehq.org/wine-builds/ubuntu/ jammy main' > /etc/apt/sources.list.d/winehq.list
apt-get update -qq
apt-get install -y --install-recommends winehq-stable winetricks

# Proton-GE
PROTON_TAG="GE-Proton9-20"
mkdir -p /opt/proton-ge
wget -qO /tmp/proton-ge.tar.gz \
  "https://github.com/GloriousEggroll/proton-ge-custom/releases/download/${PROTON_TAG}/${PROTON_TAG}.tar.gz" \
  && tar -xzf /tmp/proton-ge.tar.gz -C /opt/proton-ge && rm /tmp/proton-ge.tar.gz \
  || echo "[WARN] Proton-GE skipped"

# Messaging + dialer
apt-get install -y geary gnome-contacts || true
apt-get install -y gnome-phone-manager  || true

# Python + GTK
apt-get install -y python3 python3-gi python3-gi-cairo gir1.2-gtk-3.0 gir1.2-gdkpixbuf-2.0 \
  xdg-utils desktop-file-utils

# Utilities
apt-get install -y htop neofetch unzip p7zip-full

# Live user
useradd -m -s /bin/bash -G sudo,audio,video,plugdev,netdev liveuser
echo 'liveuser:live' | chpasswd
echo '%sudo ALL=(ALL) NOPASSWD:ALL' >> /etc/sudoers

apt-get clean && rm -rf /var/lib/apt/lists/* /tmp/*.deb
CHROOTEOF
ok "All packages installed"

# =============================================================================
step "PHASE 4 — Wallpaper, LightDM, XFCE skel"
BG_DIR="${CHROOT}/usr/share/backgrounds/custom"
mkdir -p "${BG_DIR}"
cp "${WALLPAPER_SRC}" "${BG_DIR}/default-wallpaper.jpg"
ok "Wallpaper installed"

cat > "${CHROOT}/etc/lightdm/lightdm-gtk-greeter.conf" <<'EOF'
[greeter]
background         = /usr/share/backgrounds/custom/default-wallpaper.jpg
theme-name         = Greybird-dark
icon-theme-name    = Papirus-Dark
font-name          = Noto Sans 10
xft-dpi            = 96
show-clock         = true
clock-format       = %H:%M  ·  %A %d %B
indicators         = ~host;~spacer;~clock;~spacer;~power
EOF

SKEL="${CHROOT}/etc/skel/.config/xfce4/xfconf/xfce-perchannel-xml"
mkdir -p "${SKEL}"

cat > "${SKEL}/xfce4-desktop.xml" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xfce4-desktop" version="1.0">
  <property name="backdrop" type="empty">
    <property name="screen0" type="empty">
      <property name="monitorVirtual1" type="empty">
        <property name="workspace0" type="empty">
          <property name="color-style" type="int"    value="0"/>
          <property name="image-style" type="int"    value="5"/>
          <property name="last-image"  type="string" value="/usr/share/backgrounds/custom/default-wallpaper.jpg"/>
        </property>
      </property>
    </property>
  </property>
</channel>
EOF

cat > "${SKEL}/xfwm4.xml" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xfwm4" version="1.0">
  <property name="general" type="empty">
    <property name="theme"           type="string" value="Greybird-dark"/>
    <property name="title_font"      type="string" value="Fira Code Bold 9"/>
    <property name="use_compositing" type="bool"   value="true"/>
    <property name="frame_opacity"   type="int"    value="80"/>
  </property>
</channel>
EOF

cat > "${SKEL}/xsettings.xml" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xsettings" version="1.0">
  <property name="Net" type="empty">
    <property name="ThemeName"     type="string" value="Greybird-dark"/>
    <property name="IconThemeName" type="string" value="Papirus-Dark"/>
  </property>
  <property name="Gtk" type="empty">
    <property name="FontName"          type="string" value="Noto Sans 10"/>
    <property name="MonospaceFontName" type="string" value="Fira Code 10"/>
  </property>
</channel>
EOF

cat > "${SKEL}/xfce4-panel.xml" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xfce4-panel" version="1.0">
  <property name="configver" type="int" value="2"/>
  <property name="panels" type="array">
    <value type="int" value="1"/>
    <property name="panel-1" type="empty">
      <property name="position"        type="string" value="p=8;x=0;y=0"/>
      <property name="length"          type="uint"   value="100"/>
      <property name="position-locked" type="bool"   value="true"/>
      <property name="size"            type="uint"   value="38"/>
      <property name="background-style" type="uint"  value="1"/>
      <property name="background-color" type="string" value="#12121eee"/>
      <property name="plugin-ids" type="array">
        <value type="int" value="1"/><value type="int" value="2"/>
        <value type="int" value="3"/><value type="int" value="4"/>
        <value type="int" value="5"/>
      </property>
    </property>
  </property>
  <property name="plugins" type="empty">
    <property name="plugin-1" type="string" value="applicationsmenu"/>
    <property name="plugin-2" type="string" value="separator">
      <property name="expand" type="bool" value="true"/>
      <property name="style"  type="uint" value="0"/>
    </property>
    <property name="plugin-3" type="string" value="tasklist"><property name="grouping" type="uint" value="1"/></property>
    <property name="plugin-4" type="string" value="systray"/>
    <property name="plugin-5" type="string" value="clock"><property name="digital-format" type="string" value="%H:%M  %a %b %d"/></property>
  </property>
</channel>
EOF

cp -rT "${CHROOT}/etc/skel" "${CHROOT}/home/liveuser"
chroot "${CHROOT}" chown -R liveuser:liveuser /home/liveuser
ok "XFCE skel + LightDM configured"

# =============================================================================
step "PHASE 5 — Desktop shortcuts"
APPS="${CHROOT}/usr/share/applications"
SKEL_DT="${CHROOT}/etc/skel/Desktop"
USER_DT="${CHROOT}/home/liveuser/Desktop"
mkdir -p "${SKEL_DT}" "${USER_DT}"

write_desktop() {
  local label="$1" fname="$2"; shift 2
  printf '%s\n' "$@" > "${APPS}/${fname}"
  cp "${APPS}/${fname}" "${SKEL_DT}/${fname}"
  cp "${APPS}/${fname}" "${USER_DT}/${fname}"
  chmod +x "${SKEL_DT}/${fname}" "${USER_DT}/${fname}"
  ok "  ✓ ${label}"
}

# ── Google Core Apps ──────────────────────────────────────────────────────────
write_desktop "Google Search" "google-search.desktop" \
  "[Desktop Entry]" "Type=Application" "Name=Google Search" "Comment=Search & Gemini AI" \
  "Exec=chromium-browser --app=https://www.google.com --class=GoogleSearch" \
  "Icon=/usr/share/icons/custom/google-search.svg" "Categories=Network;" "StartupWMClass=GoogleSearch"

write_desktop "Chrome" "google-chrome.desktop" \
  "[Desktop Entry]" "Type=Application" "Name=Chrome" "Comment=Google Chrome Browser" \
  "Exec=chromium-browser" \
  "Icon=/usr/share/icons/custom/chrome.svg" "Categories=Network;WebBrowser;" "StartupWMClass=Chromium-browser"

write_desktop "Gmail" "gmail.desktop" \
  "[Desktop Entry]" "Type=Application" "Name=Gmail" "Comment=Google Email" \
  "Exec=chromium-browser --app=https://mail.google.com --class=Gmail" \
  "Icon=/usr/share/icons/custom/gmail.svg" "Categories=Network;Email;" "StartupWMClass=Gmail"

write_desktop "Google Maps" "google-maps.desktop" \
  "[Desktop Entry]" "Type=Application" "Name=Maps" "Comment=Navigation and Maps" \
  "Exec=chromium-browser --app=https://maps.google.com --class=GoogleMaps" \
  "Icon=/usr/share/icons/custom/maps.svg" "Categories=Network;Geography;" "StartupWMClass=GoogleMaps"

write_desktop "YouTube" "youtube.desktop" \
  "[Desktop Entry]" "Type=Application" "Name=YouTube" "Comment=Video Streaming" \
  "Exec=chromium-browser --app=https://www.youtube.com --class=YouTube" \
  "Icon=/usr/share/icons/custom/youtube.svg" "Categories=AudioVideo;Video;Network;" "StartupWMClass=YouTube"

write_desktop "Google Drive" "google-drive.desktop" \
  "[Desktop Entry]" "Type=Application" "Name=Drive" "Comment=Cloud Storage and Files" \
  "Exec=chromium-browser --app=https://drive.google.com --class=GoogleDrive" \
  "Icon=/usr/share/icons/custom/drive.svg" "Categories=Network;FileManager;" "StartupWMClass=GoogleDrive"

write_desktop "Google Photos" "google-photos.desktop" \
  "[Desktop Entry]" "Type=Application" "Name=Photos" "Comment=Photo Gallery and Backup" \
  "Exec=chromium-browser --app=https://photos.google.com --class=GooglePhotos" \
  "Icon=/usr/share/icons/custom/photos.svg" "Categories=Graphics;Photography;" "StartupWMClass=GooglePhotos"

write_desktop "Play Store" "google-play.desktop" \
  "[Desktop Entry]" "Type=Application" "Name=Play Store" "Comment=App Marketplace" \
  "Exec=chromium-browser --app=https://play.google.com/store --class=PlayStore" \
  "Icon=/usr/share/icons/custom/play-store.svg" "Categories=Network;" "StartupWMClass=PlayStore"

write_desktop "Google Messages" "google-messages.desktop" \
  "[Desktop Entry]" "Type=Application" "Name=Messages" "Comment=SMS and RCS Messaging" \
  "Exec=chromium-browser --app=https://messages.google.com/web --class=GoogleMessages" \
  "Icon=/usr/share/icons/custom/messages.svg" "Categories=Network;InstantMessaging;" "StartupWMClass=GoogleMessages"

write_desktop "Google Meet" "google-meet.desktop" \
  "[Desktop Entry]" "Type=Application" "Name=Meet" "Comment=Video Calls" \
  "Exec=chromium-browser --app=https://meet.google.com --class=GoogleMeet" \
  "Icon=/usr/share/icons/custom/meet.svg" "Categories=Network;VideoConference;" "StartupWMClass=GoogleMeet"

write_desktop "Phone" "google-phone.desktop" \
  "[Desktop Entry]" "Type=Application" "Name=Phone" "Comment=Make and Receive Calls" \
  "Exec=gnome-calls" \
  "Icon=/usr/share/icons/custom/phone.svg" "Categories=Communication;Telephony;"

write_desktop "Contacts" "google-contacts.desktop" \
  "[Desktop Entry]" "Type=Application" "Name=Contacts" "Comment=Google Contacts" \
  "Exec=chromium-browser --app=https://contacts.google.com --class=GoogleContacts" \
  "Icon=/usr/share/icons/custom/contacts.svg" "Categories=Network;ContactManagement;" "StartupWMClass=GoogleContacts"

# ── Android 16 System Apps ────────────────────────────────────────────────────
write_desktop "Settings" "os-settings.desktop" \
  "[Desktop Entry]" "Type=Application" "Name=Settings" \
  "Comment=Privacy, notifications, color customization" \
  "Exec=python3 /usr/local/bin/os-settings-manager.py" \
  "Icon=/usr/share/icons/custom/settings.svg" "Categories=Settings;DesktopSettings;"

write_desktop "Safety" "safety-center.desktop" \
  "[Desktop Entry]" "Type=Application" "Name=Safety" "Comment=Safety Center and Emergency" \
  "Exec=chromium-browser --app=https://safety.google --class=SafetyCenter" \
  "Icon=/usr/share/icons/custom/safety.svg" "Categories=System;"

write_desktop "Quick Share" "quick-share.desktop" \
  "[Desktop Entry]" "Type=Application" "Name=Quick Share" "Comment=Share files between devices" \
  "Exec=chromium-browser --app=https://android.com/better-together/quick-share-app --class=QuickShare" \
  "Icon=/usr/share/icons/custom/quick-share.svg" "Categories=System;FileTransfer;"

write_desktop "Photo Picker" "photo-picker.desktop" \
  "[Desktop Entry]" "Type=Application" "Name=Photo Picker" "Comment=Improved system photo selection" \
  "Exec=chromium-browser --app=https://photos.google.com --class=PhotoPicker" \
  "Icon=/usr/share/icons/custom/photo-picker.svg" "Categories=Graphics;Photography;"

write_desktop "Health Connect" "health-connect.desktop" \
  "[Desktop Entry]" "Type=Application" "Name=Health" "Comment=Health and Fitness Permissions" \
  "Exec=chromium-browser --app=https://health.google --class=HealthConnect" \
  "Icon=/usr/share/icons/custom/health.svg" "Categories=Science;Medical;"

write_desktop "Wallpaper Style" "wallpaper-style.desktop" \
  "[Desktop Entry]" "Type=Application" "Name=Wallpaper & Style" \
  "Comment=Material 3 themes and icon customization" \
  "Exec=python3 /usr/local/bin/os-settings-manager.py" \
  "Icon=/usr/share/icons/custom/wallpaper-style.svg" "Categories=Settings;"

write_desktop "Phone UI" "phone-ui.desktop" \
  "[Desktop Entry]" "Type=Application" "Name=Phone UI" \
  "Comment=Switch to Google phone home screen" \
  "Exec=qmlscene /usr/share/phone-shell/PhoneShell.qml" \
  "Icon=/usr/share/icons/custom/phone-ui.svg" "Categories=System;"

# ── SVG Icons ─────────────────────────────────────────────────────────────────
ICON_DIR="${CHROOT}/usr/share/icons/custom"; mkdir -p "${ICON_DIR}"

# Google Search
cat > "${ICON_DIR}/google-search.svg" <<'SVG'
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 48 48">
  <rect width="48" height="48" rx="10" fill="#fff"/>
  <text x="6" y="32" font-size="22" font-family="Arial,sans-serif" font-weight="bold">
    <tspan fill="#4285F4">G</tspan><tspan fill="#EA4335">o</tspan><tspan fill="#FBBC04">o</tspan><tspan fill="#4285F4">g</tspan><tspan fill="#34A853">l</tspan><tspan fill="#EA4335">e</tspan>
  </text>
</svg>
SVG

# Chrome
cat > "${ICON_DIR}/chrome.svg" <<'SVG'
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 48 48">
  <rect width="48" height="48" rx="10" fill="#fff"/>
  <circle cx="24" cy="24" r="16" fill="none" stroke="#EA4335" stroke-width="8"/>
  <circle cx="24" cy="24" r="10" fill="none" stroke="#FBBC04" stroke-width="4" stroke-dasharray="18 44" stroke-dashoffset="0"/>
  <circle cx="24" cy="24" r="8" fill="#4285F4"/>
  <circle cx="24" cy="24" r="5" fill="#fff"/>
</svg>
SVG

# Gmail
cat > "${ICON_DIR}/gmail.svg" <<'SVG'
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 48 48">
  <rect width="48" height="48" rx="10" fill="#fff"/>
  <rect x="6" y="12" width="36" height="24" rx="2" fill="#EA4335"/>
  <polyline points="6,14 24,28 42,14" fill="none" stroke="#fff" stroke-width="2.5"/>
</svg>
SVG

# Maps
cat > "${ICON_DIR}/maps.svg" <<'SVG'
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 48 48">
  <rect width="48" height="48" rx="10" fill="#34A853"/>
  <circle cx="24" cy="20" r="8" fill="#fff"/>
  <circle cx="24" cy="20" r="4" fill="#34A853"/>
  <path d="M24 28 L24 40" stroke="#fff" stroke-width="3" stroke-linecap="round"/>
</svg>
SVG

# YouTube
cat > "${ICON_DIR}/youtube.svg" <<'SVG'
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 48 48">
  <rect width="48" height="48" rx="10" fill="#FF0000"/>
  <polygon points="20,14 36,24 20,34" fill="white"/>
</svg>
SVG

# Drive
cat > "${ICON_DIR}/drive.svg" <<'SVG'
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 48 48">
  <rect width="48" height="48" rx="10" fill="#fff"/>
  <polygon points="24,8 40,38 8,38" fill="none" stroke="#4285F4" stroke-width="4" stroke-linejoin="round"/>
  <polygon points="8,38 16,24 24,38" fill="#FBBC04"/>
  <polygon points="24,38 40,38 32,24" fill="#34A853"/>
  <polygon points="16,24 32,24 24,8" fill="#EA4335"/>
</svg>
SVG

# Photos
cat > "${ICON_DIR}/photos.svg" <<'SVG'
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 48 48">
  <rect width="48" height="48" rx="10" fill="#fff"/>
  <circle cx="24" cy="18" r="6" fill="#EA4335"/>
  <circle cx="30" cy="28" r="6" fill="#FBBC04"/>
  <circle cx="18" cy="28" r="6" fill="#4285F4"/>
</svg>
SVG

# Play Store
cat > "${ICON_DIR}/play-store.svg" <<'SVG'
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 48 48">
  <rect width="48" height="48" rx="10" fill="#fff"/>
  <polygon points="12,8 36,24 12,40" fill="#01875F"/>
  <polygon points="12,8 24,20 12,32" fill="#34A853"/>
</svg>
SVG

# Messages
cat > "${ICON_DIR}/messages.svg" <<'SVG'
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 48 48">
  <rect width="48" height="48" rx="10" fill="#1A73E8"/>
  <path d="M10 12 h28 a4 4 0 0 1 4 4 v14 a4 4 0 0 1 -4 4 h-16 l-8 6 v-6 h-4 a4 4 0 0 1 -4 -4 v-14 a4 4 0 0 1 4 -4z" fill="#fff"/>
</svg>
SVG

# Meet
cat > "${ICON_DIR}/meet.svg" <<'SVG'
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 48 48">
  <rect width="48" height="48" rx="10" fill="#00897B"/>
  <rect x="8" y="14" width="24" height="18" rx="3" fill="#fff"/>
  <polygon points="32,20 42,14 42,34 32,28" fill="#fff"/>
</svg>
SVG

# Phone
cat > "${ICON_DIR}/phone.svg" <<'SVG'
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 48 48">
  <rect width="48" height="48" rx="10" fill="#34A853"/>
  <path d="M15 10 h6 l3 8 -4 2 c2 5 6 9 11 11 l2-4 8 3 v6 c-12 2-28-14-26-26z" fill="#fff"/>
</svg>
SVG

# Contacts
cat > "${ICON_DIR}/contacts.svg" <<'SVG'
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 48 48">
  <rect width="48" height="48" rx="10" fill="#4285F4"/>
  <circle cx="24" cy="18" r="8" fill="#fff"/>
  <path d="M8 42 c0-9 7-14 16-14 s16 5 16 14" fill="#fff"/>
</svg>
SVG

# Settings
cat > "${ICON_DIR}/settings.svg" <<'SVG'
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 48 48">
  <rect width="48" height="48" rx="10" fill="#5F6368"/>
  <circle cx="24" cy="24" r="7" fill="none" stroke="#fff" stroke-width="3"/>
  <path d="M24 6 v6 M24 36 v6 M6 24 h6 M36 24 h6 M10 10 l4 4 M34 34 l4 4 M38 10 l-4 4 M14 34 l-4 4" stroke="#fff" stroke-width="3" stroke-linecap="round"/>
</svg>
SVG

# Safety
cat > "${ICON_DIR}/safety.svg" <<'SVG'
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 48 48">
  <rect width="48" height="48" rx="10" fill="#D93025"/>
  <path d="M24 6 L38 12 v14 c0 9-7 14-14 16 c-7-2-14-7-14-16 v-14z" fill="#fff"/>
  <text x="19" y="31" font-size="14" font-weight="bold" fill="#D93025">!</text>
</svg>
SVG

# Quick Share
cat > "${ICON_DIR}/quick-share.svg" <<'SVG'
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 48 48">
  <rect width="48" height="48" rx="10" fill="#1A73E8"/>
  <circle cx="14" cy="24" r="5" fill="#fff"/>
  <circle cx="34" cy="14" r="5" fill="#fff"/>
  <circle cx="34" cy="34" r="5" fill="#fff"/>
  <line x1="18" y1="22" x2="30" y2="16" stroke="#fff" stroke-width="2.5"/>
  <line x1="18" y1="26" x2="30" y2="32" stroke="#fff" stroke-width="2.5"/>
</svg>
SVG

# Photo Picker
cat > "${ICON_DIR}/photo-picker.svg" <<'SVG'
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 48 48">
  <rect width="48" height="48" rx="10" fill="#F29900"/>
  <rect x="8" y="14" width="32" height="22" rx="3" fill="#fff"/>
  <circle cx="18" cy="22" r="4" fill="#F29900"/>
  <polygon points="8,36 20,24 28,32 34,26 40,36" fill="#F29900"/>
</svg>
SVG

# Health
cat > "${ICON_DIR}/health.svg" <<'SVG'
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 48 48">
  <rect width="48" height="48" rx="10" fill="#EA4335"/>
  <path d="M24 38 C24 38 8 28 8 18 a8 8 0 0 1 16-2 a8 8 0 0 1 16 2 c0 10-16 20-16 20z" fill="#fff"/>
</svg>
SVG

# Wallpaper & Style
cat > "${ICON_DIR}/wallpaper-style.svg" <<'SVG'
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 48 48">
  <rect width="48" height="48" rx="10" fill="#8430CE"/>
  <circle cx="16" cy="24" r="6" fill="#fff" opacity="0.9"/>
  <circle cx="32" cy="16" r="6" fill="#FBBC04" opacity="0.9"/>
  <circle cx="32" cy="32" r="6" fill="#EA4335" opacity="0.9"/>
</svg>
SVG

# Phone UI launcher
cat > "${ICON_DIR}/phone-ui.svg" <<'SVG'
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 48 48">
  <rect width="48" height="48" rx="10" fill="#1a1a2e"/>
  <rect x="14" y="6" width="20" height="36" rx="4" fill="none" stroke="#4285F4" stroke-width="2"/>
  <rect x="18" y="38" width="12" height="2" rx="1" fill="#4285F4"/>
  <circle cx="24" cy="10" r="1.5" fill="#4285F4"/>
</svg>
SVG

chroot "${CHROOT}" chown -R liveuser:liveuser /home/liveuser/Desktop
ok "All desktop shortcuts installed"

# =============================================================================
step "PHASE 6 — QML Phone Shell (LockScreen + HomeView + PhoneShell)"
QML_DIR="${CHROOT}/usr/share/phone-shell"
mkdir -p "${QML_DIR}"

# ── LockScreen.qml ────────────────────────────────────────────────────────────
cat > "${QML_DIR}/LockScreen.qml" <<'QMLEOF'
import QtQuick 2.15
import QtQuick.Controls 2.15
import QtQuick.Layouts 1.15

Item {
    id: lockScreen
    width: parent ? parent.width : 390
    height: parent ? parent.height : 844
    signal unlocked()

    property string currentTime: Qt.formatTime(new Date(), "h:mm")
    property string currentAmPm: Qt.formatTime(new Date(), "ap")
    property string currentDate: Qt.formatDateTime(new Date(), "dddd, MMMM d")

    Timer { interval: 1000; repeat: true; running: true
        onTriggered: {
            lockScreen.currentTime = Qt.formatTime(new Date(), "h:mm")
            lockScreen.currentAmPm = Qt.formatTime(new Date(), "ap")
            lockScreen.currentDate = Qt.formatDateTime(new Date(), "dddd, MMMM d")
        }
    }

    Image { anchors.fill: parent; source: "file:///usr/share/backgrounds/custom/default-wallpaper.jpg"; fillMode: Image.PreserveAspectCrop; smooth: true }
    Rectangle { anchors.fill: parent; color: "#000"; opacity: 0.38 }

    Row {
        anchors { top: parent.top; left: parent.left; right: parent.right; topMargin: 14 }
        leftPadding: 22; rightPadding: 22; height: 28
        Text { text: lockScreen.currentTime; color: "#fff"; font { pixelSize: 14; weight: Font.Medium } }
        Item { width: lockScreen.width - 44 - 80; height: 1 }
        Row { spacing: 10; anchors.verticalCenter: parent.verticalCenter
            Text { text: "WiFi"; color: "#ccddff"; font.pixelSize: 11 }
            Text { text: "\uD83D\uDD0B"; font.pixelSize: 13 }
        }
    }

    Column {
        anchors { top: parent.top; topMargin: 80; horizontalCenter: parent.horizontalCenter }
        spacing: 8
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            Text { id: bigTime; text: lockScreen.currentTime; color: "#fff"; font { pixelSize: 82; weight: Font.Bold } }
            Text { text: " " + lockScreen.currentAmPm; color: "rgba(255,255,255,0.62)"; font { pixelSize: 26; weight: Font.Light }; anchors.bottom: bigTime.bottom; anchors.bottomMargin: 14 }
        }
        Text { text: lockScreen.currentDate; color: "#64b4ff"; font.pixelSize: 17; anchors.horizontalCenter: parent.horizontalCenter }
    }

    Column {
        anchors { top: parent.top; topMargin: 240; left: parent.left; right: parent.right }
        spacing: 10; leftPadding: 18; rightPadding: 18
        Repeater {
            model: ListModel {
                ListElement { nApp:"Mail";     nMsg:"You have 3 new messages";       nTime:"2m ago";  nIcon:"\u2709" }
                ListElement { nApp:"Messages"; nMsg:"Hey! Are we still on tonight?"; nTime:"5m ago";  nIcon:"\uD83D\uDCAC" }
                ListElement { nApp:"Calendar"; nMsg:"Meeting in 30 minutes";         nTime:"10m ago"; nIcon:"\uD83D\uDCC5" }
            }
            delegate: Rectangle {
                width: lockScreen.width - 36; height: 64; radius: 18
                color: Qt.rgba(0.06,0.08,0.18,0.82); border.color: Qt.rgba(1,1,1,0.10); border.width: 1
                RowLayout { anchors { fill: parent; margins: 14 }; spacing: 12
                    Rectangle {
                        width: 36; height: 36; radius: 10
                        color: Qt.rgba(0.20,0.40,0.86,0.35); border.color: Qt.rgba(0.39,0.59,1.0,0.30); border.width: 1
                        Text { anchors.centerIn: parent; text: model.nIcon; font.pixelSize: 16 }
                    }
                    ColumnLayout { Layout.fillWidth: true; spacing: 2
                        Text { text: model.nApp;  color: "#e8eaf6"; font { pixelSize: 13; weight: Font.SemiBold } }
                        Text { text: model.nMsg;  color: "#8892b0"; font.pixelSize: 12; elide: Text.ElideRight; Layout.fillWidth: true }
                    }
                    Text { text: model.nTime; color: "#606880"; font.pixelSize: 11 }
                }
            }
        }
    }

    Item {
        id: slideArea
        anchors { bottom: parent.bottom; bottomMargin: 44; left: parent.left; right: parent.right; leftMargin: 24; rightMargin: 24 }
        height: 56
        Rectangle { anchors.fill: parent; radius: 28; color: Qt.rgba(1,1,1,0.08); border.color: Qt.rgba(1,1,1,0.14); border.width: 1 }
        Text { anchors.centerIn: parent; text: "Slide to Unlock"; color: "rgba(255,255,255,0.50)"; font.pixelSize: 15 }
        Rectangle {
            id: knob; x: 6; y: 7; width: 42; height: 42; radius: 21; color: "#64b4ff"
            Text { anchors.centerIn: parent; text: "\u203A"; color: "#fff"; font { pixelSize: 28; weight: Font.Bold } }
            Behavior on x { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
            MouseArea {
                anchors.fill: parent
                drag.target: knob; drag.axis: Drag.XAxis
                drag.minimumX: 6; drag.maximumX: slideArea.width - knob.width - 6
                onReleased: { if (knob.x > slideArea.width * 0.65) lockScreen.unlocked(); knob.x = 6 }
            }
        }
    }

    Rectangle { anchors { bottom: parent.bottom; bottomMargin: 10; horizontalCenter: parent.horizontalCenter }; width: 80; height: 4; radius: 2; color: "rgba(255,255,255,0.30)" }
}
QMLEOF

# ── HomeView.qml ──────────────────────────────────────────────────────────────
cat > "${QML_DIR}/HomeView.qml" <<'QMLEOF'
import QtQuick 2.15
import QtQuick.Controls 2.15
import QtQuick.Layouts 1.15

Item {
    id: homeView
    width: parent ? parent.width : 390
    height: parent ? parent.height : 844
    signal appLaunched(string appName, string execPath)
    signal returnToLock()

    property real   cpuUsage:    42.0
    property real   ramUsage:    61.0
    property string weatherTemp: "72\u00B0"
    property string weatherDesc: "Partly Cloudy"
    property string weatherCity: "San Francisco"
    property int    batteryPct:  20

    Timer { interval: 2000; repeat: true; running: true
        onTriggered: { homeView.cpuUsage = Math.round(20+Math.random()*60); homeView.ramUsage = Math.round(45+Math.random()*40) }
    }
    Timer { interval: 1000; repeat: true; running: true
        onTriggered: topClock.text = Qt.formatTime(new Date(),"hh:mm")
    }

    // Page state
    property int currentPage: 0

    // Page 0 — Google Core
    ListModel {
        id: googleApps
        ListElement { appName:"Search";    appSub:"& Gemini";   iconChar:"\uD83D\uDD0D"; iconColor:"#4285F4"; execPath:"https://www.google.com"                    }
        ListElement { appName:"Chrome";    appSub:"Browser";    iconChar:"\uD83C\uDF10"; iconColor:"#1a73e8"; execPath:"/usr/bin/chromium-browser"                 }
        ListElement { appName:"Gmail";     appSub:"Email";      iconChar:"\u2709";        iconColor:"#EA4335"; execPath:"https://mail.google.com"                   }
        ListElement { appName:"Maps";      appSub:"Navigation"; iconChar:"\uD83D\uDDFA"; iconColor:"#34A853"; execPath:"https://maps.google.com"                   }
        ListElement { appName:"YouTube";   appSub:"Video";      iconChar:"\u25B6";        iconColor:"#FF0000"; execPath:"https://www.youtube.com"                   }
        ListElement { appName:"Drive";     appSub:"& Files";    iconChar:"\uD83D\uDCC2"; iconColor:"#0F9D58"; execPath:"https://drive.google.com"                  }
        ListElement { appName:"Photos";    appSub:"Gallery";    iconChar:"\uD83D\uDDBC"; iconColor:"#F4B400"; execPath:"https://photos.google.com"                 }
        ListElement { appName:"Messages";  appSub:"SMS/RCS";    iconChar:"\uD83D\uDCAC"; iconColor:"#1A73E8"; execPath:"https://messages.google.com/web"           }
        ListElement { appName:"Meet";      appSub:"Video Call"; iconChar:"\uD83D\uDCF9"; iconColor:"#00897B"; execPath:"https://meet.google.com"                   }
        ListElement { appName:"Phone";     appSub:"Dialer";     iconChar:"\uD83D\uDCDE"; iconColor:"#34A853"; execPath:"/usr/bin/gnome-calls"                      }
        ListElement { appName:"Contacts";  appSub:"People";     iconChar:"\uD83D\uDC64"; iconColor:"#4285F4"; execPath:"https://contacts.google.com"               }
        ListElement { appName:"Play Store";appSub:"Apps";       iconChar:"\u25B7";        iconColor:"#01875F"; execPath:"https://play.google.com/store"             }
    }

    // Page 1 — Android 16 System
    ListModel {
        id: systemApps
        ListElement { appName:"Settings";     appSub:"System";    iconChar:"\u2699";        iconColor:"#5F6368"; execPath:"python3 /usr/local/bin/os-settings-manager.py" }
        ListElement { appName:"Safety";       appSub:"Emergency"; iconChar:"\uD83D\uDEA8"; iconColor:"#D93025"; execPath:"https://safety.google"                         }
        ListElement { appName:"Quick Share";  appSub:"Transfer";  iconChar:"\uD83D\uDCE1"; iconColor:"#1A73E8"; execPath:"https://android.com/better-together/quick-share-app" }
        ListElement { appName:"Photo Picker"; appSub:"System";    iconChar:"\uD83D\uDCF8"; iconColor:"#F29900"; execPath:"https://photos.google.com"                     }
        ListElement { appName:"Health";       appSub:"Connect";   iconChar:"\u2764";        iconColor:"#EA4335"; execPath:"https://health.google"                         }
        ListElement { appName:"Wallpaper";    appSub:"& Style";   iconChar:"\uD83C\uDFA8"; iconColor:"#8430CE"; execPath:"python3 /usr/local/bin/os-settings-manager.py" }
        ListElement { appName:"Files";        appSub:"Storage";   iconChar:"\uD83D\uDCC1"; iconColor:"#0F9D58"; execPath:"/usr/bin/thunar"                               }
        ListElement { appName:"Assistant";    appSub:"Gemini";    iconChar:"\u2728";        iconColor:"#4285F4"; execPath:"https://gemini.google.com"                     }
        ListElement { appName:"Calendar";     appSub:"Google";    iconChar:"\uD83D\uDCC5"; iconColor:"#1A73E8"; execPath:"https://calendar.google.com"                   }
        ListElement { appName:"Keep";         appSub:"Notes";     iconChar:"\uD83D\uDCDD"; iconColor:"#FBBC04"; execPath:"https://keep.google.com"                       }
        ListElement { appName:"Translate";    appSub:"Language";  iconChar:"\uD83C\uDF0D"; iconColor:"#4285F4"; execPath:"https://translate.google.com"                  }
        ListElement { appName:"Docs";         appSub:"Editor";    iconChar:"\uD83D\uDCC4"; iconColor:"#4285F4"; execPath:"https://docs.google.com"                       }
    }

    Image { anchors.fill: parent; source: "file:///usr/share/backgrounds/custom/default-wallpaper.jpg"; fillMode: Image.PreserveAspectCrop; smooth: true }
    Rectangle { anchors.fill: parent; color: "#000"; opacity: 0.30 }

    Rectangle {
        id: statusBar; anchors { top: parent.top; left: parent.left; right: parent.right }
        height: 40; color: Qt.rgba(0,0,0,0.18)
        RowLayout { anchors { fill: parent; leftMargin: 20; rightMargin: 20 }
            Text { id: topClock; text: Qt.formatTime(new Date(),"hh:mm"); color: "#fff"; font { pixelSize: 14; weight: Font.Medium } }
            Item { Layout.fillWidth: true }
            Row { spacing: 8
                Text { text: "WiFi"; color: "#aaccff"; font.pixelSize: 11 }
                Text { text: homeView.batteryPct+"%"; color: "#aaccff"; font.pixelSize: 11 }
            }
        }
    }

    // ── Body ─────────────────────────────────────────────────────────────────
    Item {
        anchors { top: statusBar.bottom; bottom: dock.top; left: parent.left; right: parent.right }

        // Top: clock + search bar + weather
        Column {
            id: topSection; width: parent.width; spacing: 0

            // Clock row + Google pill
            Item { width: parent.width; height: 58
                RowLayout { anchors { fill: parent; leftMargin: 18; rightMargin: 18 }
                    Column { spacing: 1
                        Text { text: Qt.formatTime(new Date(),"hh:mm"); color: "#fff"; font { pixelSize: 34; weight: Font.Bold } }
                        Text { text: Qt.formatDateTime(new Date(),"dddd, MMMM d"); color: "rgba(255,255,255,0.50)"; font.pixelSize: 11 }
                    }
                    Item { Layout.fillWidth: true }
                    Rectangle { width: 60; height: 22; radius: 11; color: Qt.rgba(1,1,1,0.10); border.color: Qt.rgba(1,1,1,0.18); border.width: 1
                        Row { anchors.centerIn: parent; spacing: 1
                            Repeater { model: ["G","o","o","g","l","e"]
                                Text { text: modelData; font { pixelSize: 10; weight: Font.Bold }
                                    color: ["#4285F4","#EA4335","#FBBC04","#34A853","#4285F4","#EA4335"][index] }
                            }
                        }
                    }
                }
            }

            // Google search bar
            Rectangle {
                width: parent.width-28; height: 42; radius: 21
                anchors.horizontalCenter: parent.horizontalCenter
                color: Qt.rgba(1,1,1,0.10); border.color: Qt.rgba(1,1,1,0.18); border.width: 1
                RowLayout { anchors { fill: parent; leftMargin: 14; rightMargin: 10 }
                    Row { spacing: 2
                        Repeater { model: ["#4285F4","#EA4335","#FBBC04","#34A853"]
                            Rectangle { width: 4; height: 4; radius: 2; color: modelData; anchors.verticalCenter: parent.verticalCenter }
                        }
                    }
                    Text { text: "Search or ask Gemini\u2026"; color: "rgba(255,255,255,0.40)"; font.pixelSize: 13; Layout.fillWidth: true; leftPadding: 8 }
                    Rectangle { width: 30; height: 30; radius: 15; color: Qt.rgba(1,1,1,0.08)
                        Text { anchors.centerIn: parent; text: "\uD83C\uDFA4"; font.pixelSize: 14 }
                    }
                }
                MouseArea { anchors.fill: parent; onClicked: homeView.appLaunched("Search","https://www.google.com") }
            }

            Item { width: 1; height: 8 }

            // Weather widget
            Rectangle {
                width: parent.width-28; height: 62; radius: 16
                anchors.horizontalCenter: parent.horizontalCenter
                color: Qt.rgba(0.06,0.12,0.26,0.82); border.color: Qt.rgba(1,1,1,0.10); border.width: 1
                RowLayout { anchors { fill: parent; margins: 14 }
                    Column { spacing: 2
                        Text { text: homeView.weatherCity; color: "#8892b0"; font.pixelSize: 11 }
                        Text { text: homeView.weatherDesc; color: "#ddeeff"; font { pixelSize: 13; weight: Font.Medium } }
                        Text { text: "\u2601  Maps \u00B7 " + homeView.batteryPct + "% bat"; color: "#5588cc"; font.pixelSize: 11 }
                    }
                    Item { Layout.fillWidth: true }
                    Text { text: homeView.weatherTemp; color: "#fff"; font { pixelSize: 32; weight: Font.Light } }
                }
            }
            Item { width: 1; height: 8 }
        }

        // Page swipe area
        Item {
            id: pageArea
            anchors { top: topSection.bottom; bottom: pageDots.top; left: parent.left; right: parent.right }
            clip: true

            // ── Page 0: Google Core ────────────────────────────────────────
            Item {
                id: page0; width: parent.width; height: parent.height
                x: homeView.currentPage === 0 ? 0 : -parent.width
                Behavior on x { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                Grid { width: parent.width; columns: 4; padding: 10; rowSpacing: 4; columnSpacing: 0
                    Repeater { model: googleApps
                        delegate: Item { width: (page0.width-20)/4; height: 92
                            Column { anchors.centerIn: parent; spacing: 4
                                Rectangle { width: 56; height: 56; radius: 15; color: model.iconColor; anchors.horizontalCenter: parent.horizontalCenter
                                    Rectangle { anchors { top: parent.top; left: parent.left; right: parent.right; margins:1 }; height: parent.height*0.45; radius:14
                                        color: "transparent"; border.color: Qt.rgba(1,1,1,0.16); border.width: 1 }
                                    Text { anchors.centerIn: parent; text: model.iconChar; font.pixelSize: 22; color: "#fff" }
                                    scale: gMA.pressed ? 0.86 : 1.0; Behavior on scale { NumberAnimation { duration: 80 } }
                                    MouseArea { id: gMA; anchors.fill: parent; onClicked: homeView.appLaunched(model.appName, model.execPath) }
                                }
                                Column { anchors.horizontalCenter: parent.horizontalCenter; spacing: 1
                                    Text { text: model.appName; color: "#ccd6f6"; font.pixelSize: 10; horizontalAlignment: Text.AlignHCenter; anchors.horizontalCenter: parent.horizontalCenter }
                                    Text { text: model.appSub;  color: "rgba(255,255,255,0.32)"; font.pixelSize: 9; horizontalAlignment: Text.AlignHCenter; anchors.horizontalCenter: parent.horizontalCenter }
                                }
                            }
                        }
                    }
                }
            }

            // ── Page 1: Android 16 System ─────────────────────────────────
            Item {
                id: page1; width: parent.width; height: parent.height
                x: homeView.currentPage === 1 ? 0 : parent.width
                Behavior on x { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                Rectangle {
                    anchors { top: parent.top; horizontalCenter: parent.horizontalCenter; topMargin: 4 }
                    width: 138; height: 20; radius: 10
                    color: Qt.rgba(1,1,1,0.08); border.color: Qt.rgba(1,1,1,0.14); border.width: 1
                    Text { anchors.centerIn: parent; text: "Android 16  \u2022  System"; color: "rgba(255,255,255,0.50)"; font.pixelSize: 10 }
                }
                Grid { anchors { top: parent.top; topMargin: 30 }; width: parent.width; columns: 4; padding: 10; rowSpacing: 4; columnSpacing: 0
                    Repeater { model: systemApps
                        delegate: Item { width: (page1.width-20)/4; height: 92
                            Column { anchors.centerIn: parent; spacing: 4
                                Rectangle { width: 56; height: 56; radius: 15; color: model.iconColor; anchors.horizontalCenter: parent.horizontalCenter
                                    Rectangle { anchors { top: parent.top; left: parent.left; right: parent.right; margins:1 }; height: parent.height*0.45; radius:14
                                        color: "transparent"; border.color: Qt.rgba(1,1,1,0.16); border.width: 1 }
                                    Text { anchors.centerIn: parent; text: model.iconChar; font.pixelSize: 22; color: "#fff" }
                                    scale: sMA.pressed ? 0.86 : 1.0; Behavior on scale { NumberAnimation { duration: 80 } }
                                    MouseArea { id: sMA; anchors.fill: parent; onClicked: homeView.appLaunched(model.appName, model.execPath) }
                                }
                                Column { anchors.horizontalCenter: parent.horizontalCenter; spacing: 1
                                    Text { text: model.appName; color: "#ccd6f6"; font.pixelSize: 10; horizontalAlignment: Text.AlignHCenter; anchors.horizontalCenter: parent.horizontalCenter }
                                    Text { text: model.appSub;  color: "rgba(255,255,255,0.32)"; font.pixelSize: 9; horizontalAlignment: Text.AlignHCenter; anchors.horizontalCenter: parent.horizontalCenter }
                                }
                            }
                        }
                    }
                }
            }

            // Swipe gesture detector
            MouseArea {
                anchors.fill: parent; z: -1
                property real startX: 0
                onPressed: startX = mouseX
                onReleased: {
                    var dx = mouseX - startX
                    if (dx < -40 && homeView.currentPage < 1) homeView.currentPage = 1
                    if (dx >  40 && homeView.currentPage > 0) homeView.currentPage = 0
                }
            }
        }

        // Page indicator dots
        Row {
            id: pageDots
            anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter; bottomMargin: 4 }
            spacing: 8
            Repeater { model: 2
                Rectangle {
                    width: homeView.currentPage === index ? 20 : 7; height: 7; radius: 3.5
                    color: homeView.currentPage === index ? "#4285F4" : "rgba(255,255,255,0.28)"
                    Behavior on width { NumberAnimation { duration: 200 } }
                    Behavior on color { ColorAnimation { duration: 200 } }
                    MouseArea { anchors.fill: parent; onClicked: homeView.currentPage = index }
                }
            }
        }
    }

    // ── Dock — Google permanent shortcuts ─────────────────────────────────────
    Rectangle {
        id: dock
        anchors { bottom: homeBar.top; horizontalCenter: parent.horizontalCenter; bottomMargin: 8 }
        width: parent.width-36; height: 70; radius: 24
        color: Qt.rgba(0.05,0.06,0.14,0.90); border.color: Qt.rgba(1,1,1,0.12); border.width: 1
        Row { anchors.centerIn: parent; spacing: 16
            Repeater {
                model: [
                    {c:"\uD83D\uDCDE", col:"#34A853", n:"Phone",    e:"/usr/bin/gnome-calls"},
                    {c:"\uD83D\uDCAC", col:"#1A73E8", n:"Messages", e:"https://messages.google.com/web"},
                    {c:"\uD83C\uDF10", col:"#4285F4", n:"Chrome",   e:"/usr/bin/chromium-browser"},
                    {c:"\u2728",        col:"#8430CE", n:"Gemini",   e:"https://gemini.google.com"}
                ]
                delegate: Rectangle { width:54; height:54; radius:14
                    color: dkMA.pressed ? Qt.rgba(1,1,1,0.22) : Qt.rgba(1,1,1,0.10)
                    border.color: Qt.rgba(1,1,1,0.14); border.width: 1
                    Behavior on color { ColorAnimation { duration:100 } }
                    // Coloured top accent line
                    Rectangle { anchors { top: parent.top; left: parent.left; right: parent.right }; height: 3; radius: 1.5; color: modelData.col; opacity: 0.85 }
                    Text { anchors.centerIn: parent; text: modelData.c; font.pixelSize: 22 }
                    scale: dkMA.pressed ? 0.88 : 1.0; Behavior on scale { NumberAnimation { duration:80 } }
                    MouseArea { id: dkMA; anchors.fill: parent; onClicked: homeView.appLaunched(modelData.n, modelData.e) }
                }
            }
        }
    }

    Item { id: homeBar; anchors { bottom: parent.bottom; left: parent.left; right: parent.right }; height: 28
        Rectangle { width:80; height:4; radius:2; anchors.centerIn: parent; color:"rgba(255,255,255,0.28)" }
        MouseArea { anchors.fill: parent; onPressAndHold: homeView.returnToLock() }
    }
}
QMLEOF

# ── PhoneShell.qml ────────────────────────────────────────────────────────────
cat > "${QML_DIR}/PhoneShell.qml" <<'QMLEOF'
import QtQuick 2.15
import QtQuick.Controls 2.15

ApplicationWindow {
    id: root; title: "Phone Shell"
    width: 390; height: 844; visible: true; color: "#000"
    Component.onCompleted: root.showFullScreen()

    StackView {
        id: stack; anchors.fill: parent
        pushEnter: Transition { NumberAnimation { property:"opacity"; from:0; to:1; duration:420; easing.type:Easing.OutCubic } }
        pushExit:  Transition { NumberAnimation { property:"opacity"; from:1; to:0; duration:300; easing.type:Easing.InCubic  } }
        popEnter:  Transition { NumberAnimation { property:"opacity"; from:0; to:1; duration:420; easing.type:Easing.OutCubic } }
        popExit:   Transition { NumberAnimation { property:"opacity"; from:1; to:0; duration:300; easing.type:Easing.InCubic  } }
        initialItem: lockComp
    }

    Component { id: lockComp
        LockScreen { width: root.width; height: root.height; onUnlocked: stack.push(homeComp) }
    }
    Component { id: homeComp
        HomeView {
            width: root.width; height: root.height
            onAppLaunched: function(name, path) {
                console.log("[Shell] Launch:", name, path)
                if (path.startsWith("http")) Qt.openUrlExternally(path)
            }
            onReturnToLock: stack.pop()
        }
    }
}
QMLEOF

ok "QML Phone Shell installed at /usr/share/phone-shell/"

# Autostart phone shell on XFCE login
AS="${CHROOT}/etc/skel/.config/autostart"; mkdir -p "${AS}"
cat > "${AS}/phone-shell.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=Phone Shell
Exec=bash -c 'sleep 2 && qmlscene /usr/share/phone-shell/PhoneShell.qml'
Hidden=false
NoDisplay=false
X-GNOME-Autostart-enabled=true
EOF
cat > "${AS}/welcome.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=Welcome
Exec=bash -c 'sleep 6 && notify-send "Custom Linux" "Phone UI is running. Long-press home bar to return to lock screen." --icon=preferences-desktop'
Hidden=false
NoDisplay=false
X-GNOME-Autostart-enabled=true
EOF
mkdir -p "${CHROOT}/home/liveuser/.config/autostart"
cp "${AS}/phone-shell.desktop" "${CHROOT}/home/liveuser/.config/autostart/"
ok "Phone shell autostart configured"

# =============================================================================
step "PHASE 7 — Settings Manager (Python/GTK3)"
cat > "${CHROOT}/usr/local/bin/os-settings-manager.py" <<'PYEOF'
#!/usr/bin/env python3
"""OS Settings Manager — Wallpaper, Theme, Wine, WireGuard"""
import gi, os, subprocess, glob, shutil
gi.require_version('Gtk', '3.0')
from gi.repository import Gtk, GdkPixbuf, GLib

WALLPAPER_DIRS=["/usr/share/backgrounds/custom","/usr/share/backgrounds",os.path.expanduser("~/Pictures")]
XFCE_THEMES=["Greybird-dark","Greybird","Arc-Dark","Arc","Numix","Adwaita-dark","Adwaita"]
ICON_THEMES=["Papirus-Dark","Papirus","Papirus-Light","hicolor"]
CSS=b"""
* { font-family: "Noto Sans", sans-serif; }
window { background-color: #0f1117; color: #ccd6f6; }
notebook header { background-color: #12121e; border-bottom: 1px solid #1e2040; }
notebook header tabs tab { padding: 10px 20px; color: #8892b0; border-bottom: 3px solid transparent; }
notebook header tabs tab:checked { color: #64ffda; border-bottom-color: #64ffda; }
.card { background-color: #161b2e; border-radius: 12px; border: 1px solid #1e2040; padding: 16px; }
.section-label { font-size: 12px; font-weight: bold; color: #8892b0; margin-bottom: 6px; }
button { background-color: #1e2a4a; color: #ccd6f6; border-radius: 8px; border: 1px solid #2a3560; padding: 8px 16px; }
button:hover { background-color: #253360; }
button.apply { background-color: #0a3d2e; color: #64ffda; border-color: #64ffda; font-weight: bold; }
label { color: #ccd6f6; }
.dim { color: #8892b0; font-size: 11px; }
"""
def rxfc(ch,prop,t,v):
    try: subprocess.run(["xfconf-query","-c",ch,"-p",prop,"-t",t,"-s",v,"--create"],check=True,capture_output=True)
    except: pass
def notify(m):
    try: subprocess.Popen(["notify-send","OS Settings",m,"--icon=preferences-desktop","--expire-time=3000"])
    except: pass

class App(Gtk.Window):
    def __init__(self):
        super().__init__(title="OS Settings Manager"); self.set_default_size(860,560)
        p=Gtk.CssProvider(); p.load_from_data(CSS)
        Gtk.StyleContext.add_provider_for_screen(self.get_screen(),p,Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION)
        nb=Gtk.Notebook(); nb.set_show_border(False)
        nb.append_page(self.wp_tab(),  Gtk.Label(label="  Wallpaper  "))
        nb.append_page(self.th_tab(),  Gtk.Label(label="  Theme  "))
        nb.append_page(self.wi_tab(),  Gtk.Label(label="  Wine/Gaming  "))
        nb.append_page(self.vpn_tab(), Gtk.Label(label="  WireGuard  "))
        self.add(nb)

    def wp_tab(self):
        self._wp=None; box=Gtk.Box(orientation=Gtk.Orientation.VERTICAL,spacing=16); box.set_border_width(20)
        sc=Gtk.ScrolledWindow(); sc.set_min_content_height(260)
        fl=Gtk.FlowBox(); fl.set_max_children_per_line(5); fl.get_style_context().add_class("card")
        imgs=[]
        for d in WALLPAPER_DIRS:
            for e in ("*.jpg","*.jpeg","*.png","*.webp"): imgs.extend(glob.glob(os.path.join(d,e)))
        for p in imgs:
            try:
                pb=GdkPixbuf.Pixbuf.new_from_file_at_scale(p,140,90,True)
                i=Gtk.Image.new_from_pixbuf(pb); b=Gtk.Button(); b.set_relief(Gtk.ReliefStyle.NONE)
                l=Gtk.Label(label=os.path.basename(p)[:18]); l.get_style_context().add_class("dim")
                c=Gtk.Box(orientation=Gtk.Orientation.VERTICAL,spacing=4); c.pack_start(i,False,False,0); c.pack_start(l,False,False,0)
                b.add(c); b.connect("clicked",lambda _,x=p: (setattr(self,"_wp",x), self._we.set_text(x))); fl.add(b)
            except: pass
        sc.add(fl); box.pack_start(sc,True,True,0)
        r=Gtk.Box(spacing=10); self._we=Gtk.Entry(); self._we.set_placeholder_text("Or enter path…"); self._we.set_hexpand(True)
        br=Gtk.Button(label="Browse…")
        def browse(_):
            d=Gtk.FileChooserDialog(title="Choose Wallpaper",parent=self,action=Gtk.FileChooserAction.OPEN)
            d.add_buttons(Gtk.STOCK_CANCEL,Gtk.ResponseType.CANCEL,Gtk.STOCK_OPEN,Gtk.ResponseType.OK)
            ff=Gtk.FileFilter(); ff.set_name("Images")
            for x in ("*.jpg","*.jpeg","*.png","*.webp"): ff.add_pattern(x)
            d.add_filter(ff)
            if d.run()==Gtk.ResponseType.OK: self._we.set_text(d.get_filename()); self._wp=d.get_filename()
            d.destroy()
        br.connect("clicked",browse); r.pack_start(self._we,True,True,0); r.pack_start(br,False,False,0); box.pack_start(r,False,False,0)
        ab=Gtk.Button(label="Apply Wallpaper"); ab.get_style_context().add_class("apply")
        def apply_wp(_):
            path=self._we.get_text().strip() or self._wp
            if not path or not os.path.isfile(path): return
            d="/usr/share/backgrounds/custom"; os.makedirs(d,exist_ok=True)
            dst=os.path.join(d,os.path.basename(path)); shutil.copy2(path,dst)
            for m in ("monitorVirtual1","monitorHDMI-1","monitorDP-1"):
                rxfc("xfce4-desktop",f"/backdrop/screen0/{m}/workspace0/last-image","string",dst)
            notify(f"Wallpaper applied: {os.path.basename(dst)}")
        ab.connect("clicked",apply_wp); box.pack_start(ab,False,False,0); return box

    def th_tab(self):
        box=Gtk.Box(orientation=Gtk.Orientation.VERTICAL,spacing=20); box.set_border_width(24)
        def mk(lbl,opts,fn):
            c=Gtk.Box(orientation=Gtk.Orientation.VERTICAL,spacing=8); c.get_style_context().add_class("card")
            l=Gtk.Label(label=lbl,xalign=0); l.get_style_context().add_class("section-label")
            cb=Gtk.ComboBoxText()
            for o in opts: cb.append_text(o)
            cb.set_active(0); cb.connect("changed",fn); c.pack_start(l,False,False,0); c.pack_start(cb,False,False,0); return c
        box.pack_start(mk("GTK Theme",XFCE_THEMES,lambda c: rxfc("xsettings","/Net/ThemeName","string",c.get_active_text())),False,False,0)
        box.pack_start(mk("Icon Theme",ICON_THEMES,lambda c: rxfc("xsettings","/Net/IconThemeName","string",c.get_active_text())),False,False,0)
        ab=Gtk.Button(label="Apply Theme"); ab.get_style_context().add_class("apply"); ab.connect("clicked",lambda _: notify("Theme applied!"))
        box.pack_start(ab,False,False,0); box.pack_start(Gtk.Box(),True,True,0); return box

    def wi_tab(self):
        box=Gtk.Box(orientation=Gtk.Orientation.VERTICAL,spacing=14); box.set_border_width(24)
        for lbl,cmd in [("Configure Wine","winecfg"),("Wine Tricks","winetricks --gui"),("Proton-GE Info","ls /opt/proton-ge"),("Run .exe","bash -c 'zenity --file-selection | xargs wine'")]:
            c=Gtk.Box(orientation=Gtk.Orientation.VERTICAL,spacing=6); c.get_style_context().add_class("card")
            b=Gtk.Button(label=lbl); b.connect("clicked",lambda _,x=cmd: subprocess.Popen(["bash","-c",x]))
            c.pack_start(b,False,False,0); box.pack_start(c,False,False,0)
        box.pack_start(Gtk.Box(),True,True,0); return box

    def vpn_tab(self):
        box=Gtk.Box(orientation=Gtk.Orientation.VERTICAL,spacing=14); box.set_border_width(24)
        sc=Gtk.Box(orientation=Gtk.Orientation.VERTICAL,spacing=8); sc.get_style_context().add_class("card")
        sl=Gtk.Label(label="WireGuard Status",xalign=0); sl.get_style_context().add_class("section-label")
        self._vs=Gtk.Label(label="Checking...",xalign=0); sc.pack_start(sl,False,False,0); sc.pack_start(self._vs,False,False,0); box.pack_start(sc,False,False,0)
        GLib.timeout_add(1000,self._rv)
        cc=Gtk.Box(orientation=Gtk.Orientation.VERTICAL,spacing=8); cc.get_style_context().add_class("card")
        self._ce=Gtk.Entry(); self._ce.set_placeholder_text("/path/to/vpn.conf")
        cr=Gtk.Box(spacing=8); br=Gtk.Button(label="Browse…")
        def bvpn(_):
            d=Gtk.FileChooserDialog(title="WireGuard Config",parent=self,action=Gtk.FileChooserAction.OPEN)
            d.add_buttons(Gtk.STOCK_CANCEL,Gtk.ResponseType.CANCEL,Gtk.STOCK_OPEN,Gtk.ResponseType.OK)
            ff=Gtk.FileFilter(); ff.set_name(".conf"); ff.add_pattern("*.conf"); d.add_filter(ff)
            if d.run()==Gtk.ResponseType.OK: self._ce.set_text(d.get_filename())
            d.destroy()
        br.connect("clicked",bvpn); cr.pack_start(self._ce,True,True,0); cr.pack_start(br,False,False,0)
        ib=Gtk.Button(label="Import & Activate"); ib.get_style_context().add_class("apply")
        def ivpn(_):
            src=self._ce.get_text().strip()
            if not src or not os.path.isfile(src): return
            try:
                dst=f"/etc/wireguard/{os.path.basename(src)}"
                subprocess.run(["sudo","cp",src,dst],check=True); subprocess.run(["sudo","chmod","600",dst],check=True)
                iface=os.path.splitext(os.path.basename(src))[0]; subprocess.run(["sudo","wg-quick","up",iface],check=True)
                notify(f"VPN {iface} activated")
            except Exception as e: print(e)
        ib.connect("clicked",ivpn); cc.pack_start(Gtk.Label(label="Import .conf",xalign=0),False,False,0)
        cc.pack_start(cr,False,False,0); cc.pack_start(ib,False,False,0); box.pack_start(cc,False,False,0)
        br2=Gtk.Box(spacing=12)
        u=Gtk.Button(label="VPN Up");   u.connect("clicked",lambda _: subprocess.Popen(["sudo","wg-quick","up","wg0"]))
        d=Gtk.Button(label="VPN Down"); d.connect("clicked",lambda _: subprocess.Popen(["sudo","wg-quick","down","wg0"]))
        br2.pack_start(u,True,True,0); br2.pack_start(d,True,True,0); box.pack_start(br2,False,False,0)
        box.pack_start(Gtk.Box(),True,True,0); return box

    def _rv(self):
        try:
            r=subprocess.run(["wg","show"],capture_output=True,text=True)
            self._vs.set_markup('<span color="#64ffda">Connected</span>' if r.stdout.strip() else '<span color="#8892b0">Disconnected</span>')
        except: self._vs.set_markup('<span color="#ff6b6b">WireGuard not found</span>')
        return True

if __name__=="__main__":
    w=App(); w.connect("destroy",Gtk.main_quit); w.show_all(); Gtk.main()
PYEOF
chmod +x "${CHROOT}/usr/local/bin/os-settings-manager.py"
ok "Settings Manager installed"

# =============================================================================
step "PHASE 8 — System config"
echo "customlinux" > "${CHROOT}/etc/hostname"
printf '127.0.0.1\tlocalhost\n127.0.1.1\tcustomlinux\n' > "${CHROOT}/etc/hosts"
chroot "${CHROOT}" /bin/bash -c "
  locale-gen en_US.UTF-8 && update-locale LANG=en_US.UTF-8
  ln -sf /usr/share/zoneinfo/UTC /etc/localtime
  systemctl enable lightdm NetworkManager
"
ok "System configured"

# =============================================================================
step "PHASE 9 — Squash filesystem"
info "mksquashfs — may take 5-15 min…"
mksquashfs "${CHROOT}" "${ISO_STAGE}/live/filesystem.squashfs" -comp xz -e boot -noappend -quiet
ok "Squashfs: $(du -sh "${ISO_STAGE}/live/filesystem.squashfs" | cut -f1)"
VMLINUZ=$(find "${CHROOT}/boot" -name "vmlinuz-*"   | sort | tail -1)
INITRD=$( find "${CHROOT}/boot" -name "initrd.img-*" | sort | tail -1)
cp "${VMLINUZ}" "${ISO_STAGE}/boot/vmlinuz"
cp "${INITRD}"  "${ISO_STAGE}/boot/initrd.img"
ok "Kernel + initrd copied"

# =============================================================================
step "PHASE 10 — GRUB"
cat > "${ISO_STAGE}/boot/grub/grub.cfg" <<'GRUB'
set default=0
set timeout=5
set gfxmode=auto
insmod all_video
insmod gfxterm
terminal_output gfxterm

menuentry "Custom Linux — Google Edition (Live)" --class linux {
  linux  /boot/vmlinuz boot=live quiet splash
  initrd /boot/initrd.img
}
menuentry "Custom Linux — Safe Mode" --class linux {
  linux  /boot/vmlinuz boot=live nomodeset
  initrd /boot/initrd.img
}
menuentry "Boot from hard disk" { chainloader +1 }
GRUB
ok "GRUB config written"

# =============================================================================
step "PHASE 11 — Build ISO"
info "Building ${OUTPUT_ISO} …"
xorriso -as mkisofs \
  -iso-level 3 -o "${OUTPUT_ISO}" -full-iso9660-filenames -volid "CUSTOMLINUX-GOOGLE" \
  --grub2-mbr /usr/lib/grub/i386-pc/boot_hybrid.img \
  -partition_offset 16 --mbr-force-bootable \
  -append_partition 2 28732ac11ff8d211ba4b00a0c93ec93b /usr/lib/grub/i386-pc/boot.img \
  -appended_part_as_gpt -iso_mbr_part_type a2a0d0ebe5b9334487c068b6b72699c7 \
  -c /boot/grub/boot.cat \
  -b /boot/grub/i386-pc/eltorito.img \
  -no-emul-boot -boot-load-size 4 -boot-info-table --grub2-boot-info \
  -eltorito-alt-boot -e '--interval:appended_partition_2:::' -no-emul-boot \
  "${ISO_STAGE}" 2>/dev/null \
  || grub-mkrescue -o "${OUTPUT_ISO}" "${ISO_STAGE}" --modules="normal linux echo all_video test" 2>/dev/null

ISO_SIZE=$(du -sh "${OUTPUT_ISO}" | cut -f1)
echo ""
echo -e "${GREEN}${BOLD}═══════════════════════════════════════════════════════${NC}"
echo -e "${GREEN}${BOLD}  ✓  ISO BUILD COMPLETE${NC}"
echo -e "${GREEN}  Output : ${OUTPUT_ISO}${NC}"
echo -e "${GREEN}  Size   : ${ISO_SIZE}${NC}"
echo -e "${GREEN}${BOLD}═══════════════════════════════════════════════════════${NC}"
echo ""
echo -e "  Flash to USB:  ${CYAN}sudo dd if=${OUTPUT_ISO} of=/dev/sdX bs=4M status=progress oflag=sync${NC}"
echo -e "  Test in QEMU:  ${CYAN}qemu-system-x86_64 -cdrom ${OUTPUT_ISO} -m 4G -enable-kvm -boot d${NC}"
echo ""
