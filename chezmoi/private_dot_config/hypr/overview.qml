import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

PanelWindow {
    id: overlay
    screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "window-overview"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    color: "#171b22"

    function choose(window) {
        if (window && /^[0-9a-f]+$/i.test(window.address)) {
            visible = false
            Quickshell.execDetached(["hyprctl", "dispatch",
                'hl.dsp.focus({ window = "address:0x' + window.address + '" })'])
        }
        Qt.quit()
    }

    GridView {
        id: grid
        anchors.fill: parent
        anchors.margins: 24
        focus: true
        clip: true
        model: Hyprland.toplevels
        readonly property int columns: Math.max(1, Math.min(count, Math.floor(width / 230),
                                                Math.ceil(Math.sqrt(count * width / height / 1.6))))
        cellWidth: width / columns
        cellHeight: Math.max(140, Math.min(360, height / Math.max(1, Math.ceil(count / columns))))
        keyNavigationEnabled: true
        Keys.onEscapePressed: Qt.quit()
        Keys.onReturnPressed: overlay.choose(currentItem?.modelData)
        Keys.onEnterPressed: overlay.choose(currentItem?.modelData)
        property string initialAddress: (Quickshell.env("OVERVIEW_INITIAL") || "").replace(/^0x/, "")
        onCountChanged: Qt.callLater(function() {
            if (!initialAddress) return
            const index = Hyprland.toplevels.values.findIndex(w => w.address === initialAddress)
            if (index >= 0) {
                currentIndex = index
                initialAddress = ""
            }
        })
        delegate: Item {
            id: tile
            required property var modelData
            readonly property string appId: modelData.wayland?.appId || modelData.lastIpcObject.class || ""
            width: grid.cellWidth
            height: grid.cellHeight
            Rectangle {
                anchors.fill: parent
                anchors.margins: 6
                radius: 10
                color: "#262d38"
                border.width: tile.GridView.isCurrentItem ? 3 : 0
                border.color: "#9dcaff"

                Item {
                    anchors { top: parent.top; left: parent.left; right: parent.right; bottom: title.top; margins: 10 }
                    ScreencopyView {
                        id: preview
                        anchors.centerIn: parent
                        captureSource: tile.modelData.wayland
                        constraintSize: Qt.size(parent.width, parent.height)
                        live: false
                    }
                    Image {
                        anchors.centerIn: parent
                        width: 48; height: 48
                        visible: !preview.hasContent
                        source: Quickshell.iconPath(tile.appId, true) || "file:///usr/share/icons/Adwaita/scalable/mimetypes/application-x-executable.svg"
                    }
                }
                Text {
                    id: title
                    anchors { bottom: app.top; left: parent.left; right: parent.right; margins: 10; bottomMargin: 2 }
                    color: "white"; font.pixelSize: 16
                    elide: Text.ElideRight
                    text: tile.modelData.title
                }
                Text {
                    id: app
                    anchors { bottom: parent.bottom; left: parent.left; right: parent.right; margins: 10 }
                    color: "#b6bfce"; font.pixelSize: 13
                    elide: Text.ElideRight
                    text: tile.appId
                }
                TapHandler { onTapped: overlay.choose(tile.modelData) }
            }
        }
    }

    Text {
        anchors.centerIn: parent
        visible: grid.count === 0
        color: "white"
        text: "No open windows"
    }
}
