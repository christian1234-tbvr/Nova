// LockScreen.qml
// Matches screenshot: large time, frosted notification cards, slide-to-unlock
// Compatible: Qt 5.15+ / Qt Quick 2.15
// Wallpaper:  /usr/share/backgrounds/custom/default-wallpaper.jpg

import QtQuick 2.15
import QtQuick.Controls 2.15
import QtQuick.Layouts 1.15

Item {
    id: lockScreen
    width: 390
    height: 844

    // ── Signals ──────────────────────────────────────────────────────────────
    signal unlocked()   // emit to switch to HomeView

    // ── Live clock ───────────────────────────────────────────────────────────
    property string currentTime: Qt.formatTime(new Date(), "h:mm")
    property string currentAmPm: Qt.formatTime(new Date(), "ap")
    property string currentDate: Qt.formatDateTime(new Date(), "dddd, MMMM d")

    Timer {
        interval: 1000; repeat: true; running: true
        onTriggered: {
            lockScreen.currentTime = Qt.formatTime(new Date(), "h:mm")
            lockScreen.currentAmPm = Qt.formatTime(new Date(), "ap")
            lockScreen.currentDate = Qt.formatDateTime(new Date(), "dddd, MMMM d")
        }
    }

    // ── Wallpaper ─────────────────────────────────────────────────────────────
    Image {
        anchors.fill: parent
        source: "file:///usr/share/backgrounds/custom/default-wallpaper.jpg"
        fillMode: Image.PreserveAspectCrop
        smooth: true
    }

    // Dim overlay so text stays readable
    Rectangle {
        anchors.fill: parent
        color: "#000000"
        opacity: 0.38
    }

    // ── Status bar ────────────────────────────────────────────────────────────
    Row {
        anchors { top: parent.top; left: parent.left; right: parent.right; topMargin: 14 }
        leftPadding: 22; rightPadding: 22
        height: 28

        Text {
            text: lockScreen.currentTime
            color: "#ffffff"
            font { pixelSize: 14; weight: Font.Medium }
        }
        Item { width: parent.width - 22*2 - implicitWidth*2; height: 1 }
        Row {
            spacing: 10
            anchors.verticalCenter: parent.verticalCenter
            Text { text: "▲▼"; color: "#ccddff"; font.pixelSize: 11 }
            Text { text: "WiFi"; color: "#ccddff"; font.pixelSize: 11 }
            Text { text: "🔋"; font.pixelSize: 14 }
        }
    }

    // ── Main column ───────────────────────────────────────────────────────────
    Column {
        anchors.fill: parent
        spacing: 0

        // ── Time display ──────────────────────────────────────────────────────
        Item {
            width: parent.width
            height: 210

            Column {
                anchors.centerIn: parent
                spacing: 6

                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 0

                    Text {
                        id: timeDisplay
                        text: lockScreen.currentTime
                        color: "#ffffff"
                        font { pixelSize: 86; weight: Font.Bold }
                        lineHeight: 0.95
                    }
                    Text {
                        text: " " + lockScreen.currentAmPm
                        color: "rgba(255,255,255,0.65)"
                        font { pixelSize: 26; weight: Font.Light }
                        anchors.bottom: timeDisplay.bottom
                        anchors.bottomMargin: 14
                    }
                }

                Text {
                    text: lockScreen.currentDate
                    color: "#64b4ff"
                    font { pixelSize: 17; weight: Font.Normal }
                    anchors.horizontalCenter: parent.horizontalCenter
                    horizontalAlignment: Text.AlignHCenter
                }
            }
        }

        // ── Notification cards ────────────────────────────────────────────────
        Column {
            width: parent.width
            spacing: 10
            leftPadding: 18; rightPadding: 18

            Repeater {
                model: ListModel {
                    ListElement {
                        nApp:  "Mail"
                        nMsg:  "You have 3 new messages"
                        nTime: "2m ago"
                        nIcon: "mail"
                    }
                    ListElement {
                        nApp:  "Messages"
                        nMsg:  "Hey! Are we still on for tonight?"
                        nTime: "5m ago"
                        nIcon: "chat"
                    }
                    ListElement {
                        nApp:  "Calendar"
                        nMsg:  "Meeting in 30 minutes"
                        nTime: "10m ago"
                        nIcon: "calendar"
                    }
                }

                delegate: Rectangle {
                    width: lockScreen.width - 36
                    height: 64
                    radius: 18
                    color: Qt.rgba(0.06, 0.08, 0.18, 0.82)
                    border.color: Qt.rgba(1, 1, 1, 0.10)
                    border.width: 1

                    RowLayout {
                        anchors { fill: parent; margins: 14 }
                        spacing: 12

                        // Icon circle
                        Rectangle {
                            width: 36; height: 36; radius: 10
                            color: Qt.rgba(0.20, 0.40, 0.86, 0.35)
                            border.color: Qt.rgba(0.39, 0.59, 1.0, 0.30)
                            border.width: 1

                            Text {
                                anchors.centerIn: parent
                                text: model.nIcon === "mail"     ? "✉"
                                    : model.nIcon === "chat"     ? "💬"
                                    : "📅"
                                font.pixelSize: 16
                                color: "#64b4ff"
                            }
                        }

                        // Text block
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            Text {
                                text: model.nApp
                                color: "#e8eaf6"
                                font { pixelSize: 13; weight: Font.SemiBold }
                            }
                            Text {
                                text: model.nMsg
                                color: "#8892b0"
                                font.pixelSize: 12
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                        }

                        Text {
                            text: model.nTime
                            color: "#606880"
                            font.pixelSize: 11
                        }
                    }
                }
            }
        }

        Item { width: 1; height: 1; Layout.fillHeight: true }
    }

    // ── Slide-to-unlock bar ───────────────────────────────────────────────────
    Item {
        id: slideArea
        anchors {
            bottom: homeBar.top
            left: parent.left; right: parent.right
            bottomMargin: 16; leftMargin: 24; rightMargin: 24
        }
        height: 56

        Rectangle {
            anchors.fill: parent
            radius: 28
            color: Qt.rgba(1, 1, 1, 0.08)
            border.color: Qt.rgba(1, 1, 1, 0.14)
            border.width: 1
        }

        Text {
            anchors.centerIn: parent
            text: "Slide to Unlock"
            color: "rgba(255,255,255,0.50)"
            font { pixelSize: 15 }
        }

        // Draggable knob
        Rectangle {
            id: knob
            x: 6; y: 7
            width: 42; height: 42
            radius: 21
            color: "#64b4ff"

            Text {
                anchors.centerIn: parent
                text: "›"
                color: "#ffffff"
                font { pixelSize: 24; weight: Font.Bold }
            }

            Behavior on x { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

            MouseArea {
                anchors.fill: parent
                drag.target: knob
                drag.axis: Drag.XAxis
                drag.minimumX: 6
                drag.maximumX: slideArea.width - knob.width - 6

                onReleased: {
                    if (knob.x > slideArea.width * 0.65) {
                        lockScreen.unlocked()
                    }
                    knob.x = 6
                }
            }
        }
    }

    // ── Home indicator bar ────────────────────────────────────────────────────
    Item {
        id: homeBar
        anchors { bottom: parent.bottom; left: parent.left; right: parent.right }
        height: 32

        Rectangle {
            width: 80; height: 4; radius: 2
            anchors.centerIn: parent
            color: "rgba(255,255,255,0.30)"
        }
    }
}
