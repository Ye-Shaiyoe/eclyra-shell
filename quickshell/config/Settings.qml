pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/eclyra"
    readonly property string settingsPath: stateDir + "/settings.json"
    readonly property string defaultWallpaperDir: Quickshell.env("ECLYRA_WALLPAPER_DIR") || (Quickshell.env("HOME") + "/Pictures/Wallpapers")
    readonly property string rootDir: Quickshell.env("ECLYRA_ROOT") || ".."

    // Reactive properties persisted to settings.json
    property bool reduceMotion: false
    property bool showSeconds: false
    property bool showActiveWindowTitle: true
    property bool showMediaInBar: true
    property string wallpaperDir: defaultWallpaperDir
    property int panelHeight: 34
    property int panelMarginH: 8
    property int panelMarginTop: 6
    property real panelOpacity: 0.54
    property string glassMode: "clear" // clear | frosted
    property int cornerRadius: 13
    property string nightLightTemp: "4000"
    property bool autoWallpaperSchedule: false
    property string wallpaperTransition: "grow" // grow | fade | wipe | wave | random | none
    property real wallpaperDuration: 0.9
    property bool dndEnabled: false
    property bool enableOsd: true
    property var recentApps: []

    property bool _loaded: false

    function save(): void {
        if (!_loaded) return;
        const payload = {
            reduceMotion: root.reduceMotion,
            showSeconds: root.showSeconds,
            showActiveWindowTitle: root.showActiveWindowTitle,
            showMediaInBar: root.showMediaInBar,
            wallpaperDir: root.wallpaperDir,
            panelHeight: root.panelHeight,
            panelMarginH: root.panelMarginH,
            panelMarginTop: root.panelMarginTop,
            panelOpacity: root.panelOpacity,
            glassMode: root.glassMode,
            cornerRadius: root.cornerRadius,
            nightLightTemp: root.nightLightTemp,
            autoWallpaperSchedule: root.autoWallpaperSchedule,
            wallpaperTransition: root.wallpaperTransition,
            wallpaperDuration: root.wallpaperDuration,
            dndEnabled: root.dndEnabled,
            enableOsd: root.enableOsd,
            recentApps: root.recentApps
        };
        settingsWriter.command = [
            "sh", "-c",
            "mkdir -p \"$1\" && printf '%s\\n' \"$2\" > \"$1/.settings.tmp\" && mv \"$1/.settings.tmp\" \"$1/settings.json\"",
            "sh", root.stateDir, JSON.stringify(payload, null, 2)
        ];
        settingsWriter.running = false;
        settingsWriter.running = true;
    }

    function recordRecentApp(appId: string): void {
        if (!appId) return;
        const filtered = (root.recentApps || []).filter(id => id !== appId);
        filtered.unshift(appId);
        root.recentApps = filtered.slice(0, 8);
        root.save();
    }

    function applyJson(raw: string): void {
        if (!raw || raw.trim().length === 0) {
            root._loaded = true;
            return;
        }
        try {
            const data = JSON.parse(raw);
            if (typeof data.reduceMotion === "boolean") root.reduceMotion = data.reduceMotion;
            if (typeof data.showSeconds === "boolean") root.showSeconds = data.showSeconds;
            if (typeof data.showActiveWindowTitle === "boolean") root.showActiveWindowTitle = data.showActiveWindowTitle;
            if (typeof data.showMediaInBar === "boolean") root.showMediaInBar = data.showMediaInBar;
            if (typeof data.wallpaperDir === "string" && data.wallpaperDir.length > 0) root.wallpaperDir = data.wallpaperDir;
            if (typeof data.panelHeight === "number") root.panelHeight = Math.max(28, Math.min(44, Math.round(data.panelHeight)));
            if (typeof data.panelMarginH === "number") root.panelMarginH = Math.max(0, Math.min(24, Math.round(data.panelMarginH)));
            if (typeof data.panelMarginTop === "number") root.panelMarginTop = Math.max(0, Math.min(16, Math.round(data.panelMarginTop)));
            if (typeof data.panelOpacity === "number") root.panelOpacity = Math.max(0.28, Math.min(0.92, data.panelOpacity));
            if (data.glassMode === "clear" || data.glassMode === "frosted") root.glassMode = data.glassMode;
            if (typeof data.cornerRadius === "number") root.cornerRadius = Math.max(6, Math.min(20, Math.round(data.cornerRadius)));
            if (typeof data.nightLightTemp === "string") root.nightLightTemp = data.nightLightTemp;
            if (typeof data.autoWallpaperSchedule === "boolean") root.autoWallpaperSchedule = data.autoWallpaperSchedule;
            if (typeof data.wallpaperTransition === "string") root.wallpaperTransition = data.wallpaperTransition;
            if (typeof data.wallpaperDuration === "number") root.wallpaperDuration = Math.max(0.2, Math.min(2.5, data.wallpaperDuration));
            if (typeof data.dndEnabled === "boolean") root.dndEnabled = data.dndEnabled;
            if (typeof data.enableOsd === "boolean") root.enableOsd = data.enableOsd;
            if (Array.isArray(data.recentApps)) root.recentApps = data.recentApps;
        } catch (e) {
            console.warn("ECLYRA Settings: failed to parse settings.json:", e);
        }
        root._loaded = true;
    }

    FileView {
        id: settingsFile
        path: root.settingsPath
        watchChanges: false
        blockLoading: false
        onLoaded: root.applyJson(text())
        onLoadFailed: root._loaded = true
    }

    Process {
        id: settingsWriter
    }
}
