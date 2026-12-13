import QtQuick
import Qt5Compat.GraphicalEffects
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import "../components"
import "../services"
import "../theme"

PanelWindow {
    id: pickerWindow

    property bool closing: false
    property int windowStart: 0
    property real wheelAccumulator: 0

    readonly property var monitor: Hyprland.monitorFor(screen)
    readonly property bool focused: {
        var current = Hyprland.focusedMonitor;
        return monitor !== null && current !== null && monitor.name === current.name;
    }
    readonly property bool active: WallpaperPicker.active && focused

    readonly property int visibleCount: (screen && screen.width >= 1500) ? 5 : 3
    readonly property int cardWidth: 150
    readonly property int cardHeight: 105
    readonly property int cardSpacing: 12
    readonly property int stripWidth: visibleCount * cardWidth + (visibleCount - 1) * cardSpacing
    readonly property int cardWidthTotal: stripWidth + 24
    readonly property int cardHeightTotal: 157

    readonly property bool moreLeft: windowStart > 0
    readonly property bool moreRight: windowStart + visibleCount < WallpaperPicker.items.length
    readonly property bool overflow: moreLeft || moreRight
    // Width of the faded edge, as a fraction of the strip
    readonly property real fadeStop: Math.min(0.3, 44 / Math.max(1, stripWidth))

    readonly property var visibleItems: {
        var start = pickerWindow.windowStart;
        return WallpaperPicker.items.slice(start, start + pickerWindow.visibleCount);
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
    focusable: true

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-picker"
    WlrLayershell.keyboardFocus: active ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    onActiveChanged: {
        if (active) {
            closing = false;
            closeTimer.stop();
            cardRoot.forceActiveFocus();
        } else {
            closing = true;
            closeTimer.restart();
        }
    }

    Timer {
        id: closeTimer
        interval: 220
        repeat: false
        onTriggered: pickerWindow.closing = false
    }

    function clampWindow() {
        var maxStart = Math.max(0, WallpaperPicker.items.length - visibleCount);
        if (windowStart > maxStart)
            windowStart = maxStart;
        if (windowStart < 0)
            windowStart = 0;
    }

    function ensureWindow() {
        var old = windowStart;
        var idx = WallpaperPicker.currentIndex;

        if (idx < windowStart)
            windowStart = idx;
        else if (idx >= windowStart + visibleCount)
            windowStart = idx - visibleCount + 1;

        clampWindow();

        if (windowStart !== old) {
            slideAnim.stop();
            slideAnim.from = windowStart > old ? (cardWidth + cardSpacing) : -(cardWidth + cardSpacing);
            slideAnim.to = 0;
            slideAnim.start();
        }
    }

    Connections {
        target: WallpaperPicker

        function onCurrentIndexChanged() { pickerWindow.ensureWindow(); }
        function onItemsChanged() {
            pickerWindow.windowStart = 0;
            pickerWindow.ensureWindow();
        }
    }

    // Clicking outside the card closes the picker.
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: WallpaperPicker.close()
    }

    Rectangle {
        id: cardRoot

        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: 76

        width: cardWidthTotal
        height: cardHeightTotal
        radius: 12

        color: Qt.rgba(Theme.background.r, Theme.background.g, Theme.background.b, 0.70)
        border.width: 1
        border.color: Qt.rgba(Theme.color8.r, Theme.color8.g, Theme.color8.b, 0.30)

        focus: pickerWindow.active
        enabled: pickerWindow.active

        transformOrigin: Item.Top
        opacity: pickerWindow.active ? 1 : 0
        scale: pickerWindow.active ? 1 : 0.96
        transform: Translate {
            y: pickerWindow.active ? 0 : -28
            Behavior on y {
                NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
            }
        }

        Behavior on color { ColorAnimation { duration: 400 } }
        Behavior on border.color { ColorAnimation { duration: 400 } }
        Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutQuad } }
        Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutBack } }

        Keys.onPressed: (event) => {
            if (WallpaperPicker.applying && event.key !== Qt.Key_Escape) {
                event.accepted = true;
                return;
            }

            switch (event.key) {
            case Qt.Key_Left:
                WallpaperPicker.step(-1);
                break;
            case Qt.Key_Right:
                WallpaperPicker.step(1);
                break;
            case Qt.Key_Return:
            case Qt.Key_Enter:
            case Qt.Key_Space:
                WallpaperPicker.activateCurrent();
                break;
            case Qt.Key_Backspace:
                WallpaperPicker.goUp();
                break;
            case Qt.Key_Escape:
                WallpaperPicker.close();
                break;
            default:
                event.accepted = false;
                return;
            }
            event.accepted = true;
        }

        // Swallow clicks on the card's empty areas.
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
        }

        WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad

            onWheel: (event) => {
                if (WallpaperPicker.applying) {
                    event.accepted = true;
                    return;
                }

                var dx = event.angleDelta.x;
                var dy = event.angleDelta.y;
                var d = Math.abs(dx) >= Math.abs(dy) ? dx : dy;

                if (d === 0) {
                    event.accepted = false;
                    return;
                }

                pickerWindow.wheelAccumulator += d;
                if (Math.abs(pickerWindow.wheelAccumulator) >= 60) {
                    WallpaperPicker.step(pickerWindow.wheelAccumulator > 0 ? -1 : 1);
                    pickerWindow.wheelAccumulator = 0;
                }
                event.accepted = true;
            }
        }

        Column {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 8

            Item {
                id: header
                width: parent.width
                height: 20

                Text {
                    id: breadcrumb
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.max(0, parent.width - counter.width - 12)
                    text: "󰉋  " + WallpaperPicker.displayPath
                    elide: Text.ElideMiddle
                    font.pixelSize: Theme.fontSize - 4
                    font.family: Theme.fontFamily
                    color: Theme.foreground
                }

                Text {
                    id: counter
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: WallpaperPicker.statusText !== ""
                        ? WallpaperPicker.statusText
                        : (WallpaperPicker.items.length > 0
                            ? (WallpaperPicker.currentIndex + 1) + " / " + WallpaperPicker.items.length
                            : "")
                    font.pixelSize: Theme.fontSize - 5
                    font.family: Theme.fontFamily
                    color: WallpaperPicker.error !== ""
                        ? Theme.color9
                        : (WallpaperPicker.statusText !== "" ? Theme.accent : Theme.muted)
                }
            }

            Item {
                id: stripViewport
                width: parent.width
                height: cardHeight
                clip: true

                // Fade the content towards the edges when there are hidden cards
                layer.enabled: pickerWindow.overflow
                layer.effect: OpacityMask {
                    maskSource: fadeMask
                }

                Item {
                    id: fadeMask
                    width: stripViewport.width
                    height: stripViewport.height
                    visible: false
                    layer.enabled: true

                    LinearGradient {
                        anchors.fill: parent
                        start: Qt.point(0, 0)
                        end: Qt.point(parent.width, 0)

                        gradient: Gradient {
                            GradientStop {
                                position: 0
                                color: pickerWindow.moreLeft ? "transparent" : "white"
                            }
                            GradientStop {
                                position: pickerWindow.fadeStop
                                color: "white"
                            }
                            GradientStop {
                                position: 1 - pickerWindow.fadeStop
                                color: "white"
                            }
                            GradientStop {
                                position: 1
                                color: pickerWindow.moreRight ? "transparent" : "white"
                            }
                        }
                    }
                }

                Row {
                    id: stripRow
                    spacing: cardSpacing

                    Repeater {
                        model: pickerWindow.visibleItems

                        delegate: WallpaperCard {
                            itemData: modelData
                            focused: (pickerWindow.windowStart + index) === WallpaperPicker.currentIndex

                            onActivated: WallpaperPicker.activate(modelData)
                            onHovered: WallpaperPicker.setIndex(pickerWindow.windowStart + index)
                        }
                    }
                }

                Text {
                    anchors.centerIn: parent
                    visible: WallpaperPicker.items.length === 0
                    text: WallpaperPicker.scanning ? "Scanning wallpapers…" : "No wallpapers here"
                    font.pixelSize: Theme.fontSize - 3
                    font.family: Theme.fontFamily
                    color: Theme.muted
                }
            }
        }

        NumberAnimation {
            id: slideAnim
            target: stripRow
            property: "x"
            duration: 170
            easing.type: Easing.OutCubic
        }
    }
}
