import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../theme"

MouseArea {
    id: root
    implicitWidth: contentRow.implicitWidth
    implicitHeight: 40
    hoverEnabled: true

    property var targetSector: null

    readonly property string homeDir: Quickshell.env("HOME") || ""
    readonly property string statePath: homeDir + "/.cache/hyprcaffeine/state.json"

    // Bumped whenever the state file is reloaded to force bindings to re-evaluate
    property bool stateRevision: false
    property int nowTick: 0

    readonly property var stateData: {
        stateRevision;
        try {
            var raw = stateFile.text();
            if (raw && raw.trim() !== "") {
                return JSON.parse(raw);
            }
        } catch (e) {
            // Ignore temporary parse errors while HyprCaffeine writes the file
        }
        return null;
    }

    readonly property string status: stateData && stateData.status ? stateData.status : "inactive"
    readonly property int duration: stateData && stateData.duration !== undefined ? stateData.duration : 0
    readonly property string activatedAt: stateData && stateData.activated_at !== undefined ? String(stateData.activated_at) : ""
    readonly property bool monitorOn: stateData ? !!stateData.monitor : false
    readonly property bool lidOn: stateData ? !!stateData.lid : false

    readonly property real remainingSeconds: {
        nowTick; // Establish dependency for the live countdown
        if (status !== "active" || duration <= 0) return 0;
        var started = parseInt(activatedAt);
        if (isNaN(started) || started <= 0) return duration;
        return Math.max(0, duration - (Date.now() / 1000 - started));
    }

    readonly property bool idleActive: status === "active" && (duration === 0 || remainingSeconds > 0)
    readonly property bool anyActive: idleActive || monitorOn || lidOn

    readonly property string icon: anyActive ? "󰅶" : "󰛊"
    readonly property color stateColor: anyActive ? Theme.accent : Theme.muted

    readonly property var presets: [
        { label: "15m", value: "15m", seconds: 900 },
        { label: "30m", value: "30m", seconds: 1800 },
        { label: "1h", value: "1h", seconds: 3600 },
        { label: "2h", value: "2h", seconds: 7200 },
        { label: "∞", value: "infinite", seconds: 0 }
    ]

    function formatRemaining(seconds) {
        var total = Math.max(0, Math.ceil(seconds));
        if (total >= 3600) {
            var hours = Math.floor(total / 3600);
            var mins = Math.floor((total % 3600) / 60);
            return hours + "h" + (mins > 0 ? " " + mins + "m" : "");
        }
        if (total >= 60) return Math.floor(total / 60) + "m";
        return total + "s";
    }

    function isPresetActive(seconds) {
        return idleActive && duration === seconds;
    }

    function runAction(args) {
        Quickshell.execDetached(["hyprcaffeine"].concat(args));
    }

    function forceReload() {
        stateFile.reload();
        stateRevision = !stateRevision;
    }

    FileView {
        id: stateFile
        path: root.statePath
        watchChanges: true
        onFileChanged: root.forceReload()
    }

    // Keep the bar countdown live while a finite timer is running
    Timer {
        interval: 1000
        running: root.idleActive && root.duration > 0
        repeat: true
        onTriggered: root.nowTick++
    }

    // Fallback refresh while the popup is open
    Timer {
        interval: 750
        running: caffeinePopup.visible
        repeat: true
        onTriggered: root.forceReload()
    }

    readonly property string stateLabel: {
        if (root.idleActive) {
            if (root.duration === 0) return "Active · infinite";
            return "Active · " + root.formatRemaining(root.remainingSeconds) + " left";
        }
        if (root.monitorOn || root.lidOn) return "Hardware inhibitors active";
        return "Inactive";
    }

    onClicked: {
        if (caffeinePopup.visible) {
            caffeinePopup.close();
        } else {
            caffeinePopup.open();
        }
    }

    RowLayout {
        id: contentRow
        spacing: 6
        anchors.verticalCenter: parent.verticalCenter

        Text {
            text: root.icon
            color: root.stateColor
            font.pixelSize: Theme.fontSize
            font.family: Theme.iconFontFamily
            Layout.alignment: Qt.AlignBaseline

            Behavior on color { ColorAnimation { duration: 400 } }
        }

        Text {
            text: root.duration === 0 ? "∞" : root.formatRemaining(root.remainingSeconds)
            visible: root.idleActive
            color: root.stateColor
            font.pixelSize: Theme.fontSize
            font.bold: true
            font.family: Theme.fontFamily
            Layout.alignment: Qt.AlignBaseline

            Behavior on color { ColorAnimation { duration: 400 } }
        }
    }

    // Popup window for Caffeine controls - renders as a separate Wayland surface
    PopupWindow {
        id: caffeinePopup
        visible: false

        anchor {
            item: root.targetSector
            edges: Edges.Bottom | Edges.Right
            gravity: Edges.Bottom | Edges.Left
            margins {
                top: 8
            }
        }

        implicitWidth: root.targetSector ? root.targetSector.width : 260
        implicitHeight: popupContent.implicitHeight + 24 + 6
        color: "transparent"

        function open() {
            caffeinePopup.visible = true;
            openAnimation.start();
        }

        function close() {
            closeAnimation.start();
        }

        SequentialAnimation {
            id: openAnimation
            PropertyAction { target: popupCard; property: "opacity"; value: 0 }
            PropertyAction { target: popupCard; property: "scale"; value: 0.9 }
            ParallelAnimation {
                NumberAnimation { target: popupCard; property: "opacity"; to: 1; duration: 180; easing.type: Easing.OutQuad }
                NumberAnimation { target: popupCard; property: "scale"; to: 1; duration: 180; easing.type: Easing.OutBack }
            }
        }

        SequentialAnimation {
            id: closeAnimation
            ParallelAnimation {
                NumberAnimation { target: popupCard; property: "opacity"; to: 0; duration: 150; easing.type: Easing.OutQuad }
                NumberAnimation { target: popupCard; property: "scale"; to: 0.9; duration: 150; easing.type: Easing.OutQuad }
            }
            PropertyAction { target: caffeinePopup; property: "visible"; value: false }
        }

        Rectangle {
            id: popupCard
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: popupContent.implicitHeight + 24
            radius: 10
            color: Qt.rgba(Theme.background.r, Theme.background.g, Theme.background.b, 0.75)
            border.width: 1
            border.color: Qt.rgba(Theme.color8.r, Theme.color8.g, Theme.color8.b, 0.25)

            Behavior on color { ColorAnimation { duration: 400 } }
            Behavior on border.color { ColorAnimation { duration: 400 } }

            Column {
                id: popupContent
                anchors.fill: parent
                anchors.margins: 12
                spacing: 12

                // Header
                RowLayout {
                    width: parent.width
                    spacing: 10

                    Text {
                        text: root.icon
                        font.pixelSize: Theme.fontSize + 8
                        font.family: Theme.iconFontFamily
                        color: root.stateColor
                        Layout.alignment: Qt.AlignVCenter

                        Behavior on color { ColorAnimation { duration: 400 } }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        Text {
                            text: "Caffeine"
                            font.pixelSize: Theme.fontSize - 1
                            font.family: Theme.fontFamily
                            font.bold: true
                            color: Theme.accent
                            Layout.fillWidth: true
                            elide: Text.ElideRight

                            Behavior on color { ColorAnimation { duration: 400 } }
                        }

                        Text {
                            text: root.stateLabel
                            font.pixelSize: Theme.fontSize - 3
                            font.family: Theme.fontFamily
                            color: root.anyActive ? Theme.foreground : Theme.muted
                            Layout.fillWidth: true
                            elide: Text.ElideRight

                            Behavior on color { ColorAnimation { duration: 400 } }
                        }
                    }
                }

                // Separator
                Rectangle {
                    width: parent.width
                    height: 1
                    color: Qt.rgba(Theme.color8.r, Theme.color8.g, Theme.color8.b, 0.2)
                    Behavior on color { ColorAnimation { duration: 400 } }
                }

                // Sleep inhibition timers
                Column {
                    width: parent.width
                    spacing: 8

                    Text {
                        text: "SLEEP INHIBITION"
                        font.pixelSize: Theme.fontSize - 5
                        font.family: Theme.fontFamily
                        font.bold: true
                        font.letterSpacing: 1
                        color: Theme.muted

                        Behavior on color { ColorAnimation { duration: 400 } }
                    }

                    Row {
                        id: presetRow
                        width: parent.width
                        spacing: 6

                        Repeater {
                            model: root.presets

                            delegate: Rectangle {
                                id: presetButton
                                readonly property bool selected: root.isPresetActive(modelData.seconds)

                                width: (presetRow.width - presetRow.spacing * (root.presets.length - 1)) / root.presets.length
                                height: 32
                                radius: 6
                                color: presetMouse.containsMouse
                                    ? Qt.rgba(Theme.color8.r, Theme.color8.g, Theme.color8.b, 0.25)
                                    : Qt.rgba(Theme.color8.r, Theme.color8.g, Theme.color8.b, 0.12)
                                border.width: 1
                                border.color: selected
                                    ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.7)
                                    : Qt.rgba(Theme.color8.r, Theme.color8.g, Theme.color8.b, 0.25)

                                Behavior on color { ColorAnimation { duration: 150 } }
                                Behavior on border.color { ColorAnimation { duration: 150 } }

                                Text {
                                    anchors.centerIn: parent
                                    text: modelData.label
                                    font.pixelSize: Theme.fontSize - 4
                                    font.family: Theme.fontFamily
                                    font.bold: presetButton.selected
                                    color: presetButton.selected ? Theme.accent : Theme.foreground

                                    Behavior on color { ColorAnimation { duration: 150 } }
                                }

                                MouseArea {
                                    id: presetMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    onClicked: root.runAction(["on", modelData.value])
                                }
                            }
                        }
                    }

                    // Deactivate sleep inhibition
                    Rectangle {
                        width: parent.width
                        height: 32
                        radius: 6
                        visible: root.idleActive
                        color: turnOffMouse.containsMouse
                            ? Qt.rgba(Theme.color9.r, Theme.color9.g, Theme.color9.b, 0.25)
                            : Qt.rgba(Theme.color9.r, Theme.color9.g, Theme.color9.b, 0.12)
                        border.width: 1
                        border.color: Qt.rgba(Theme.color9.r, Theme.color9.g, Theme.color9.b, 0.5)

                        Behavior on color { ColorAnimation { duration: 150 } }

                        Row {
                            anchors.centerIn: parent
                            spacing: 6

                            Text {
                                text: "󰤆"
                                font.pixelSize: Theme.fontSize - 4
                                font.family: Theme.iconFontFamily
                                color: Theme.color9
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: "Turn off sleep inhibition"
                                font.pixelSize: Theme.fontSize - 4
                                font.family: Theme.fontFamily
                                color: Theme.color9
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: turnOffMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: root.runAction(["off"])
                        }
                    }
                }

                // Separator
                Rectangle {
                    width: parent.width
                    height: 1
                    color: Qt.rgba(Theme.color8.r, Theme.color8.g, Theme.color8.b, 0.2)
                    Behavior on color { ColorAnimation { duration: 400 } }
                }

                // Hardware inhibitors
                Column {
                    width: parent.width
                    spacing: 8

                    Text {
                        text: "HARDWARE"
                        font.pixelSize: Theme.fontSize - 5
                        font.family: Theme.fontFamily
                        font.bold: true
                        font.letterSpacing: 1
                        color: Theme.muted

                        Behavior on color { ColorAnimation { duration: 400 } }
                    }

                    // Keep display on
                    Rectangle {
                        id: monitorRow
                        width: parent.width
                        height: 36
                        radius: 6
                        color: root.monitorOn
                            ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.12)
                            : (monitorMouse.containsMouse
                                ? Qt.rgba(Theme.color8.r, Theme.color8.g, Theme.color8.b, 0.22)
                                : Qt.rgba(Theme.color8.r, Theme.color8.g, Theme.color8.b, 0.1))
                        border.width: 1
                        border.color: root.monitorOn
                            ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.55)
                            : Qt.rgba(Theme.color8.r, Theme.color8.g, Theme.color8.b, 0.25)

                        Behavior on color { ColorAnimation { duration: 150 } }
                        Behavior on border.color { ColorAnimation { duration: 150 } }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 8

                            Text {
                                text: "󰍹"
                                font.pixelSize: Theme.fontSize - 3
                                font.family: Theme.iconFontFamily
                                color: root.monitorOn ? Theme.accent : Theme.muted

                                Behavior on color { ColorAnimation { duration: 150 } }
                            }

                            Text {
                                text: "Keep display on"
                                font.pixelSize: Theme.fontSize - 4
                                font.family: Theme.fontFamily
                                color: root.monitorOn ? Theme.foreground : Theme.muted
                                Layout.fillWidth: true
                                elide: Text.ElideRight

                                Behavior on color { ColorAnimation { duration: 150 } }
                            }

                            Rectangle {
                                Layout.preferredWidth: 32
                                Layout.preferredHeight: 18
                                radius: 9
                                color: root.monitorOn
                                    ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.8)
                                    : Qt.rgba(Theme.color8.r, Theme.color8.g, Theme.color8.b, 0.3)

                                Behavior on color { ColorAnimation { duration: 150 } }

                                Rectangle {
                                    width: 14
                                    height: 14
                                    radius: 7
                                    y: 2
                                    x: root.monitorOn ? parent.width - width - 2 : 2
                                    color: root.monitorOn ? Theme.background : Theme.muted

                                    Behavior on x { NumberAnimation { duration: 150; easing.type: Easing.OutQuad } }
                                    Behavior on color { ColorAnimation { duration: 150 } }
                                }
                            }
                        }

                        MouseArea {
                            id: monitorMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: root.runAction(["monitor", "toggle"])
                        }
                    }

                    // Block lid close
                    Rectangle {
                        id: lidRow
                        width: parent.width
                        height: 36
                        radius: 6
                        color: root.lidOn
                            ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.12)
                            : (lidMouse.containsMouse
                                ? Qt.rgba(Theme.color8.r, Theme.color8.g, Theme.color8.b, 0.22)
                                : Qt.rgba(Theme.color8.r, Theme.color8.g, Theme.color8.b, 0.1))
                        border.width: 1
                        border.color: root.lidOn
                            ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.55)
                            : Qt.rgba(Theme.color8.r, Theme.color8.g, Theme.color8.b, 0.25)

                        Behavior on color { ColorAnimation { duration: 150 } }
                        Behavior on border.color { ColorAnimation { duration: 150 } }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 8

                            Text {
                                text: "󰌢"
                                font.pixelSize: Theme.fontSize - 3
                                font.family: Theme.iconFontFamily
                                color: root.lidOn ? Theme.accent : Theme.muted

                                Behavior on color { ColorAnimation { duration: 150 } }
                            }

                            Text {
                                text: "Block lid-close suspend"
                                font.pixelSize: Theme.fontSize - 4
                                font.family: Theme.fontFamily
                                color: root.lidOn ? Theme.foreground : Theme.muted
                                Layout.fillWidth: true
                                elide: Text.ElideRight

                                Behavior on color { ColorAnimation { duration: 150 } }
                            }

                            Rectangle {
                                Layout.preferredWidth: 32
                                Layout.preferredHeight: 18
                                radius: 9
                                color: root.lidOn
                                    ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.8)
                                    : Qt.rgba(Theme.color8.r, Theme.color8.g, Theme.color8.b, 0.3)

                                Behavior on color { ColorAnimation { duration: 150 } }

                                Rectangle {
                                    width: 14
                                    height: 14
                                    radius: 7
                                    y: 2
                                    x: root.lidOn ? parent.width - width - 2 : 2
                                    color: root.lidOn ? Theme.background : Theme.muted

                                    Behavior on x { NumberAnimation { duration: 150; easing.type: Easing.OutQuad } }
                                    Behavior on color { ColorAnimation { duration: 150 } }
                                }
                            }
                        }

                        MouseArea {
                            id: lidMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: root.runAction(["lid", "toggle"])
                        }
                    }
                }

                // Disable every HyprCaffeine feature at once
                Rectangle {
                    width: parent.width
                    height: 32
                    radius: 6
                    visible: root.anyActive
                    color: disableAllMouse.containsMouse
                        ? Qt.rgba(Theme.color9.r, Theme.color9.g, Theme.color9.b, 0.25)
                        : Qt.rgba(Theme.color9.r, Theme.color9.g, Theme.color9.b, 0.12)
                    border.width: 1
                    border.color: Qt.rgba(Theme.color9.r, Theme.color9.g, Theme.color9.b, 0.5)

                    Behavior on color { ColorAnimation { duration: 150 } }

                    Row {
                        anchors.centerIn: parent
                        spacing: 6

                        Text {
                            text: "󰤆"
                            font.pixelSize: Theme.fontSize - 4
                            font.family: Theme.iconFontFamily
                            color: Theme.color9
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: "Disable all"
                            font.pixelSize: Theme.fontSize - 4
                            font.family: Theme.fontFamily
                            color: Theme.color9
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    MouseArea {
                        id: disableAllMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: root.runAction(["off", "--all"])
                    }
                }
            }
        }
    }
}
