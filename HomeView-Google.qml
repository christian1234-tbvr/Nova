// HomeView-Google.qml
// Same dark glassmorphic UI — Google / Android 16 app suite
// Page 1: Google core apps (8)  |  Page 2: Android 16 system apps (8)
// Swipe left/right to switch pages · Dock always visible
// Qt 5.15+ / Qt Quick 2.15

import QtQuick 2.15
import QtQuick.Controls 2.15
import QtQuick.Layouts 1.15

Item {
    id: homeView
    width: parent ? parent.width : 390
    height: parent ? parent.height : 844

    signal appLaunched(string appName, string execPath)
    signal returnToLock()

    // ── Live data ─────────────────────────────────────────────────────────────
    property int    batteryPct:  87
    property string weatherTemp: "72\u00B0"
    property string weatherDesc: "Partly Cloudy"
    property string weatherCity: "San Francisco"
    property int    currentPage: 0   // 0 = Google apps, 1 = System apps

    Timer { interval: 1000; repeat: true; running: true
        onTriggered: topClock.text = Qt.formatTime(new Date(), "hh:mm")
    }

    // ── App pages ─────────────────────────────────────────────────────────────
    // Page 0 — Google Core
    ListModel {
        id: googleApps
        ListElement { appName:"Search";    appSub:"& Gemini";   iconChar:"\uD83D\uDD0D"; iconColor:"#4285F4"; execPath:"https://www.google.com"            }
        ListElement { appName:"Chrome";    appSub:"Browser";    iconChar:"\uD83D\uDD35"; iconColor:"#1a73e8"; execPath:"https://www.google.com/chrome"      }
        ListElement { appName:"Gmail";     appSub:"Email";      iconChar:"\u2709";        iconColor:"#EA4335"; execPath:"https://mail.google.com"            }
        ListElement { appName:"Maps";      appSub:"Navigation"; iconChar:"\uD83D\uDDFA"; iconColor:"#34A853"; execPath:"https://maps.google.com"            }
        ListElement { appName:"YouTube";   appSub:"Video";      iconChar:"\u25B6";        iconColor:"#FF0000"; execPath:"https://www.youtube.com"            }
        ListElement { appName:"Drive";     appSub:"& Files";    iconChar:"\uD83D\uDCC2"; iconColor:"#0F9D58"; execPath:"https://drive.google.com"           }
        ListElement { appName:"Photos";    appSub:"Gallery";    iconChar:"\uD83D\uDDBC"; iconColor:"#F4B400"; execPath:"https://photos.google.com"          }
        ListElement { appName:"Messages";  appSub:"SMS/RCS";    iconChar:"\uD83D\uDCAC"; iconColor:"#1A73E8"; execPath:"https://messages.google.com/web"    }
        ListElement { appName:"Meet";      appSub:"Video Call"; iconChar:"\uD83D\uDCF9"; iconColor:"#00897B"; execPath:"https://meet.google.com"            }
        ListElement { appName:"Phone";     appSub:"Dialer";     iconChar:"\uD83D\uDCDE"; iconColor:"#34A853"; execPath:"/usr/bin/gnome-calls"               }
        ListElement { appName:"Contacts";  appSub:"People";     iconChar:"\uD83D\uDC64"; iconColor:"#4285F4"; execPath:"https://contacts.google.com"        }
        ListElement { appName:"Play Store";appSub:"Apps";       iconChar:"\u25B7";        iconColor:"#01875F"; execPath:"https://play.google.com/store"      }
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

    // ── Wallpaper ─────────────────────────────────────────────────────────────
    Image {
        anchors.fill: parent
        source: "file:///usr/share/backgrounds/custom/default-wallpaper.jpg"
        fillMode: Image.PreserveAspectCrop
        smooth: true
    }
    Rectangle { anchors.fill: parent; color: "#000"; opacity: 0.32 }

    // ── Status bar ────────────────────────────────────────────────────────────
    Rectangle {
        id: statusBar
        anchors { top: parent.top; left: parent.left; right: parent.right }
        height: 40; color: Qt.rgba(0, 0, 0, 0.20)

        RowLayout {
            anchors { fill: parent; leftMargin: 20; rightMargin: 20 }
            Text {
                id: topClock
                text: Qt.formatTime(new Date(), "hh:mm")
                color: "#ffffff"
                font { pixelSize: 14; weight: Font.Medium }
            }
            Item { Layout.fillWidth: true }
            Row {
                spacing: 10
                // Signal strength dots
                Row {
                    spacing: 2; anchors.verticalCenter: parent.verticalCenter
                    Repeater {
                        model: 4
                        Rectangle {
                            width: 3; height: 6 + index * 3; radius: 1
                            color: index < 3 ? "#ffffff" : "rgba(255,255,255,0.35)"
                            anchors.bottom: parent.bottom
                        }
                    }
                }
                Text { text: "WiFi"; color: "#cce4ff"; font.pixelSize: 11; anchors.verticalCenter: parent.verticalCenter }
                // Battery
                Row {
                    spacing: 4; anchors.verticalCenter: parent.verticalCenter
                    Rectangle {
                        width: 24; height: 12; radius: 2
                        color: "transparent"
                        border.color: "rgba(255,255,255,0.6)"; border.width: 1.5
                        anchors.verticalCenter: parent.verticalCenter
                        Rectangle {
                            anchors { left: parent.left; top: parent.top; bottom: parent.bottom; margins: 2 }
                            width: (parent.width - 4) * (homeView.batteryPct / 100)
                            radius: 1
                            color: homeView.batteryPct > 20 ? "#55ee88" : "#ee5555"
                        }
                        Rectangle {
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter; rightMargin: -4 }
                            width: 3; height: 6; radius: 1; color: "rgba(255,255,255,0.6)"
                        }
                    }
                    Text { text: homeView.batteryPct + "%"; color: "#cce4ff"; font.pixelSize: 11 }
                }
            }
        }
    }

    // ── Scrollable body ───────────────────────────────────────────────────────
    Item {
        anchors { top: statusBar.bottom; bottom: dock.top; left: parent.left; right: parent.right }

        // ── Top section: clock + widgets ─────────────────────────────────────
        Column {
            id: topSection
            width: parent.width
            spacing: 0

            // Large clock
            Item {
                width: parent.width; height: 60
                RowLayout {
                    anchors { fill: parent; leftMargin: 18; rightMargin: 18 }
                    Column {
                        spacing: 0
                        Text {
                            text: Qt.formatTime(new Date(), "hh:mm")
                            color: "#ffffff"
                            font { pixelSize: 36; weight: Font.Bold }
                        }
                        Text {
                            text: Qt.formatDateTime(new Date(), "dddd, MMMM d")
                            color: "rgba(255,255,255,0.55)"
                            font { pixelSize: 11 }
                        }
                    }
                    Item { Layout.fillWidth: true }
                    // Google logo pill
                    Rectangle {
                        width: 60; height: 24; radius: 12
                        color: Qt.rgba(1,1,1,0.10)
                        border.color: Qt.rgba(1,1,1,0.18); border.width: 1
                        Row {
                            anchors.centerIn: parent; spacing: 1
                            Repeater {
                                model: ["#4285F4","#EA4335","#FBBC04","#34A853","#4285F4","#EA4335"]
                                Text {
                                    text: ["G","o","o","g","l","e"][index]
                                    color: modelData; font { pixelSize: 10; weight: Font.Bold }
                                }
                            }
                        }
                    }
                }
            }

            // Google Search bar
            Rectangle {
                width: parent.width - 28; height: 42; radius: 21
                anchors.horizontalCenter: parent.horizontalCenter
                color: Qt.rgba(1, 1, 1, 0.10)
                border.color: Qt.rgba(1, 1, 1, 0.18); border.width: 1

                RowLayout {
                    anchors { fill: parent; leftMargin: 16; rightMargin: 12 }
                    // Coloured G
                    Row {
                        spacing: 0
                        Repeater {
                            model: ["#4285F4","#EA4335","#FBBC04","#34A853"]
                            Rectangle { width: 4; height: 4; radius: 2; color: modelData; anchors.verticalCenter: parent.verticalCenter }
                        }
                    }
                    Text {
                        text: "Search or ask Gemini…"
                        color: "rgba(255,255,255,0.42)"
                        font.pixelSize: 13
                        Layout.fillWidth: true
                        leftPadding: 10
                    }
                    // Mic icon
                    Rectangle {
                        width: 30; height: 30; radius: 15
                        color: Qt.rgba(1,1,1,0.08)
                        Text { anchors.centerIn: parent; text: "\uD83C\uDFA4"; font.pixelSize: 14 }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: homeView.appLaunched("Search", "https://www.google.com")
                }
            }

            Item { width: 1; height: 8 }

            // Weather widget
            Rectangle {
                width: parent.width - 28; height: 64; radius: 16
                anchors.horizontalCenter: parent.horizontalCenter
                color: Qt.rgba(0.06, 0.12, 0.26, 0.82)
                border.color: Qt.rgba(1,1,1,0.10); border.width: 1

                RowLayout {
                    anchors { fill: parent; margins: 14 }
                    Column {
                        spacing: 2
                        Text { text: homeView.weatherCity; color: "#8892b0"; font.pixelSize: 11 }
                        Text { text: homeView.weatherDesc; color: "#ddeeff"; font { pixelSize: 13; weight: Font.Medium } }
                        Row {
                            spacing: 6
                            Text { text: "\u2601"; color: "#5588cc"; font.pixelSize: 12 }
                            Text { text: "Maps · " + homeView.batteryPct + "% bat"; color: "#5588cc"; font.pixelSize: 11 }
                        }
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: homeView.weatherTemp
                        color: "#ffffff"
                        font { pixelSize: 32; weight: Font.Light }
                    }
                }
            }

            Item { width: 1; height: 10 }
        }

        // ── Page swipe area ───────────────────────────────────────────────────
        Item {
            id: pageArea
            anchors { top: topSection.bottom; bottom: pageIndicator.top; left: parent.left; right: parent.right }
            clip: true

            // Page 0 — Google Core Apps
            Item {
                id: page0
                width: parent.width; height: parent.height
                x: homeView.currentPage === 0 ? 0 : -parent.width
                Behavior on x { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }

                Grid {
                    width: parent.width; columns: 4
                    padding: 10; rowSpacing: 4; columnSpacing: 0
                    Repeater {
                        model: googleApps
                        delegate: AppIcon {
                            iconWidth: (page0.width - 20) / 4
                            appName: model.appName
                            appSub: model.appSub
                            iconChar: model.iconChar
                            iconColor: model.iconColor
                            execPath: model.execPath
                            onTapped: homeView.appLaunched(appName, execPath)
                        }
                    }
                }
            }

            // Page 1 — Android 16 System Apps
            Item {
                id: page1
                width: parent.width; height: parent.height
                x: homeView.currentPage === 1 ? 0 : parent.width
                Behavior on x { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }

                // Page header chip
                Rectangle {
                    anchors { top: parent.top; horizontalCenter: parent.horizontalCenter; topMargin: 6 }
                    width: 130; height: 22; radius: 11
                    color: Qt.rgba(1,1,1,0.08)
                    border.color: Qt.rgba(1,1,1,0.14); border.width: 1
                    Text {
                        anchors.centerIn: parent
                        text: "Android 16  System"
                        color: "rgba(255,255,255,0.55)"
                        font.pixelSize: 10
                    }
                }

                Grid {
                    anchors { top: parent.top; topMargin: 34 }
                    width: parent.width; columns: 4
                    padding: 10; rowSpacing: 4; columnSpacing: 0
                    Repeater {
                        model: systemApps
                        delegate: AppIcon {
                            iconWidth: (page1.width - 20) / 4
                            appName: model.appName
                            appSub: model.appSub
                            iconChar: model.iconChar
                            iconColor: model.iconColor
                            execPath: model.execPath
                            onTapped: homeView.appLaunched(appName, execPath)
                        }
                    }
                }
            }

            // Swipe gesture
            MouseArea {
                anchors.fill: parent
                property real startX: 0
                onPressed: startX = mouseX
                onReleased: {
                    var dx = mouseX - startX
                    if (dx < -40 && homeView.currentPage < 1) homeView.currentPage = 1
                    if (dx >  40 && homeView.currentPage > 0) homeView.currentPage = 0
                }
            }
        }

        // ── Page indicator dots ───────────────────────────────────────────────
        Row {
            id: pageIndicator
            anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter; bottomMargin: 6 }
            spacing: 8

            Repeater {
                model: 2
                Rectangle {
                    width: homeView.currentPage === index ? 20 : 7
                    height: 7; radius: 3.5
                    color: homeView.currentPage === index ? "#4285F4" : "rgba(255,255,255,0.30)"
                    Behavior on width { NumberAnimation { duration: 200 } }
                    Behavior on color { ColorAnimation { duration: 200 } }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: homeView.currentPage = index
                    }
                }
            }
        }
    }

    // ── Bottom dock — always visible ──────────────────────────────────────────
    Rectangle {
        id: dock
        anchors { bottom: homeBar.top; horizontalCenter: parent.horizontalCenter; bottomMargin: 8 }
        width: parent.width - 36; height: 70; radius: 24
        color: Qt.rgba(0.05, 0.06, 0.14, 0.90)
        border.color: Qt.rgba(1,1,1,0.12); border.width: 1

        Row {
            anchors.centerIn: parent; spacing: 16

            // Phone
            DockIcon { iconChar: "\uD83D\uDCDE"; iconColor: "#34A853"; label: "Phone";    onTapped: homeView.appLaunched("Phone",    "/usr/bin/gnome-calls")         }
            // Messages
            DockIcon { iconChar: "\uD83D\uDCAC"; iconColor: "#1A73E8"; label: "Messages"; onTapped: homeView.appLaunched("Messages", "https://messages.google.com/web") }
            // Chrome
            DockIcon { iconChar: "\uD83C\uDF10"; iconColor: "#4285F4"; label: "Chrome";   onTapped: homeView.appLaunched("Chrome",   "/usr/bin/chromium-browser")     }
            // Assistant/Gemini
            DockIcon { iconChar: "\u2728";        iconColor: "#8430CE"; label: "Gemini";   onTapped: homeView.appLaunched("Gemini",   "https://gemini.google.com")     }
        }
    }

    // ── Home bar ──────────────────────────────────────────────────────────────
    Item {
        id: homeBar
        anchors { bottom: parent.bottom; left: parent.left; right: parent.right }; height: 28
        Rectangle { width: 80; height: 4; radius: 2; anchors.centerIn: parent; color: "rgba(255,255,255,0.28)" }
        MouseArea { anchors.fill: parent; onPressAndHold: homeView.returnToLock() }
    }

    // ── Reusable components ───────────────────────────────────────────────────
    component AppIcon: Item {
        property real   iconWidth: 90
        property string appName:   ""
        property string appSub:    ""
        property string iconChar:  ""
        property string iconColor: "#333"
        property string execPath:  ""
        signal tapped()

        width: iconWidth; height: 94

        Column {
            anchors.centerIn: parent; spacing: 5

            Rectangle {
                width: 58; height: 58; radius: 15
                color: iconColor
                anchors.horizontalCenter: parent.horizontalCenter

                // Subtle top-gloss
                Rectangle {
                    anchors { top: parent.top; left: parent.left; right: parent.right; margins: 1 }
                    height: parent.height * 0.45; radius: 14
                    color: "transparent"
                    border.color: Qt.rgba(1,1,1,0.16); border.width: 1
                }

                Text {
                    anchors.centerIn: parent
                    text: iconChar
                    font.pixelSize: 24
                    color: "#ffffff"
                }

                scale: tap.pressed ? 0.86 : 1.0
                Behavior on scale { NumberAnimation { duration: 80 } }

                MouseArea {
                    id: tap; anchors.fill: parent
                    onClicked: tapped()
                }
            }

            Column {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 1
                Text {
                    text: appName; color: "#ccd6f6"; font.pixelSize: 10
                    anchors.horizontalCenter: parent.horizontalCenter
                    horizontalAlignment: Text.AlignHCenter
                }
                Text {
                    text: appSub; color: "rgba(255,255,255,0.35)"; font.pixelSize: 9
                    anchors.horizontalCenter: parent.horizontalCenter
                    horizontalAlignment: Text.AlignHCenter
                }
            }
        }
    }

    component DockIcon: Item {
        property string iconChar:  ""
        property string iconColor: "#333"
        property string label:     ""
        signal tapped()

        width: 54; height: 54

        Rectangle {
            anchors.fill: parent; radius: 14
            color: dockTap.pressed ? Qt.rgba(1,1,1,0.22) : Qt.rgba(1,1,1,0.10)
            border.color: Qt.rgba(1,1,1,0.14); border.width: 1
            Behavior on color { ColorAnimation { duration: 100 } }

            // Coloured top accent
            Rectangle {
                anchors { top: parent.top; left: parent.left; right: parent.right }
                height: 3; radius: 1.5
                color: iconColor; opacity: 0.8
            }

            Text { anchors.centerIn: parent; text: iconChar; font.pixelSize: 22 }

            scale: dockTap.pressed ? 0.88 : 1.0
            Behavior on scale { NumberAnimation { duration: 80 } }

            MouseArea { id: dockTap; anchors.fill: parent; onClicked: tapped() }
        }
    }
}
