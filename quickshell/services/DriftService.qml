pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property bool connected: false
    property var camera: [0.0, 0.0]
    property real zoom: 1.0
    property var canvas: ({})
    property string layout: ""
    property bool capsLock: false
    property bool numLock: false
    property string activeBookmark: ""
    property var bookmarks: []
    property var focused: null
    property int windowCount: 0
    property var windows: []
    property var outputs: []

    readonly property int zoomPercent: Math.round(zoom * 100)
    readonly property string focusedTitle: {
        if (!focused) return "";
        return (focused.title && focused.title.length > 0) ? focused.title : (focused.app_id || "");
    }
    readonly property string focusedAppId: focused ? (focused.app_id || "") : ""
    readonly property bool focusedPinned: focused ? Boolean(focused.pinned) : false
    readonly property bool focusedSuspended: focused ? Boolean(focused.suspended) : false

    function parseLine(line: string): void {
        if (!line || line.trim().length === 0) return;
        try {
            const s = JSON.parse(line);
            root.connected = Boolean(s.connected);
            root.camera = Array.isArray(s.camera) ? s.camera : [0.0, 0.0];
            root.zoom = (typeof s.zoom === "number") ? s.zoom : 1.0;
            root.canvas = s.canvas || ({});
            root.layout = s.layout || "";
            root.capsLock = Boolean(s.capsLock);
            root.numLock = Boolean(s.numLock);
            root.activeBookmark = s.activeBookmark || "";
            root.bookmarks = Array.isArray(s.bookmarks) ? s.bookmarks : [];
            root.focused = s.focused || null;
            root.windowCount = (typeof s.windowCount === "number") ? s.windowCount : 0;
            root.windows = Array.isArray(s.windows) ? s.windows : [];
            root.outputs = Array.isArray(s.outputs) ? s.outputs : [];
        } catch (e) {
            console.warn("ECLYRA DriftService: parse error:", e);
        }
    }

    function runMsg(args: var): void {
        actionProc.command = ["driftwm", "msg"].concat(args);
        actionProc.running = false;
        actionProc.running = true;
    }

    function goToBookmark(name: string): void {
        if (!name) return;
        runMsg(["action", "go-to-bookmark", name]);
    }

    function addBookmarkAtCamera(name: string): void {
        const clean = name.trim();
        if (!clean) return;
        const cx = Math.round(root.camera[0] || 0);
        const cy = Math.round(root.camera[1] || 0);
        runMsg(["bookmark", clean, String(cx), String(cy)]);
        refreshTimer.restart();
    }

    function deleteBookmark(name: string): void {
        if (!name) return;
        runMsg(["bookmark", "--delete", name]);
        refreshTimer.restart();
    }

    function focusWindow(id: var): void {
        if (id === undefined || id === null) return;
        runMsg(["focus", "--id", String(id)]);
    }

    function closeWindow(id: var): void {
        if (id === undefined || id === null) return;
        runMsg(["close", "--id", String(id)]);
    }

    function togglePin(id: var, pinned: bool): void {
        if (id === undefined || id === null) return;
        runMsg(["pin", "--id", String(id), pinned ? "off" : "on"]);
        refreshTimer.restart();
    }

    function suspendWindow(id: var): void {
        if (id === undefined || id === null) return;
        runMsg(["suspend", "--id", String(id)]);
        refreshTimer.restart();
    }

    function relaunchWindow(id: var): void {
        if (id === undefined || id === null) return;
        runMsg(["relaunch", "--id", String(id)]);
        refreshTimer.restart();
    }

    function setWindowOpacity(id: var, value: real): void {
        if (id === undefined || id === null) return;
        const clamped = Math.max(0.25, Math.min(1.0, value));
        runMsg(["opacity", "--id", String(id), clamped.toFixed(2)]);
    }

    function setZoom(level: real): void {
        const clamped = Math.max(0.2, Math.min(2.5, level));
        runMsg(["zoom", clamped.toFixed(2)]);
    }

    function panTo(x: real, y: real): void {
        runMsg(["camera", String(Math.round(x)), String(Math.round(y))]);
    }

    function zoomFit(): void {
        runMsg(["action", "zoom-to-fit"]);
    }

    function refresh(): void {
        onceProc.running = false;
        onceProc.running = true;
    }

    // Main throttled subscription stream (~12 Hz max during pan/drag, instant for discrete changes)
    Process {
        id: bridgeProc
        command: ["eclyra-drift-bridge", "--interval", "0.083"]
        running: true
        stdout: SplitParser {
            splitMarker: "\n"
            onRead: data => root.parseLine(data)
        }
        onExited: restartTimer.restart()
    }

    Process {
        id: onceProc
        command: ["eclyra-drift-bridge", "--once"]
        stdout: SplitParser {
            splitMarker: "\n"
            onRead: data => root.parseLine(data)
        }
    }

    Process {
        id: actionProc
    }

    Timer {
        id: restartTimer
        interval: 2500
        repeat: false
        onTriggered: {
            if (!bridgeProc.running) bridgeProc.running = true;
        }
    }

    Timer {
        id: refreshTimer
        interval: 180
        repeat: false
        onTriggered: root.refresh()
    }
}
