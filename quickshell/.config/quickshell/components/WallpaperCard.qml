import QtQuick
import "../theme"
import "../services"

Item {
    id: root

    property var itemData: null
    property bool focused: false

    signal activated()
    signal hovered()

    readonly property bool isParent: itemData !== null && itemData.type === "parent"
    readonly property bool isFolder: itemData !== null && itemData.type === "folder"
    readonly property bool isImage: itemData !== null && itemData.type === "image"

    readonly property string imagePath: {
        if (!itemData)
            return "";
        if (itemData.type === "image")
            return itemData.path;
        if (itemData.type === "folder")
            return itemData.cover ?? "";
        return "";
    }

    readonly property string thumbPath: imagePath !== "" ? WallpaperPicker.thumbPathFor(imagePath) : ""
    readonly property bool thumbReady: imagePath !== "" &&
        (WallpaperPicker.thumbState[imagePath]?.ready === true)

    readonly property color cardColor: Qt.rgba(Theme.background.r, Theme.background.g, Theme.background.b, 0.92)

    width: 150
    height: 105

    scale: focused ? 1 : 0.95
    opacity: focused ? 1 : 0.62

    Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
    Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutQuad } }

    onImagePathChanged: requestThumb()
    Component.onCompleted: requestThumb()

    function requestThumb() {
        if (root.imagePath !== "")
            WallpaperPicker.requestThumb(root.imagePath);
    }

    Rectangle {
        anchors.fill: parent
        radius: 10
        color: root.cardColor

        Behavior on color { ColorAnimation { duration: 400 } }
    }

    Image {
        anchors.fill: parent
        source: root.thumbReady ? "file://" + root.thumbPath : ""
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: true
        smooth: true
        visible: root.thumbReady
    }

    // Placeholder when there is no generated thumbnail yet
    Rectangle {
        anchors.fill: parent
        radius: 10
        visible: !root.thumbReady
        color: Qt.rgba(Theme.color8.r, Theme.color8.g, Theme.color8.b, 0.10)

        Text {
            anchors.centerIn: parent
            text: root.isParent ? "󰉖" : (root.isFolder ? "󰉋" : "󰋩")
            font.pixelSize: 30
            font.family: Theme.iconFontFamily
            color: Theme.muted
        }
    }

    // Folder / parent glyph, a small badge so the cover stays visible
    Text {
        anchors {
            left: parent.left
            top: parent.top
            margins: 6
        }
        visible: root.thumbReady && (root.isParent || root.isFolder)
        text: root.isParent ? "󰉖" : "󰉋"
        font.pixelSize: 15
        font.family: Theme.iconFontFamily
        color: Theme.foreground
        style: Text.Outline
        styleColor: Qt.rgba(0, 0, 0, 0.6)
    }

    // Bottom label
    Rectangle {
        anchors {
            left: parent.left
            right: parent.right
            bottom: parent.bottom
            leftMargin: 2
            rightMargin: 2
            bottomMargin: 2
        }
        height: 26
        radius: 8
        color: Qt.rgba(0, 0, 0, 0.55)

        Text {
            anchors {
                fill: parent
                leftMargin: 7
                rightMargin: 7
            }
            text: {
                if (!root.itemData)
                    return "";
                if (root.isParent)
                    return "󰉖  ..";
                if (root.isFolder)
                    return "󰉋  " + root.itemData.name;
                return "󰋩  " + root.itemData.name;
            }
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideMiddle
            font.pixelSize: Theme.fontSize - 4
            font.family: Theme.fontFamily
            color: Theme.foreground
        }
    }

    // Recursive image count badge
    Rectangle {
        visible: root.isFolder && root.itemData && root.itemData.count > 0
        anchors {
            top: parent.top
            right: parent.right
            margins: 6
        }
        width: countText.implicitWidth + 10
        height: 18
        radius: 9
        color: Qt.rgba(Theme.background.r, Theme.background.g, Theme.background.b, 0.8)
        border.width: 1
        border.color: Qt.rgba(Theme.color8.r, Theme.color8.g, Theme.color8.b, 0.3)

        Text {
            id: countText
            anchors.centerIn: parent
            text: root.itemData && root.itemData.count !== undefined ? root.itemData.count : ""
            font.pixelSize: Theme.fontSize - 6
            font.family: Theme.fontFamily
            color: Theme.foreground
        }
    }

    // Focus ring
    Rectangle {
        anchors.fill: parent
        radius: 10
        color: "transparent"
        border.width: root.focused ? 2 : 1
        border.color: root.focused
            ? Theme.accent
            : Qt.rgba(Theme.color8.r, Theme.color8.g, Theme.color8.b, 0.25)

        Behavior on border.color { ColorAnimation { duration: 180 } }
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton
        onClicked: root.activated()
        onEntered: root.hovered()
    }
}
