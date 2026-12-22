import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../config"
import "../../services"
import "../Common"

// Celestial Canvas Overview — lightweight spatial minimap + DriftWM power rail.
// Supports pin, suspend/relaunch (RAM saver!), opacity cycling, close, and bookmark add/delete.
PanelWindow {
    id: win

    property bool open: true
    property bool _entered: false
    readonly property bool _shown: open && _entered
    signal closeRequested()

    // Per-window runtime opacity cycle tracker (DriftWM opacity pin is runtime-only)
    property var _opacityMap: ({})

    function cycleOpacity(winId: var): void {
        const key = String(winId);
        const cur = (win._opacityMap[key] !== undefined) ? win._opacityMap[key] : 1.0;
        const next = cur > 0.9 ? 0.85 : (cur > 0.75 ? 0.70 : 1.0);
        const copy = Object.assign({}, win._opacityMap);
        copy[key] = next;
        win._opacityMap = copy;
        DriftService.setWindowOpacity(winId, next);
    }

    function opacityLabel(winId: var): string {
        const key = String(winId);
        const cur = (win._opacityMap[key] !== undefined) ? win._opacityMap[key] : 1.0;
        return Math.round(cur * 100) + "%";
    }

    // Compute dynamic canvas bounds spanning all windows, bookmarks, and current camera
    readonly property var bounds: {
        let minX = (DriftService.camera[0] || 0) - 900;
        let maxX = (DriftService.camera[0] || 0) + 900;
        let minY = (DriftService.camera[1] || 0) - 600;
        let maxY = (DriftService.camera[1] || 0) + 600;

        const bms = DriftService.bookmarks || [];
        for (let i = 0; i < bms.length; i++) {
            minX = Math.min(minX, bms[i].x - 500);
            maxX = Math.max(maxX, bms[i].x + 500);
            minY = Math.min(minY, bms[i].y - 400);
            maxY = Math.max(maxY, bms[i].y + 400);
        }

        const wins = DriftService.windows || [];
        for (let i = 0; i < wins.length; i++) {
            const p = wins[i].pos || [0, 0];
            const s = wins[i].size || [800, 500];
            minX = Math.min(minX, p[0] - s[0] * 0.5 - 300);
            maxX = Math.max(maxX, p[0] + s[0] * 0.5 + 300);
            minY = Math.min(minY, p[1] - s[1] * 0.5 - 300);
            maxY = Math.max(maxY, p[1] + s[1] * 0.5 + 300);
        }

        return {
            minX: minX,
            maxX: maxX,
            minY: minY,
            maxY: maxY,
            spanX: Math.max(1200, maxX - minX),
            spanY: Math.max(800, maxY - minY)
        };
    }

    function mapX(cx: real, mapW: real): real {
        return ((cx - bounds.minX) / bounds.spanX) * mapW;
    }

    // DriftWM coordinates are Y-up; QML coordinates are Y-down
    function mapY(cy: real, mapH: real): real {
        return (1.0 - (cy - bounds.minY) / bounds.spanY) * mapH;
    }

    anchors {
        top: true
        left: true
        right: true
        bottom: true
    }
    color: win._shown ? Theme.scrim : "transparent"
    Behavior on color { ColorAnimation { duration: win._shown ? Theme.animPopup : Theme.animClose } }
    exclusionMode: ExclusionMode.Ignore

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "eclyra:overview"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    BackgroundEffect.blurRegion: Region { item: panel }

    Component.onCompleted: {
        DriftService.refresh();
        Qt.callLater(() => { win._entered = true; });
    }

    MouseArea {
        anchors.fill: parent
        onClicked: win.closeRequested()
    }

    Surface {
        id: panel
        width: Math.min(1020, parent.width - 36)
        height: Math.min(540, parent.height - 76)
        anchors.centerIn: parent
        elevated: true
        activeOutline: true
        focus: true
        opacity: win._shown ? 1.0 : 0.0
        scale: win._shown ? 1.0 : 0.94
        transform: Translate {
            y: win._shown ? 0 : 12
            Behavior on y { NumberAnimation { duration: win._shown ? Theme.animPopup : Theme.animClose; easing.type: win._shown ? Easing.OutCubic : Easing.InCubic } }
        }
        Behavior on opacity { NumberAnimation { duration: win._shown ? Theme.animNormal : Theme.animClose; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: win._shown ? Theme.animPopup : Theme.animClose; easing.type: win._shown ? Easing.OutCubic : Easing.InCubic } }
        Keys.onEscapePressed: win.closeRequested()

        MouseArea { anchors.fill: parent }

        Column {
            anchors.fill: parent
            anchors.margins: 14
            spacing: 10

            // Header
            Row {
                width: parent.width
                height: 28

                Row {
                    width: parent.width - rightHdr.width
                    spacing: 8
                    anchors.verticalCenter: parent.verticalCenter

                    Text {
                        text: "✦ Celestial Canvas"
                        color: Theme.textPrimary
                        font.family: Theme.fontDisplay
                        font.pixelSize: Theme.fontLg
                        font.weight: Font.Bold
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    PillBadge {
                        text: DriftService.windowCount + " windows"
                        accent: Theme.primary
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    PillBadge {
                        text: Math.round(DriftService.camera[0] || 0) + ", " + Math.round(DriftService.camera[1] || 0)
                        accent: Theme.secondary
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                Row {
                    id: rightHdr
                    spacing: 4
                    anchors.verticalCenter: parent.verticalCenter

                    Repeater {
                        model: [0.5, 0.75, 1.0]
                        delegate: CosmicButton {
                            required property real modelData
                            compact: true
                            text: Math.round(modelData * 100) + "%"
                            active: Math.abs(DriftService.zoom - modelData) < 0.05
                            onClicked: DriftService.setZoom(modelData)
                        }
                    }

                    CosmicButton {
                        compact: true
                        text: "Fit"
                        onClicked: DriftService.zoomFit()
                    }

                    CosmicButton {
                        compact: true
                        icon: "󰅖"
                        onClicked: win.closeRequested()
                    }
                }
            }

            // Main Split: Spatial Minimap (left) + Window Action Rail (right)
            Row {
                width: parent.width
                height: parent.height - 86
                spacing: 10

                // Spatial Minimap
                Rectangle {
                    id: mapArea
                    width: parent.width - 280
                    height: parent.height
                    radius: Theme.radiusMd
                    color: Theme.withAlpha(Theme.rawBackground, Theme.isDark ? 0.44 : 0.36)
                    border.width: 1
                    border.color: Theme.border
                    clip: true

                    Canvas {
                        id: gridCanvas
                        anchors.fill: parent
                        onWidthChanged: requestPaint()
                        onHeightChanged: requestPaint()
                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.clearRect(0, 0, width, height);
                            ctx.fillStyle = Theme.isDark ? "rgba(167,139,250,0.16)" : "rgba(20,24,39,0.12)";
                            const step = 32;
                            for (let x = step; x < width; x += step) {
                                for (let y = step; y < height; y += step) {
                                    ctx.fillRect(x, y, 1.5, 1.5);
                                }
                            }
                        }
                    }

                    // Click empty space on minimap to pan camera directly there
                    MouseArea {
                        anchors.fill: parent
                        onClicked: event => {
                            const cx = win.bounds.minX + (event.x / mapArea.width) * win.bounds.spanX;
                            const cy = win.bounds.minY + (1.0 - event.y / mapArea.height) * win.bounds.spanY;
                            DriftService.panTo(cx, cy);
                        }
                    }

                    // Current camera viewport frame
                    Rectangle {
                        readonly property var firstViewport: (DriftService.outputs && DriftService.outputs.length > 0 && Array.isArray(DriftService.outputs[0].viewport) && DriftService.outputs[0].viewport.length >= 2)
                            ? DriftService.outputs[0].viewport
                            : [(win.screen ? win.screen.width : 1366), (win.screen ? win.screen.height : 768)]
                        readonly property real vw: ((firstViewport[0] / Math.max(0.2, DriftService.zoom)) / win.bounds.spanX) * mapArea.width
                        readonly property real vh: ((firstViewport[1] / Math.max(0.2, DriftService.zoom)) / win.bounds.spanY) * mapArea.height
                        x: win.mapX(DriftService.camera[0] || 0, mapArea.width) - vw / 2
                        y: win.mapY(DriftService.camera[1] || 0, mapArea.height) - vh / 2
                        width: Math.max(24, vw)
                        height: Math.max(16, vh)
                        radius: 6
                        color: Theme.withAlpha(Theme.secondary, 0.06)
                        border.width: 1
                        border.color: Theme.withAlpha(Theme.secondary, 0.65)
                        Behavior on x { NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic } }
                        Behavior on y { NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic } }
                    }

                    // Real DriftWM Windows on minimap
                    Repeater {
                        model: DriftService.windows

                        delegate: Rectangle {
                            required property var modelData
                            readonly property real rawW: (modelData.size && modelData.size[0]) ? modelData.size[0] : 800
                            readonly property real rawH: (modelData.size && modelData.size[1]) ? modelData.size[1] : 500
                            readonly property real rawX: (modelData.pos && modelData.pos[0]) ? modelData.pos[0] : 0
                            readonly property real rawY: (modelData.pos && modelData.pos[1]) ? modelData.pos[1] : 0

                            width: Math.max(48, (rawW / win.bounds.spanX) * mapArea.width)
                            height: Math.max(28, (rawH / win.bounds.spanY) * mapArea.height)
                            x: win.mapX(rawX, mapArea.width) - width / 2
                            y: win.mapY(rawY, mapArea.height) - height / 2
                            radius: 7
                            opacity: modelData.suspended ? 0.65 : 1.0

                            color: modelData.focused
                                ? Theme.primarySoft
                                : (modelData.suspended ? Theme.withAlpha(Theme.warning, 0.10) : Theme.surfaceElevated)
                            border.width: modelData.focused ? 1.5 : 1
                            border.color: {
                                if (modelData.suspended) return Theme.warning;
                                if (modelData.focused) return Theme.primary;
                                return winCardMouse.containsMouse ? Theme.secondary : Theme.border;
                            }

                            Behavior on border.color { ColorAnimation { duration: Theme.animFast } }

                            Column {
                                anchors.centerIn: parent
                                width: parent.width - 8
                                spacing: 1

                                Text {
                                    width: parent.width
                                    horizontalAlignment: Text.AlignHCenter
                                    text: (modelData.suspended ? "⏸ " : (modelData.pinned ? "📌 " : "")) + (modelData.app_id || "window")
                                    color: modelData.focused ? Theme.textPrimary : (modelData.suspended ? Theme.warning : Theme.secondary)
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 9
                                    font.weight: Font.DemiBold
                                    elide: Text.ElideRight
                                }

                                Text {
                                    visible: parent.parent.height >= 36 && modelData.title.length > 0
                                    width: parent.width
                                    horizontalAlignment: Text.AlignHCenter
                                    text: modelData.title
                                    color: Theme.textSecondary
                                    font.family: Theme.fontBody
                                    font.pixelSize: 8
                                    elide: Text.ElideRight
                                }
                            }

                            MouseArea {
                                id: winCardMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                                cursorShape: Qt.PointingHandCursor
                                onClicked: event => {
                                    if (event.button === Qt.MiddleButton) {
                                        DriftService.closeWindow(modelData.id);
                                    } else if (modelData.suspended) {
                                        DriftService.relaunchWindow(modelData.id);
                                        win.closeRequested();
                                    } else {
                                        DriftService.focusWindow(modelData.id);
                                        win.closeRequested();
                                    }
                                }
                            }
                        }
                    }

                    // Bookmark Anchor Pins
                    Repeater {
                        model: DriftService.bookmarks

                        delegate: Rectangle {
                            required property var modelData
                            x: win.mapX(modelData.x, mapArea.width) - width / 2
                            y: win.mapY(modelData.y, mapArea.height) - height / 2
                            height: 20
                            width: bmLabel.implicitWidth + 16
                            radius: Theme.radiusPill
                            color: DriftService.activeBookmark === modelData.name ? Theme.primary : Theme.surfaceStrong
                            border.width: 1
                            border.color: Theme.primary

                            Text {
                                id: bmLabel
                                anchors.centerIn: parent
                                text: "◆ " + modelData.name
                                color: DriftService.activeBookmark === modelData.name ? Theme.textOnPrimary : Theme.textPrimary
                                font.family: Theme.fontBody
                                font.pixelSize: 9
                                font.weight: Font.DemiBold
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    DriftService.goToBookmark(modelData.name);
                                    win.closeRequested();
                                }
                            }
                        }
                    }

                    Text {
                        visible: !DriftService.connected
                        anchors.centerIn: parent
                        text: "DriftWM IPC not connected — start inside DriftWM to view live canvas"
                        color: Theme.textSecondary
                        font.family: Theme.fontBody
                        font.pixelSize: Theme.fontSm
                    }
                }

                // Right Rail: All Canvas Windows + Actions (Pin, Suspend/Relaunch, Opacity, Close)
                Rectangle {
                    width: 270
                    height: parent.height
                    radius: Theme.radiusMd
                    color: Theme.surfaceSoft
                    border.width: 1
                    border.color: Theme.border
                    clip: true

                    Column {
                        anchors.fill: parent
                        anchors.margins: 8
                        spacing: 6

                        Row {
                            width: parent.width
                            height: 18

                            Text {
                                text: "WINDOWS"
                                color: Theme.textSecondary
                                font.family: Theme.fontMono
                                font.pixelSize: 9
                                font.weight: Font.DemiBold
                                width: parent.width - 28
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: String(DriftService.windowCount)
                                color: Theme.secondary
                                font.family: Theme.fontMono
                                font.pixelSize: 9
                                horizontalAlignment: Text.AlignRight
                                width: 28
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        Text {
                            visible: (DriftService.windows || []).length === 0
                            width: parent.width
                            topPadding: 24
                            horizontalAlignment: Text.AlignHCenter
                            text: "No windows on canvas"
                            color: Theme.textSecondary
                            font.family: Theme.fontBody
                            font.pixelSize: Theme.fontXs
                        }

                        ListView {
                            width: parent.width
                            height: parent.height - 26
                            clip: true
                            spacing: 5
                            model: DriftService.windows

                            delegate: Rectangle {
                                required property var modelData
                                width: ListView.view.width
                                height: 60
                                radius: Theme.radiusSm
                                color: modelData.focused
                                    ? Theme.active
                                    : (rowMouse.containsMouse ? Theme.hover : Theme.withAlpha(Theme.rawSurface, Theme.isDark ? 0.42 : 0.65))
                                border.width: 1
                                border.color: modelData.focused ? Theme.borderStrong : Theme.border

                                Behavior on color { ColorAnimation { duration: Theme.animFast } }

                                Column {
                                    anchors.fill: parent
                                    anchors.margins: 7
                                    spacing: 4

                                    Row {
                                        width: parent.width
                                        spacing: 5

                                        Text {
                                            text: modelData.app_id || "window"
                                            color: modelData.suspended ? Theme.warning : Theme.textPrimary
                                            font.family: Theme.fontDisplay
                                            font.pixelSize: 10
                                            font.weight: Font.DemiBold
                                            elide: Text.ElideRight
                                            width: parent.width - (statusBadge.visible ? statusBadge.width + 6 : 0)
                                            anchors.verticalCenter: parent.verticalCenter
                                        }

                                        Text {
                                            id: statusBadge
                                            visible: modelData.suspended || modelData.pinned
                                            text: modelData.suspended ? "SUSP" : "PIN"
                                            color: modelData.suspended ? Theme.warning : Theme.secondary
                                            font.family: Theme.fontMono
                                            font.pixelSize: 8
                                            anchors.verticalCenter: parent.verticalCenter
                                        }
                                    }

                                    Row {
                                        width: parent.width
                                        spacing: 4

                                        CosmicButton {
                                            compact: true
                                            icon: "󰐃"
                                            active: Boolean(modelData.pinned)
                                            accentColor: Theme.secondary
                                            iconSize: 11
                                            implicitHeight: 20
                                            implicitWidth: 24
                                            onClicked: DriftService.togglePin(modelData.id, Boolean(modelData.pinned))
                                        }

                                        CosmicButton {
                                            compact: true
                                            icon: modelData.suspended ? "󰐊" : "󰏤"
                                            active: Boolean(modelData.suspended)
                                            accentColor: Theme.warning
                                            iconSize: 11
                                            implicitHeight: 20
                                            implicitWidth: 24
                                            onClicked: {
                                                if (modelData.suspended) DriftService.relaunchWindow(modelData.id);
                                                else DriftService.suspendWindow(modelData.id);
                                            }
                                        }

                                        CosmicButton {
                                            compact: true
                                            text: win.opacityLabel(modelData.id)
                                            fontSize: 9
                                            implicitHeight: 20
                                            onClicked: win.cycleOpacity(modelData.id)
                                        }

                                        Item { width: Math.max(2, parent.width - 142); height: 1 }

                                        CosmicButton {
                                            compact: true
                                            icon: "󰅖"
                                            danger: true
                                            iconSize: 11
                                            implicitHeight: 20
                                            implicitWidth: 24
                                            onClicked: DriftService.closeWindow(modelData.id)
                                        }
                                    }
                                }

                                MouseArea {
                                    id: rowMouse
                                    anchors.top: parent.top
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    height: 26
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (modelData.suspended) DriftService.relaunchWindow(modelData.id);
                                        else DriftService.focusWindow(modelData.id);
                                        win.closeRequested();
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Footer: Bookmarks manager (jump / delete) + add new bookmark
            Row {
                width: parent.width
                height: 28
                spacing: 8

                Row {
                    spacing: 4
                    anchors.verticalCenter: parent.verticalCenter

                    Repeater {
                        model: (DriftService.bookmarks || []).slice(0, 6)
                        delegate: Rectangle {
                            required property var modelData
                            height: 24
                            width: bmChipRow.implicitWidth + 14
                            radius: Theme.radiusPill
                            color: DriftService.activeBookmark === modelData.name ? Theme.primarySoft : Theme.surfaceSoft
                            border.width: 1
                            border.color: DriftService.activeBookmark === modelData.name ? Theme.borderStrong : Theme.border

                            Row {
                                id: bmChipRow
                                anchors.centerIn: parent
                                spacing: 5

                                Text {
                                    text: modelData.name
                                    color: Theme.textPrimary
                                    font.family: Theme.fontBody
                                    font.pixelSize: 10
                                    font.weight: Font.Medium
                                    anchors.verticalCenter: parent.verticalCenter
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            DriftService.goToBookmark(modelData.name);
                                            win.closeRequested();
                                        }
                                    }
                                }

                                Text {
                                    text: "×"
                                    color: delBmMouse.containsMouse ? Theme.error : Theme.textSecondary
                                    font.family: Theme.fontMono
                                    font.pixelSize: 11
                                    anchors.verticalCenter: parent.verticalCenter
                                    MouseArea {
                                        id: delBmMouse
                                        anchors.fill: parent
                                        anchors.margins: -3
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: DriftService.deleteBookmark(modelData.name)
                                    }
                                }
                            }
                        }
                    }
                }

                Item { width: Math.max(4, parent.width - 650); height: 1 }

                Rectangle {
                    width: 150
                    height: 26
                    radius: Theme.radiusSm
                    color: Theme.surfaceSoft
                    border.width: 1
                    border.color: bmInput.activeFocus ? Theme.borderStrong : Theme.border
                    anchors.verticalCenter: parent.verticalCenter

                    TextInput {
                        id: bmInput
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        verticalAlignment: TextInput.AlignVCenter
                        color: Theme.textPrimary
                        font.family: Theme.fontBody
                        font.pixelSize: Theme.fontXs
                        clip: true
                        onAccepted: {
                            DriftService.addBookmarkAtCamera(text);
                            text = "";
                        }

                        Text {
                            visible: bmInput.text.length === 0
                            text: "New bookmark…"
                            color: Theme.textSecondary
                            font.family: Theme.fontBody
                            font.pixelSize: Theme.fontXs
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                }

                CosmicButton {
                    compact: true
                    icon: "󰐕"
                    text: "Save"
                    active: true
                    anchors.verticalCenter: parent.verticalCenter
                    onClicked: {
                        DriftService.addBookmarkAtCamera(bmInput.text);
                        bmInput.text = "";
                    }
                }
            }
        }
    }
}
