// PhoneShell.qml
// Root shell: manages StackView transition from LockScreen → HomeView
// Launch with:  qml /usr/share/phone-shell/PhoneShell.qml
//           or:  qmlscene /usr/share/phone-shell/PhoneShell.qml
// Qt 5.15+ / Qt Quick 2.15

import QtQuick 2.15
import QtQuick.Controls 2.15

ApplicationWindow {
    id: root
    title: "Phone Shell"
    width:  390
    height: 844
    visible: true
    color: "#000000"

    // Full-screen on real hardware
    Component.onCompleted: {
        if (Qt.platform.os !== "windows") {
            root.showFullScreen()
        }
    }

    StackView {
        id: stack
        anchors.fill: parent

        // Fade transition
        pushEnter: Transition {
            NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 400; easing.type: Easing.OutCubic }
        }
        pushExit: Transition {
            NumberAnimation { property: "opacity"; from: 1; to: 0; duration: 300; easing.type: Easing.InCubic }
        }
        popEnter: Transition {
            NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 400; easing.type: Easing.OutCubic }
        }
        popExit: Transition {
            NumberAnimation { property: "opacity"; from: 1; to: 0; duration: 300; easing.type: Easing.InCubic }
        }

        initialItem: lockScreenComponent
    }

    // ── Lock Screen ───────────────────────────────────────────────────────────
    Component {
        id: lockScreenComponent
        LockScreen {
            width:  root.width
            height: root.height
            onUnlocked: {
                stack.push(homeViewComponent)
            }
        }
    }

    // ── Home Screen ───────────────────────────────────────────────────────────
    Component {
        id: homeViewComponent
        HomeView {
            width:  root.width
            height: root.height

            // Wire app launch signal to process launcher
            onAppLaunched: function(appName, execPath) {
                console.log("[PhoneShell] Launching:", appName, execPath)
                launcher.launch(execPath)
            }

            // Long-press home bar → return to lock screen
            onReturnToLock: {
                stack.pop()
            }
        }
    }

    // ── Process launcher (QML-side shim) ─────────────────────────────────────
    // In a full Qt C++ build, replace with a proper QProcess wrapper.
    // This uses Qt.openUrlExternally as a fallback for .desktop-style URIs.
    QtObject {
        id: launcher
        function launch(path) {
            if (path.startsWith("http")) {
                Qt.openUrlExternally(path)
            } else {
                // Requires Qt.createQmlObject or a C++ backend
                console.log("[Launcher] exec:", path)
            }
        }
    }
}
