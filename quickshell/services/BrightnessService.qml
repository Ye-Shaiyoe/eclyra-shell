pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property bool available: false
    property int percent: 50
    property string device: ""

    readonly property string iconName: {
        if (!available) return "󰃞";
        if (percent < 30) return "󰃞";
        if (percent < 70) return "󰃟";
        return "󰃠";
    }

    function refresh(): void {
        if (readProc.running) return;
        readProc.running = true;
    }

    function setPercent(val: real): void {
        const pct = Math.max(5, Math.min(100, Math.round(val)));
        if (pct === root.percent && setProc.running) return;
        root.percent = pct;
        setProc.command = ["brightnessctl", "set", pct + "%"];
        setProc.running = false;
        setProc.running = true;
    }

    function step(delta: int): void {
        setPercent(root.percent + delta);
    }

    function parseLine(line: string): void {
        // Format from `brightnessctl -m`: device,class,current,percent%,max
        const parts = (line || "").trim().split(",");
        if (parts.length >= 4) {
            root.device = parts[0];
            const pctStr = parts[3].replace("%", "");
            const parsed = parseInt(pctStr);
            if (!isNaN(parsed)) {
                root.percent = Math.max(0, Math.min(100, parsed));
                root.available = true;
            }
        }
    }

    Component.onCompleted: refresh()

    Process {
        id: readProc
        command: ["brightnessctl", "-m"]
        stdout: SplitParser {
            splitMarker: "\n"
            onRead: line => root.parseLine(line)
        }
    }

    Process {
        id: setProc
    }

    // Event-driven watcher on intel_backlight / backlight changes (zero polling!)
    Process {
        id: watchProc
        command: [
            "sh", "-c",
            "path=$(ls /sys/class/backlight/*/brightness 2>/dev/null | head -n 1); " +
            "[ -n \"$path\" ] && command -v inotifywait >/dev/null 2>&1 && " +
            "exec inotifywait -m -q -e modify \"$path\""
        ]
        running: true
        stdout: SplitParser {
            splitMarker: "\n"
            onRead: () => root.refresh()
        }
    }
}
