import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../config"
import "../../services"
import "../Common"

// Fast, keyboard-first Application Launcher + Command Palette + Clipboard + Window Jump.
// Prefixes:
//   (none)  -> XDG Applications (DesktopEntries + recent apps)
//   =       -> Safe inline calculator (Enter copies result)
//   :clip   -> cliphist clipboard history (Enter copies, Delete removes)
//   :win    -> DriftWM window jump across the infinite canvas
//   >       -> Quick system actions & theme toggles
PanelWindow {
    id: win

    property bool open: true
    property bool _entered: false
    readonly property bool _shown: open && _entered
    property string initialQuery: ""
    signal closeRequested()
    signal openOverlayRequested(string name, string tab)

    property string query: ""
    property string category: "All"
    property int selectedIndex: 0
    property var clipItems: []
    property bool clipLoading: false
    property bool clipAvailable: true

    readonly property var categories: ["All", "Dev", "Web", "Media", "System"]

    readonly property string mode: {
        const trimmed = (query || "").replace(/^\s+/, "");
        if (trimmed.startsWith("=")) return "calc";
        if (trimmed.startsWith(":clip")) return "clip";
        if (trimmed.startsWith(":win")) return "win";
        if (trimmed.startsWith(">")) return "cmd";
        return "apps";
    }

    readonly property string subQuery: {
        const t = (query || "").replace(/^\s+/, "");
        if (mode === "calc") return t.slice(1).trim();
        if (mode === "clip") return t.slice(5).trim().toLowerCase();
        if (mode === "win") return t.slice(4).trim().toLowerCase();
        if (mode === "cmd") return t.slice(1).trim().toLowerCase();
        return t.toLowerCase();
    }

    // Safe recursive-descent arithmetic evaluator (never uses eval / Function on untrusted input)
    function evaluateCalc(raw: string): var {
        let expr = (raw || "").trim();
        if (expr.length === 0) return null;
        expr = expr.replace(/\^/g, "**").replace(/\bpi\b/gi, String(Math.PI)).replace(/\be\b/gi, String(Math.E));
        expr = expr.replace(/\s+/g, "");
        if (!/^[0-9+\-*/().%]+$/.test(expr)) return null;

        let pos = 0;
        function parseExpr(): real {
            let v = parseTerm();
            while (pos < expr.length && (expr[pos] === "+" || expr[pos] === "-")) {
                const op = expr[pos++];
                const rhs = parseTerm();
                v = op === "+" ? v + rhs : v - rhs;
            }
            return v;
        }
        function parseTerm(): real {
            let v = parsePow();
            while (pos < expr.length && (expr[pos] === "*" || expr[pos] === "/" || expr[pos] === "%")) {
                if (expr.slice(pos, pos + 2) === "**") break;
                const op = expr[pos++];
                const rhs = parsePow();
                if (op === "*") v *= rhs;
                else if (op === "/") v = rhs === 0 ? NaN : v / rhs;
                else v = rhs === 0 ? NaN : v % rhs;
            }
            return v;
        }
        function parsePow(): real {
            let base = parseUnary();
            if (expr.slice(pos, pos + 2) === "**") {
                pos += 2;
                const exp = parsePow();
                return Math.pow(base, exp);
            }
            return base;
        }
        function parseUnary(): real {
            if (expr[pos] === "+") { pos++; return parseUnary(); }
            if (expr[pos] === "-") { pos++; return -parseUnary(); }
            if (expr[pos] === "(") {
                pos++;
                const inner = parseExpr();
                if (expr[pos] !== ")") return NaN;
                pos++;
                return inner;
            }
            const start = pos;
            while (pos < expr.length && /[0-9.]/.test(expr[pos])) pos++;
            if (pos === start) return NaN;
            const num = parseFloat(expr.slice(start, pos));
            return isFinite(num) ? num : NaN;
        }

        const result = parseExpr();
        if (pos !== expr.length || isNaN(result) || !isFinite(result)) return null;
        return Number.isInteger(result) ? String(result) : String(Math.round(result * 1e8) / 1e8);
    }

    function matchesCategory(entry: var, cat: string): bool {
        if (cat === "All") return true;
        const cats = (entry.categories || []).join(" ").toLowerCase();
        if (cat === "Dev") return cats.includes("development") || cats.includes("ide") || cats.includes("terminal") || cats.includes("programming");
        if (cat === "Web") return cats.includes("network") || cats.includes("web") || cats.includes("browser") || cats.includes("email");
        if (cat === "Media") return cats.includes("audio") || cats.includes("video") || cats.includes("music") || cats.includes("graphics");
        if (cat === "System") return cats.includes("system") || cats.includes("settings") || cats.includes("utility");
        return true;
    }

    readonly property var quickCommands: [
        { id: "lock", name: "Lock Screen", desc: "Lock session securely (PAM / swaylock)", icon: "󰌾" },
        { id: "theme-mode", name: "Toggle Dark / Light Mode", desc: "Switch palette brightness live", icon: Theme.isDark ? "󰖨" : "󰖔" },
        { id: "glass-mode", name: "Toggle Glass: " + (Settings.glassMode === "clear" ? "Frosted" : "Clear"), desc: "Switch between clear liquid glass and frosted glass", icon: "󰂵" },
        { id: "caffeine", name: (PowerService.caffeineOn ? "Disable" : "Enable") + " Caffeine (Keep Awake)", desc: "Prevent idle lock & screen sleep", icon: "󰅶" },
        { id: "night-light", name: (PowerService.nightLightOn ? "Disable" : "Enable") + " Night Light", desc: "Adjust warm display color temperature (" + Settings.nightLightTemp + "K)", icon: "󰃜" },
        { id: "dnd", name: (NotificationService.dnd ? "Disable" : "Enable") + " Do Not Disturb", desc: "Silence incoming toast notifications", icon: NotificationService.dnd ? "󰂚" : "󰂛" },
        { id: "preset-nebula", name: "Preset: Nebula Void", desc: "Deep cosmic violet & ice-blue", icon: "󰏘" },
        { id: "preset-eclipse", name: "Preset: Eclipse Silver", desc: "Minimal silver & muted cyan", icon: "󰏘" },
        { id: "preset-aurora", name: "Preset: Aurora Dusk", desc: "Atmospheric teal & twilight violet", icon: "󰏘" },
        { id: "preset-paper", name: "Preset: Starlight Paper", desc: "Airy daylight glass theme", icon: "󰏘" },
        { id: "open-control", name: "Open Control Center", desc: "Quick toggles, audio, brightness, network", icon: "󰒓" },
        { id: "open-overview", name: "Open Celestial Canvas", desc: "DriftWM spatial minimap & bookmarks", icon: "󰩭" },
        { id: "open-wallpaper", name: "Open Wallpaper Picker", desc: "Browse wallpapers & adaptive colors", icon: "󰸉" },
        { id: "open-capture", name: "Capture Screenshot Bar", desc: "Region, full screen, or DriftWM canvas capture", icon: "󰆞" },
        { id: "open-calendar", name: "Open Calendar & Battery Info", desc: "Month grid, uptime & dual-battery Wh health", icon: "󰃭" },
        { id: "open-music", name: "Open Music Player", desc: "MPRIS controls & artwork", icon: "󰎆" },
        { id: "zoom-fit", name: "DriftWM: Zoom to Fit", desc: "Frame all windows on the canvas", icon: "󰊓" },
        { id: "reload-drift", name: "DriftWM: Reload Config", desc: "Apply config.toml changes immediately", icon: "󰑐" }
    ]

    readonly property var items: {
        if (mode === "calc") {
            const val = evaluateCalc(subQuery);
            if (val === null) {
                return [{ kind: "hint", title: subQuery.length === 0 ? "Type a math expression (e.g. 16*24+8)" : "Incomplete expression…", subtitle: "Supports + - * / % ^ ( ) pi e", icon: "󰃬" }];
            }
            return [{ kind: "calc", value: val, title: val, subtitle: "= " + subQuery + "   ·   Enter to copy", icon: "󰃬" }];
        }

        if (mode === "clip") {
            const list = clipItems || [];
            const f = subQuery;
            const filtered = f.length === 0
                ? list
                : list.filter(it => (it.preview || "").toLowerCase().includes(f));
            return filtered.slice(0, 48).map(it => ({
                kind: "clip",
                clipId: it.id,
                rawLine: it.raw,
                title: it.preview,
                subtitle: it.isImage ? "Image · Enter to copy · Del to remove" : ("#" + it.id + " · Enter to copy · Del to remove"),
                icon: it.isImage ? "󰋩" : "󰅌"
            }));
        }

        if (mode === "win") {
            const wins = DriftService.windows || [];
            const f = subQuery;
            return wins.filter(w => {
                if (f.length === 0) return true;
                return (w.app_id || "").toLowerCase().includes(f) || (w.title || "").toLowerCase().includes(f);
            }).slice(0, 48).map(w => ({
                kind: "win",
                winId: w.id,
                title: (w.title && w.title.length > 0) ? w.title : (w.app_id || "Window"),
                subtitle: (w.app_id || "window") + (w.pinned ? " · Pinned" : "") + (w.suspended ? " · Suspended" : ""),
                focused: Boolean(w.focused),
                icon: w.pinned ? "󰐃" : (w.suspended ? "󰏤" : "󰖯")
            }));
        }

        if (mode === "cmd") {
            const f = subQuery;
            return quickCommands.filter(c => {
                if (f.length === 0) return true;
                return c.name.toLowerCase().includes(f) || c.desc.toLowerCase().includes(f) || c.id.includes(f);
            }).map(c => ({
                kind: "cmd",
                cmdId: c.id,
                title: c.name,
                subtitle: c.desc,
                icon: c.icon
            }));
        }

        // Default: real XDG DesktopEntries
        const all = DesktopEntries.applications.values || [];
        const q = subQuery;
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

        return results.slice(0, 48).map(r => ({
            kind: "app",
            entry: r.entry,
            title: r.entry.name || r.entry.id,
            subtitle: r.entry.genericName || r.entry.comment || "",
            appIcon: r.entry.icon || "",
            icon: "󰣆"
        }));
    }

    onModeChanged: {
        selectedIndex = 0;
        if (mode === "clip") {
            loadClipboard();
        }
    }

    onItemsChanged: {
        if (selectedIndex >= items.length) {
            selectedIndex = 0;
        }
    }

    function loadClipboard(): void {
        win.clipLoading = true;
        clipListProc.running = false;
        clipListProc.running = true;
    }

    function deleteClipItem(rawLine: string): void {
        if (!rawLine) return;
        clipDelProc.command = ["sh", "-c", "printf '%s\\n' \"$1\" | cliphist delete", "sh", rawLine];
        clipDelProc.running = false;
        clipDelProc.running = true;
    }

    function wipeClipboard(): void {
        clipDelProc.command = ["cliphist", "wipe"];
        clipDelProc.running = false;
        clipDelProc.running = true;
    }

    function runCommand(cmdId: string): void {
        if (cmdId === "lock") { win.closeRequested(); PowerService.lockScreen(); return; }
        if (cmdId === "theme-mode") { Theme.toggleMode(); win.closeRequested(); return; }
        if (cmdId === "glass-mode") { Theme.toggleGlassMode(); win.closeRequested(); return; }
        if (cmdId === "caffeine") { PowerService.toggleCaffeine(); win.closeRequested(); return; }
        if (cmdId === "night-light") { PowerService.toggleNightLight(); win.closeRequested(); return; }
        if (cmdId === "dnd") { NotificationService.toggleDnd(); win.closeRequested(); return; }
        if (cmdId === "preset-nebula") { Theme.setPreset("nebula-void"); win.closeRequested(); return; }
        if (cmdId === "preset-eclipse") { Theme.setPreset("eclipse-silver"); win.closeRequested(); return; }
        if (cmdId === "preset-aurora") { Theme.setPreset("aurora-dusk"); win.closeRequested(); return; }
        if (cmdId === "preset-paper") { Theme.setPreset("starlight-paper"); win.closeRequested(); return; }
        if (cmdId === "open-control") { win.openOverlayRequested("control", "main"); return; }
        if (cmdId === "open-overview") { win.openOverlayRequested("overview", ""); return; }
        if (cmdId === "open-wallpaper") { win.openOverlayRequested("wallpaper", ""); return; }
        if (cmdId === "open-capture") { win.openOverlayRequested("capture", ""); return; }
        if (cmdId === "open-calendar") { win.openOverlayRequested("calendar", ""); return; }
        if (cmdId === "open-music") { win.openOverlayRequested("music", ""); return; }
        if (cmdId === "zoom-fit") { DriftService.zoomFit(); win.closeRequested(); return; }
        if (cmdId === "reload-drift") { DriftService.runMsg(["action", "reload-config"]); win.closeRequested(); return; }
    }

    function activateItem(item: var): void {
        if (!item) return;
        if (item.kind === "app") {
            Settings.recordRecentApp(item.entry.id || "");
            item.entry.execute();
            win.closeRequested();
            return;
        }
        if (item.kind === "calc") {
            copyProc.command = ["wl-copy", "--", item.value];
            copyProc.running = false;
            copyProc.running = true;
            win.closeRequested();
            return;
        }
        if (item.kind === "clip") {
            copyProc.command = ["sh", "-c", "printf '%s\\n' \"$1\" | cliphist decode | wl-copy", "sh", item.rawLine];
            copyProc.running = false;
            copyProc.running = true;
            win.closeRequested();
            return;
        }
        if (item.kind === "win") {
            DriftService.focusWindow(item.winId);
            win.closeRequested();
            return;
        }
        if (item.kind === "cmd") {
            runCommand(item.cmdId);
            return;
        }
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
    WlrLayershell.namespace: "eclyra:launcher"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    BackgroundEffect.blurRegion: Region { item: card }

    // Click outside card to close
    MouseArea {
        anchors.fill: parent
        onClicked: win.closeRequested()
    }

    Surface {
        id: card
        width: Math.min(560, parent.width - 32)
        height: Math.min(454, parent.height - 80)
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: Math.max(66, Math.round((parent.height - height) * 0.26))
        elevated: true
        activeOutline: true
        opacity: win._shown ? 1.0 : 0.0
        scale: win._shown ? 1.0 : 0.94
        transform: Translate {
            y: win._shown ? 0 : 12
            Behavior on y { NumberAnimation { duration: win._shown ? Theme.animPopup : Theme.animClose; easing.type: win._shown ? Easing.OutCubic : Easing.InCubic } }
        }
        Behavior on opacity { NumberAnimation { duration: win._shown ? Theme.animNormal : Theme.animClose; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: win._shown ? Theme.animPopup : Theme.animClose; easing.type: win._shown ? Easing.OutCubic : Easing.InCubic } }

        // Prevent clicks inside card from dismissing
        MouseArea { anchors.fill: parent }

        Column {
            anchors.fill: parent
            anchors.margins: 14
            spacing: 10

            // Search / Command input row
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
                        glyph: {
                            if (win.mode === "calc") return "󰃬";
                            if (win.mode === "clip") return "󰅌";
                            if (win.mode === "win") return "󰖯";
                            if (win.mode === "cmd") return "󰘳";
                            return "󰍉";
                        }
                        size: 16
                        iconColor: win.mode === "apps" ? Theme.primary : Theme.secondary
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

                        onTextChanged: {
                            win.query = text;
                            win.selectedIndex = 0;
                        }
                        Keys.onEscapePressed: win.closeRequested()
                        Keys.onUpPressed: {
                            if (win.items.length > 0) {
                                win.selectedIndex = (win.selectedIndex - 1 + win.items.length) % win.items.length;
                                appList.positionViewAtIndex(win.selectedIndex, ListView.Contain);
                            }
                        }
                        Keys.onDownPressed: {
                            if (win.items.length > 0) {
                                win.selectedIndex = (win.selectedIndex + 1) % win.items.length;
                                appList.positionViewAtIndex(win.selectedIndex, ListView.Contain);
                            }
                        }
                        Keys.onDeletePressed: {
                            if (win.mode === "clip" && win.items[win.selectedIndex]?.kind === "clip") {
                                win.deleteClipItem(win.items[win.selectedIndex].rawLine);
                            }
                        }
                        Keys.onTabPressed: {
                            if (win.mode === "apps") {
                                const idx = win.categories.indexOf(win.category);
                                win.category = win.categories[(idx + 1) % win.categories.length];
                            }
                        }
                        Keys.onReturnPressed: win.activateItem(win.items[win.selectedIndex])
                        Keys.onEnterPressed: win.activateItem(win.items[win.selectedIndex])

                        Text {
                            visible: searchInput.text.length === 0
                            text: "Search apps, or try =  :clip  :win  >"
                            color: Theme.textSecondary
                            font.family: Theme.fontBody
                            font.pixelSize: Theme.fontMd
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

            // Context bar: categories in apps mode, mode badge & clip wipe in other modes
            Row {
                width: parent.width
                height: 24
                spacing: 6

                Repeater {
                    model: win.mode === "apps" ? win.categories : []
                    delegate: CosmicButton {
                        required property string modelData
                        compact: true
                        text: modelData
                        active: win.category === modelData
                        onClicked: win.category = modelData
                    }
                }

                PillBadge {
                    visible: win.mode !== "apps"
                    text: win.mode === "calc" ? "Calculator"
                        : (win.mode === "clip" ? "Clipboard"
                        : (win.mode === "win" ? "Windows" : "Commands"))
                    accent: Theme.secondary
                    anchors.verticalCenter: parent.verticalCenter
                }

                Item {
                    visible: win.mode === "clip" && win.clipItems.length > 0
                    width: Math.max(4, parent.width - 170)
                    height: 1
                }

                CosmicButton {
                    visible: win.mode === "clip" && win.clipItems.length > 0
                    compact: true
                    icon: "󰃢"
                    text: "Wipe"
                    danger: true
                    onClicked: win.wipeClipboard()
                }
            }

            // Results list
            ListView {
                id: appList
                width: parent.width
                height: parent.height - 122
                clip: true
                spacing: 4
                model: win.items

                delegate: Rectangle {
                    required property var modelData
                    required property int index

                    readonly property bool selected: index === win.selectedIndex
                    width: ListView.view.width
                    height: win.mode === "calc" ? 56 : 46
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
                                source: (modelData.kind === "app" && modelData.appIcon) ? Quickshell.iconPath(modelData.appIcon, true) : ""
                                sourceSize.width: 56
                                sourceSize.height: 56
                                asynchronous: true
                                smooth: true
                                visible: modelData.kind === "app" && status === Image.Ready
                            }

                            Icon {
                                anchors.centerIn: parent
                                visible: !appIconImg.visible
                                glyph: modelData.icon || "󰣆"
                                size: modelData.kind === "calc" ? 20 : 16
                                iconColor: selected ? Theme.primary : Theme.secondary
                            }
                        }

                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 70
                            spacing: 1

                            Text {
                                width: parent.width
                                text: modelData.title || ""
                                color: Theme.textPrimary
                                font.family: modelData.kind === "calc" ? Theme.fontDisplay : Theme.fontBody
                                font.pixelSize: modelData.kind === "calc" ? Theme.fontXl : Theme.fontMd
                                font.weight: (selected || modelData.kind === "calc") ? Font.DemiBold : Font.Medium
                                elide: Text.ElideRight
                            }

                            Text {
                                width: parent.width
                                visible: text.length > 0
                                text: modelData.subtitle || ""
                                color: Theme.textSecondary
                                font.family: Theme.fontBody
                                font.pixelSize: Theme.fontXs
                                elide: Text.ElideRight
                            }
                        }

                        Icon {
                            visible: selected && modelData.kind !== "hint"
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
                        onClicked: win.activateItem(modelData)
                    }
                }
            }

            // Empty / loading states
            Text {
                visible: win.items.length === 0
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: {
                    if (win.mode === "clip") {
                        if (win.clipLoading) return "Loading clipboard history…";
                        if (!win.clipAvailable) return "cliphist not available";
                        return "Clipboard history is empty";
                    }
                    if (win.mode === "win") return "No open windows found";
                    if (win.mode === "cmd") return "No matching commands";
                    return "No matching applications";
                }
                color: Theme.textSecondary
                font.family: Theme.fontBody
                font.pixelSize: Theme.fontSm
            }

            // Compact clickable prefix hint strip
            Row {
                width: parent.width
                spacing: 12

                Repeater {
                    model: [
                        { prefix: "", label: "Apps" },
                        { prefix: "=", label: "= Calc" },
                        { prefix: ":clip ", label: ":clip" },
                        { prefix: ":win ", label: ":win" },
                        { prefix: "> ", label: "> Actions" }
                    ]
                    delegate: Text {
                        required property var modelData
                        text: modelData.label
                        color: {
                            const active = (modelData.prefix === "" && win.mode === "apps")
                                || (modelData.prefix === "=" && win.mode === "calc")
                                || (modelData.prefix === ":clip " && win.mode === "clip")
                                || (modelData.prefix === ":win " && win.mode === "win")
                                || (modelData.prefix === "> " && win.mode === "cmd");
                            return active ? Theme.primary : Theme.textSecondary;
                        }
                        font.family: Theme.fontMono
                        font.pixelSize: 10
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                searchInput.text = modelData.prefix;
                                searchInput.cursorPosition = searchInput.text.length;
                                searchInput.forceActiveFocus();
                            }
                        }
                    }
                }
            }
        }
    }

    Process {
        id: clipListProc
        command: [
            "python3", "-c",
            "import json, shutil, subprocess\n" +
            "if not shutil.which('cliphist'):\n" +
            "  print(json.dumps({'ok': False, 'items': []})); raise SystemExit(0)\n" +
            "r = subprocess.run(['cliphist', 'list'], capture_output=True, text=True, timeout=3)\n" +
            "out = []\n" +
            "for line in (r.stdout or '').splitlines()[:64]:\n" +
            "  parts = line.split('\\t', 1)\n" +
            "  if len(parts) < 2: continue\n" +
            "  cid, prev = parts[0].strip(), parts[1].strip()\n" +
            "  is_img = prev.startswith('[[ binary data')\n" +
            "  if is_img:\n" +
            "    prev = prev.replace('[[ ', '').replace(' ]]', '')\n" +
            "  out.append({'id': cid, 'preview': prev[:110], 'isImage': is_img, 'raw': line})\n" +
            "print(json.dumps({'ok': True, 'items': out}))\n"
        ]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                win.clipLoading = false;
                try {
                    const parsed = JSON.parse(this.text || "{}");
                    win.clipAvailable = Boolean(parsed.ok);
                    win.clipItems = Array.isArray(parsed.items) ? parsed.items : [];
                } catch (e) {
                    win.clipAvailable = false;
                    win.clipItems = [];
                }
            }
        }
        onExited: win.clipLoading = false
    }

    Process {
        id: clipDelProc
        onExited: win.loadClipboard()
    }

    Process {
        id: copyProc
    }

    Component.onCompleted: {
        if (win.initialQuery && win.initialQuery.length > 0) {
            searchInput.text = win.initialQuery;
            searchInput.cursorPosition = searchInput.text.length;
        }
        searchInput.forceActiveFocus();
        Qt.callLater(() => { win._entered = true; });
    }
}
