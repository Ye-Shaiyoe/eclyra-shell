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

// ECLYRA-SHELL — Primary Desktop Shell Root
// Lightweight architecture:
//   - Only TopBar + ToastStack stay alive when idle.
//   - All interactive overlays use lazy Loaders (active: false => zero RAM/timers).
ShellRoot {
    id: root

    // "" | "launcher" | "control" | "notifications" | "overview" | "music" | "wallpaper"
    property string activeOverlay: ""
    property string controlTab: "main"

    function toggleOverlay(name: string, tab: string): void {
        if (root.activeOverlay === name && (name !== "control" || root.controlTab === (tab || "main"))) {
            root.activeOverlay = "";
        } else {
            if (name === "control") {
                root.controlTab = tab || "main";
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
        function toggleControlCenter(): void { root.toggleOverlay("control", "main"); }
        function toggleNetwork(): void { root.toggleOverlay("control", "network"); }
        function toggleBluetooth(): void { root.toggleOverlay("control", "bluetooth"); }
        function toggleNotifications(): void { root.toggleOverlay("notifications", ""); }
        function toggleOverview(): void { root.toggleOverlay("overview", ""); }
        function toggleMusic(): void { root.toggleOverlay("music", ""); }
        function toggleWallpaper(): void { root.toggleOverlay("wallpaper", ""); }
        function closeAll(): void { root.closeAll(); }
        function toggleThemeMode(): void { Theme.toggleMode(); }
        function toggleDnd(): void { NotificationService.toggleDnd(); }
        function lock(): void {
            root.closeAll();
            lockScreen.active = true;
        }
    }

    // Always-on lightweight slim panel
    TopBar {
        activeOverlay: root.activeOverlay
        onToggleOverlay: (name, tab) => root.toggleOverlay(name, tab)
    }

    // Ephemeral notification toast stack (hidden when empty or DND)
    ToastStack {}

    // Lazy-loaded interactive overlays (Quickshell LazyLoader supports PanelWindow!)
    LazyLoader {
        active: root.activeOverlay === "launcher"
        AppLauncher {
            onCloseRequested: root.closeAll()
        }
    }

    LazyLoader {
        active: root.activeOverlay === "control"
        ControlCenter {
            activeTab: root.controlTab
            onCloseRequested: root.closeAll()
            onOpenWallpaperRequested: root.activeOverlay = "wallpaper"
        }
    }

    LazyLoader {
        active: root.activeOverlay === "notifications"
        NotificationCenter {
            onCloseRequested: root.closeAll()
        }
    }

    LazyLoader {
        active: root.activeOverlay === "overview"
        CanvasOverview {
            onCloseRequested: root.closeAll()
        }
    }

    LazyLoader {
        active: root.activeOverlay === "music"
        MediaCard {
            onCloseRequested: root.closeAll()
        }
    }

    LazyLoader {
        active: root.activeOverlay === "wallpaper"
        WallpaperPicker {
            onCloseRequested: root.closeAll()
        }
    }

    // Secure Wayland session lock (ext-session-lock-v1 + PAM)
    CosmicLock {
        id: lockScreen
    }
}
