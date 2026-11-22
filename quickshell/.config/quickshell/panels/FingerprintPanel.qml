import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import "../services"
import "../theme"

// Icon-only fingerprint status. Color and motion carry the state:
// muted = waiting, accent + scan = reading, teal = matched, red = retry.
PanelWindow {
    id: fingerprintWindow

    property bool closing: false

    readonly property var monitor: Hyprland.monitorFor(screen)
    readonly property bool focused: {
        var current = Hyprland.focusedMonitor;
        return monitor !== null && current !== null && monitor.name === current.name;
    }
    readonly property bool active: Fingerprint.active && focused
    readonly property bool scanning: Fingerprint.state === "waiting" || Fingerprint.state === "scanning"

    readonly property color iconColor: {
        if (Fingerprint.state === "success")
            return Theme.color3;
        if (Fingerprint.state === "fail")
            return Theme.color9;
        if (Fingerprint.state === "scanning")
            return Theme.accent;
        return Theme.color8;
    }

    visible: active || closing

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    focusable: false

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-fingerprint"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    mask: Region {
        item: badge
        radius: 16
    }

    onActiveChanged: {
        if (active) {
            closing = false;
        } else {
            closing = true;
            closeTimer.restart();
        }
    }

    Connections {
        target: Fingerprint

        function onStateChanged() {
            if (Fingerprint.state === "success" || Fingerprint.state === "fail")
                popAnim.start();
            if (Fingerprint.state === "fail")
                shakeAnim.start();
        }
    }

    Timer {
        id: closeTimer
        interval: 180
        onTriggered: fingerprintWindow.closing = false
    }

    Item {
        id: badge

        anchors {
            horizontalCenter: parent.horizontalCenter
            top: parent.top
            topMargin: 96
        }

        width: 72
        height: 72

        opacity: fingerprintWindow.active ? 1 : 0
        scale: fingerprintWindow.active ? 1 : 0.85

        transform: Translate {
            y: fingerprintWindow.active ? 0 : -12

            Behavior on y {
                NumberAnimation {
                    duration: fingerprintWindow.active ? 220 : 140
                    easing.type: Easing.OutCubic
                }
            }
        }

        Behavior on opacity {
            NumberAnimation {
                duration: fingerprintWindow.active ? 180 : 140
                easing.type: Easing.OutQuad
            }
        }

        Behavior on scale {
            NumberAnimation {
                duration: fingerprintWindow.active ? 260 : 140
                easing.type: Easing.OutBack
            }
        }

        Rectangle {
            anchors.fill: parent
            radius: 16
            color: Qt.rgba(Theme.background.r, Theme.background.g, Theme.background.b, 0.9)
            border.width: 1
            border.color: Qt.rgba(Theme.color8.r, Theme.color8.g, Theme.color8.b, 0.4)
        }

        Rectangle {
            id: halo

            anchors.centerIn: parent
            width: 58
            height: 58
            radius: 16
            color: "transparent"
            border.width: 1
            border.color: fingerprintWindow.iconColor
            visible: fingerprintWindow.scanning

            SequentialAnimation on opacity {
                loops: Animation.Infinite
                running: halo.visible
                NumberAnimation {
                    from: 0.7
                    to: 0
                    duration: 1300
                    easing.type: Easing.OutQuad
                }
                NumberAnimation {
                    from: 0
                    to: 0.7
                    duration: 800
                    easing.type: Easing.InQuad
                }
            }

            NumberAnimation on scale {
                loops: Animation.Infinite
                running: halo.visible
                from: 0.75
                to: 1.25
                duration: 1300
                easing.type: Easing.OutSine
            }
        }

        Item {
            anchors.centerIn: parent
            width: 48
            height: 48
            clip: true

            Text {
                id: glyph

                anchors.centerIn: parent
                text: "" // nf-md-fingerprint
                font.family: "AtkynsonMono Nerd Font Propo"
                font.pixelSize: 38
                color: fingerprintWindow.iconColor
            }

            Rectangle {
                id: scanline

                anchors.horizontalCenter: parent.horizontalCenter
                y: 4
                width: 32
                height: 2
                radius: 1
                color: fingerprintWindow.iconColor
                opacity: 0.8
                visible: Fingerprint.state === "scanning"

                SequentialAnimation on y {
                    loops: Animation.Infinite
                    running: scanline.visible
                    NumberAnimation {
                        from: 4
                        to: 42
                        duration: 900
                        easing.type: Easing.InOutSine
                    }
                    NumberAnimation {
                        from: 42
                        to: 4
                        duration: 900
                        easing.type: Easing.InOutSine
                    }
                }
            }
        }

        SequentialAnimation {
            id: popAnim

            NumberAnimation {
                target: glyph
                property: "scale"
                from: 0.8
                to: 1.18
                duration: 140
                easing.type: Easing.OutQuad
            }
            NumberAnimation {
                target: glyph
                property: "scale"
                to: 1
                duration: 240
                easing.type: Easing.OutBack
            }
        }

        SequentialAnimation {
            id: shakeAnim

            NumberAnimation {
                target: glyph
                property: "rotation"
                from: -10
                to: 10
                duration: 70
            }
            NumberAnimation {
                target: glyph
                property: "rotation"
                to: -7
                duration: 90
            }
            NumberAnimation {
                target: glyph
                property: "rotation"
                to: 0
                duration: 110
                easing.type: Easing.OutSine
            }
        }
    }
}
