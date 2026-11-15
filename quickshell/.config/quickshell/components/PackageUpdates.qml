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

    // Number of packages waiting to be installed/upgraded
    property int count: 0
    property bool checking: false

    readonly property color stateColor: count > 0 ? Theme.color11 : Theme.color4

    function refresh() {
        if (!updatesProc.running) {
            checking = true;
            updatesProc.running = true;
        }
    }

    Process {
        id: updatesProc
        // Prefer yay/paru so AUR updates are included too
        command: ["sh", "-c", "if command -v yay >/dev/null 2>&1; then yay -Qu 2>/dev/null; elif command -v paru >/dev/null 2>&1; then paru -Qu 2>/dev/null; elif command -v checkupdates >/dev/null 2>&1; then checkupdates 2>/dev/null; else pacman -Qu 2>/dev/null; fi | wc -l"]
        running: false

        stdout: SplitParser {
            onRead: data => {
                var n = parseInt(data.trim());
                root.count = isNaN(n) ? 0 : n;
                root.checking = false;
            }
        }

        onExited: root.checking = false
    }

    // Only check at startup and when the widget is clicked
    Component.onCompleted: refresh()
    onClicked: refresh()

    RowLayout {
        id: contentRow
        spacing: 6
        anchors.verticalCenter: parent.verticalCenter

        Text {
            id: packageIcon
            text: "󰏗"
            color: root.stateColor
            font.pixelSize: Theme.fontSize
            font.family: Theme.iconFontFamily
            Layout.alignment: Qt.AlignBaseline
            rotation: 0

            Behavior on color { ColorAnimation { duration: 400 } }

            RotationAnimation on rotation {
                running: root.checking
                loops: Animation.Infinite
                from: 0
                to: 360
                duration: 900
            }
        }

        Text {
            text: root.count > 99 ? "99+" : root.count
            visible: root.count > 0
            color: root.stateColor
            font.pixelSize: Theme.fontSize
            font.bold: true
            font.family: Theme.fontFamily
            Layout.alignment: Qt.AlignBaseline

            Behavior on color { ColorAnimation { duration: 400 } }
        }
    }
}
