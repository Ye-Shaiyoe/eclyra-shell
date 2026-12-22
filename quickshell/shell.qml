import QtQuick
import Quickshell
import Quickshell.Io
import "config"
import "services"
import "components/Panel"
import "components/Notifications"
import "components/Launcher"
import "components/ControlCenter"
import "components/Workspace"
import "components/Music"
import "components/Wallpaper"
import "components/LockScreen"
import "components/Osd"
import "components/Capture"
import "components/Calendar"

// ECLYRA-SHELL — Primary Desktop Shell Root
// Lightweight architecture:
//   - Only TopBar + ToastStack + auto-hiding OsdPill stay mounted when idle.
//   - Interactive overlays use LazyLoader with delayed unmount (`renderedOverlay`)
//     so smooth open/close animations play cleanly before RAM is freed.
ShellRoot {
    id: root

    // "" | "launcher" | "control" | "notifications" | "overview" | "music" | "wallpaper" | "capture" | "calendar"
    property string activeOverlay: ""
    property string renderedOverlay: ""
    property string controlTab: "main"
    property string launcherInitialQuery: ""

    onActiveOverlayChanged: {
        if (activeOverlay !== "") {
            unmountTimer.stop();
            renderedOverlay = activeOverlay;
        } else if (Theme.animClose <= 0) {
            renderedOverlay = "";
        } else {
            unmountTimer.restart();
        }
    }

    Timer {
        id: unmountTimer
        interval: Theme.animClose + 25
        repeat: false
        onTriggered: {
            if (root.activeOverlay === "") {
                root.renderedOverlay = "";
                root.launcherInitialQuery = "";
            }
        }
    }

    function toggleOverlay(name: string, tab: string): void {
        const nextQuery = (name === "launcher") ? (tab || "") : "";
        if (root.activeOverlay === name && (
            (name !== "control" || root.controlTab === (tab || "main")) &&
            (name !== "launcher" || root.launcherInitialQuery === nextQuery)
        )) {
            root.activeOverlay = "";
        } else {
            if (name === "control") {
                root.controlTab = tab || "main";
            } else if (name === "launcher") {
                root.launcherInitialQuery = nextQuery;
            }
            root.activeOverlay = name;
        }
    }

    function closeAll(): void {
        root.activeOverlay = "";
    }

    // IPC surface for DriftWM keybindings & eclyra-lock
    IpcHandler {
        target: "eclyra"

        function toggleLauncher(): void { root.toggleOverlay("launcher", ""); }
        function toggleClipboard(): void { root.toggleOverlay("launcher", ":clip "); }
        function toggleCommands(): void { root.toggleOverlay("launcher", "> "); }
        function toggleWindowSwitcher(): void { root.toggleOverlay("launcher", ":win "); }
        function toggleControlCenter(): void { root.toggleOverlay("control", "main"); }
        function toggleNetwork(): void { root.toggleOverlay("control", "network"); }
        function toggleBluetooth(): void { root.toggleOverlay("control", "bluetooth"); }
        function toggleNotifications(): void { root.toggleOverlay("notifications", ""); }
        function toggleOverview(): void { root.toggleOverlay("overview", ""); }
        function toggleMusic(): void { root.toggleOverlay("music", ""); }
        function toggleWallpaper(): void { root.toggleOverlay("wallpaper", ""); }
        function toggleCapture(): void { root.toggleOverlay("capture", ""); }
        function toggleCalendar(): void { root.toggleOverlay("calendar", ""); }
        function closeAll(): void { root.closeAll(); }
        function toggleThemeMode(): void { Theme.toggleMode(); }
        function toggleGlassMode(): void { Theme.toggleGlassMode(); }
        function toggleCaffeine(): void { PowerService.toggleCaffeine(); }
        function toggleDnd(): void { NotificationService.toggleDnd(); }
        function lock(): void {
            root.closeAll();
            lockScreen.active = true;
        }
    }

    // Always-on lightweight slim glass panel
    TopBar {
        activeOverlay: root.activeOverlay
        onToggleOverlay: (name, tab) => root.toggleOverlay(name, tab)
    }

    // Ephemeral notification toast stack (hidden when empty or DND)
    ToastStack {}

    // Auto-hiding floating glass OSD pill (Volume, Brightness, Mic, Caps Lock)
    OsdPill {}

    // Lazy-loaded interactive overlays (animated exit before unmount)
    LazyLoader {
        active: root.renderedOverlay === "launcher"
        AppLauncher {
            open: root.activeOverlay === "launcher"
            initialQuery: root.launcherInitialQuery
            onCloseRequested: root.closeAll()
            onOpenOverlayRequested: (name, tab) => root.toggleOverlay(name, tab)
        }
    }

    LazyLoader {
        active: root.renderedOverlay === "control"
        ControlCenter {
            open: root.activeOverlay === "control"
            activeTab: root.controlTab
            onCloseRequested: root.closeAll()
            onOpenWallpaperRequested: root.activeOverlay = "wallpaper"
        }
    }

    LazyLoader {
        active: root.renderedOverlay === "notifications"
        NotificationCenter {
            open: root.activeOverlay === "notifications"
            onCloseRequested: root.closeAll()
        }
    }

    LazyLoader {
        active: root.renderedOverlay === "overview"
        CanvasOverview {
            open: root.activeOverlay === "overview"
            onCloseRequested: root.closeAll()
        }
    }

    LazyLoader {
        active: root.renderedOverlay === "music"
        MediaCard {
            open: root.activeOverlay === "music"
            onCloseRequested: root.closeAll()
        }
    }

    LazyLoader {
        active: root.renderedOverlay === "wallpaper"
        WallpaperPicker {
            open: root.activeOverlay === "wallpaper"
            onCloseRequested: root.closeAll()
        }
    }

    LazyLoader {
        active: root.renderedOverlay === "capture"
        CaptureBar {
            open: root.activeOverlay === "capture"
            onCloseRequested: root.closeAll()
        }
    }

    LazyLoader {
        active: root.renderedOverlay === "calendar"
        CalendarPopover {
            open: root.activeOverlay === "calendar"
            onCloseRequested: root.closeAll()
            onOpenControlRequested: root.toggleOverlay("control", "main")
        }
    }

    // Secure Wayland session lock (ext-session-lock-v1 + PAM)
    CosmicLock {
        id: lockScreen
    }
}
