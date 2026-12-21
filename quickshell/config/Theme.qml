pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/eclyra"
    readonly property string palettePath: stateDir + "/palette.json"

    // Palette metadata
    property string presetName: "Nebula Void"
    property string presetId: "nebula-void"
    property string mode: "dark"
    property string source: "preset"
    property string wallpaperPath: ""
    readonly property bool isDark: mode !== "light"

    // Core semantic colors (defaults match Nebula Void fallback)
    property color rawBackground: "#0B0D18"
    property color rawSurface: "#121626"
    property color rawSurfaceElevated: "#1B2036"
    property color primary: "#A78BFA"
    property color secondary: "#7DD3FC"
    property color textPrimary: "#E6E9F5"
    property color textSecondary: "#8F98B8"
    property color rawBorder: "#A78BFA"
    property color rawHover: "#FFFFFF"
    property color rawActive: "#A78BFA"
    property color warning: "#FBBF24"
    property color error: "#F87171"
    property color success: "#34D399"

    // Derived obsidian-translucent tokens (crisp depth without expensive blur shaders)
    readonly property color background: rawBackground
    readonly property color surface: withAlpha(rawSurface, isDark ? 0.88 : 0.90)
    readonly property color surfaceStrong: withAlpha(rawSurface, isDark ? 0.94 : 0.96)
    readonly property color surfaceElevated: withAlpha(rawSurfaceElevated, isDark ? 0.94 : 0.96)
    readonly property color surfaceSoft: withAlpha(rawSurfaceElevated, isDark ? 0.56 : 0.68)
    readonly property color border: withAlpha(rawBorder, isDark ? 0.22 : 0.14)
    readonly property color borderStrong: withAlpha(primary, isDark ? 0.48 : 0.40)
    readonly property color rimHighlight: isDark ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(1, 1, 1, 0.78)
    readonly property color hover: withAlpha(rawHover, isDark ? 0.07 : 0.05)
    readonly property color pressed: withAlpha(rawHover, isDark ? 0.12 : 0.09)
    readonly property color active: withAlpha(rawActive, isDark ? 0.18 : 0.13)
    readonly property color primarySoft: withAlpha(primary, isDark ? 0.16 : 0.12)
    readonly property color secondarySoft: withAlpha(secondary, isDark ? 0.15 : 0.11)
    readonly property color textOnPrimary: isDark ? "#0B0D18" : "#FFFFFF"

    // Typography (all verified installed on host)
    readonly property string fontDisplay: "Space Grotesk"
    readonly property string fontBody: "Google Sans"
    readonly property string fontMono: "JetBrains Mono"
    readonly property string fontIcon: "BlexMono Nerd Font"

    // Type scale (tuned for crisp legibility at 1366x768)
    readonly property int fontXs: 10
    readonly property int fontSm: 11
    readonly property int fontMd: 12
    readonly property int fontLg: 14
    readonly property int fontXl: 18
    readonly property int fontClock: 52

    // Spacing & Radius scale
    readonly property int space1: 4
    readonly property int space2: 8
    readonly property int space3: 12
    readonly property int space4: 16
    readonly property int space5: 20
    readonly property int radiusSm: 6
    readonly property int radiusMd: 10
    readonly property int radiusLg: 13
    readonly property int radiusPill: 999

    // Motion tokens (disciplined, hardware-friendly; disabled when reduceMotion is on)
    readonly property int animFast: Settings.reduceMotion ? 0 : 110
    readonly property int animNormal: Settings.reduceMotion ? 0 : 165
    readonly property int animPopup: Settings.reduceMotion ? 0 : 195

    function withAlpha(col: color, a: real): color {
        return Qt.rgba(col.r, col.g, col.b, a);
    }

    function applyPalette(raw: string): void {
        if (!raw || raw.trim().length === 0) return;
        try {
            const p = JSON.parse(raw);
            if (typeof p.name === "string") root.presetName = p.name;
            if (typeof p.id === "string") root.presetId = p.id;
            if (typeof p.mode === "string") root.mode = p.mode;
            if (typeof p.source === "string") root.source = p.source;
            if (typeof p.wallpaper === "string") root.wallpaperPath = p.wallpaper;
            const c = p.colors || {};
            if (c.background) root.rawBackground = c.background;
            if (c.surface) root.rawSurface = c.surface;
            if (c.surfaceElevated) root.rawSurfaceElevated = c.surfaceElevated;
            if (c.primary) root.primary = c.primary;
            if (c.secondary) root.secondary = c.secondary;
            if (c.textPrimary) root.textPrimary = c.textPrimary;
            if (c.textSecondary) root.textSecondary = c.textSecondary;
            if (c.border) root.rawBorder = c.border;
            if (c.hover) root.rawHover = c.hover;
            if (c.active) root.rawActive = c.active;
            if (c.warning) root.warning = c.warning;
            if (c.error) root.error = c.error;
            if (c.success) root.success = c.success;
        } catch (e) {
            console.warn("ECLYRA Theme: failed to parse palette.json:", e);
        }
    }

    function setPreset(id: string): void {
        themeCmd.command = ["eclyra-theme", "preset", id];
        themeCmd.running = false;
        themeCmd.running = true;
    }

    function toggleMode(): void {
        themeCmd.command = ["eclyra-theme", "toggle-mode"];
        themeCmd.running = false;
        themeCmd.running = true;
    }

    FileView {
        id: paletteFile
        path: root.palettePath
        watchChanges: true
        blockLoading: false
        onLoaded: root.applyPalette(text())
        onFileChanged: paletteFile.reload()
    }

    Process {
        id: themeCmd
        onExited: paletteFile.reload()
    }
}
