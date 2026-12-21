import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../config"
import "../Common"

// Fast, keyboard-first Application Launcher backed by real XDG DesktopEntries.
PanelWindow {
    id: win

    signal closeRequested()

    property string query: ""
    property string category: "All"
    property int selectedIndex: 0

    readonly property var categories: ["All", "Dev", "Web", "Media", "System"]

    function matchesCategory(entry: var, cat: string): bool {
        if (cat === "All") return true;
        const cats = (entry.categories || []).join(" ").toLowerCase();
        if (cat === "Dev") return cats.includes("development") || cats.includes("ide") || cats.includes("terminal") || cats.includes("programming");
        if (cat === "Web") return cats.includes("network") || cats.includes("web") || cats.includes("browser") || cats.includes("email");
        if (cat === "Media") return cats.includes("audio") || cats.includes("video") || cats.includes("music") || cats.includes("graphics");
        if (cat === "System") return cats.includes("system") || cats.includes("settings") || cats.includes("utility");
        return true;
    }

    readonly property var filteredApps: {
        const all = DesktopEntries.applications.values || [];
        const q = query.trim().toLowerCase();
        const recents = Settings.recentApps || [];
        const results = [];

        for (let i = 0; i < all.length; i++) {
            const entry = all[i];
            if (!entry || entry.noDisplay) continue;
            if (!matchesCategory(entry, category)) continue;

            const name = (entry.name || "").toLowerCase();
            const generic = (entry.genericName || "").toLowerCase();
            const comment = (entry.comment || "").toLowerCase();
            const id = (entry.id || "").toLowerCase();

            let score = 0;
            if (q.length === 0) {
                const ri = recents.indexOf(entry.id);
                score = ri >= 0 ? (1000 - ri * 20) : 1;
            } else {
                if (name === q) score = 500;
                else if (name.startsWith(q)) score = 300;
                else if (name.includes(q)) score = 200;
                else if (id.includes(q)) score = 140;
                else if (generic.includes(q) || comment.includes(q)) score = 80;
                else continue;
            }

            results.push({ entry: entry, score: score, sortName: name });
        }

        results.sort((a, b) => {
            if (b.score !== a.score) return b.score - a.score;
            return a.sortName < b.sortName ? -1 : (a.sortName > b.sortName ? 1 : 0);
        });

        return results.slice(0, 48).map(r => r.entry);
    }

    onFilteredAppsChanged: {
        selectedIndex = 0;
    }

    function launchEntry(entry: var): void {
        if (!entry) return;
        Settings.recordRecentApp(entry.id || "");
        entry.execute();
        win.closeRequested();
    }

    anchors {
        top: true
        left: true
        right: true
        bottom: true
    }
    color: Theme.withAlpha(Theme.background, Theme.isDark ? 0.42 : 0.28)
    exclusionMode: ExclusionMode.Ignore

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "eclyra:launcher"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    // Click outside card to close
    MouseArea {
        anchors.fill: parent
        onClicked: win.closeRequested()
    }

    Surface {
        id: card
        width: Math.min(540, parent.width - 32)
        height: Math.min(430, parent.height - 80)
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: Math.max(70, Math.round((parent.height - height) * 0.28))
        elevated: true
        activeOutline: true

        // Prevent clicks inside card from dismissing
        MouseArea { anchors.fill: parent }

        Column {
            anchors.fill: parent
            anchors.margins: 14
            spacing: 10

            // Search input row
            Rectangle {
                width: parent.width
                height: 40
                radius: Theme.radiusMd
                color: Theme.surfaceSoft
                border.width: 1
                border.color: searchInput.activeFocus ? Theme.borderStrong : Theme.border

                Row {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 10
                    spacing: 8

                    Icon {
                        glyph: "󰍉"
                        size: 16
                        iconColor: Theme.primary
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    TextInput {
                        id: searchInput
                        width: parent.width - 54
                        anchors.verticalCenter: parent.verticalCenter
                        focus: true
                        color: Theme.textPrimary
                        selectionColor: Theme.primarySoft
                        selectedTextColor: Theme.textPrimary
                        font.family: Theme.fontBody
                        font.pixelSize: Theme.fontLg
                        clip: true

                        onTextChanged: win.query = text
                        Keys.onEscapePressed: win.closeRequested()
                        Keys.onUpPressed: {
                            if (win.filteredApps.length > 0) {
                                win.selectedIndex = (win.selectedIndex - 1 + win.filteredApps.length) % win.filteredApps.length;
                                appList.positionViewAtIndex(win.selectedIndex, ListView.Contain);
                            }
                        }
                        Keys.onDownPressed: {
                            if (win.filteredApps.length > 0) {
                                win.selectedIndex = (win.selectedIndex + 1) % win.filteredApps.length;
                                appList.positionViewAtIndex(win.selectedIndex, ListView.Contain);
                            }
                        }
                        Keys.onTabPressed: {
                            const idx = win.categories.indexOf(win.category);
                            win.category = win.categories[(idx + 1) % win.categories.length];
                        }
                        Keys.onReturnPressed: {
                            if (win.filteredApps[win.selectedIndex]) {
                                win.launchEntry(win.filteredApps[win.selectedIndex]);
                            }
                        }
                        Keys.onEnterPressed: {
                            if (win.filteredApps[win.selectedIndex]) {
                                win.launchEntry(win.filteredApps[win.selectedIndex]);
                            }
                        }

                        Text {
                            visible: searchInput.text.length === 0
                            text: "Search applications…"
                            color: Theme.textSecondary
                            font.family: Theme.fontBody
                            font.pixelSize: Theme.fontLg
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    Text {
                        text: "ESC"
                        color: Theme.textSecondary
                        font.family: Theme.fontMono
                        font.pixelSize: 9
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
            }

            // Category pills
            Row {
                spacing: 6
                Repeater {
                    model: win.categories
                    delegate: CosmicButton {
                        required property string modelData
                        compact: true
                        text: modelData
                        active: win.category === modelData
                        onClicked: win.category = modelData
                    }
                }
            }

            // App list
            ListView {
                id: appList
                width: parent.width
                height: parent.height - 96
                clip: true
                spacing: 4
                model: win.filteredApps

                delegate: Rectangle {
                    required property var modelData
                    required property int index

                    readonly property bool selected: index === win.selectedIndex
                    width: ListView.view.width
                    height: 46
                    radius: Theme.radiusMd
                    color: selected ? Theme.active : (itemMouse.containsMouse ? Theme.hover : "transparent")
                    border.width: selected ? 1 : 0
                    border.color: Theme.borderStrong

                    Row {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 12
                        spacing: 11

                        Item {
                            width: 28
                            height: 28
                            anchors.verticalCenter: parent.verticalCenter

                            Image {
                                id: appIconImg
                                anchors.fill: parent
                                source: modelData.icon ? Quickshell.iconPath(modelData.icon, true) : ""
                                sourceSize.width: 56
                                sourceSize.height: 56
                                asynchronous: true
                                smooth: true
                                visible: status === Image.Ready
                            }

                            Icon {
                                anchors.centerIn: parent
                                visible: !appIconImg.visible
                                glyph: "󰣆"
                                size: 18
                                iconColor: Theme.primary
                            }
                        }

                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 70
                            spacing: 1

                            Text {
                                width: parent.width
                                text: modelData.name || modelData.id
                                color: Theme.textPrimary
                                font.family: Theme.fontBody
                                font.pixelSize: Theme.fontMd
                                font.weight: selected ? Font.DemiBold : Font.Medium
                                elide: Text.ElideRight
                            }

                            Text {
                                width: parent.width
                                visible: text.length > 0
                                text: modelData.genericName || modelData.comment || ""
                                color: Theme.textSecondary
                                font.family: Theme.fontBody
                                font.pixelSize: Theme.fontXs
                                elide: Text.ElideRight
                            }
                        }

                        Icon {
                            visible: selected
                            glyph: "󰌑"
                            size: 13
                            iconColor: Theme.primary
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    MouseArea {
                        id: itemMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: win.selectedIndex = index
                        onClicked: win.launchEntry(modelData)
                    }
                }
            }

            // Empty result state
            Text {
                visible: win.filteredApps.length === 0
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: "No matching applications"
                color: Theme.textSecondary
                font.family: Theme.fontBody
                font.pixelSize: Theme.fontSm
            }
        }
    }

    Component.onCompleted: searchInput.forceActiveFocus()
}
