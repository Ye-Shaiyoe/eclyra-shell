pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Dual-battery aware service (ThinkPad BAT0 + BAT1 safe).
// Aggregates energy_now / energy_full across present batteries so an empty/bypassed
// BAT0 does not falsely report 0%.
Singleton {
    id: root

    property bool present: false
    property bool charging: false
    property bool acOnline: false
    property int percent: 0
    property string status: "Unknown"
    property var batteries: []

    readonly property bool low: present && !charging && !acOnline && percent <= 20
    readonly property bool critical: present && !charging && !acOnline && percent <= 10

    readonly property string iconName: {
        if (!present) return "󰚥";
        if (charging) return "󰂄";
        if (acOnline && percent >= 95) return "󰚥";
        if (percent >= 90) return "󰁹";
        if (percent >= 75) return "󰂁";
        if (percent >= 60) return "󰁿";
        if (percent >= 45) return "󰁽";
        if (percent >= 30) return "󰁻";
        if (percent >= 15) return "󰁺";
        return "󰂎";
    }

    function refresh(): void {
        if (readerProc.running) return;
        readerProc.running = true;
    }

    function parseOutput(raw: string): void {
        if (!raw || raw.trim().length === 0) return;
        try {
            const data = JSON.parse(raw);
            root.present = Boolean(data.present);
            root.acOnline = Boolean(data.acOnline);
            root.charging = Boolean(data.charging);
            root.percent = (typeof data.percent === "number") ? Math.max(0, Math.min(100, Math.round(data.percent))) : 0;
            root.status = data.status || "Unknown";
            root.batteries = Array.isArray(data.batteries) ? data.batteries : [];
        } catch (e) {
            console.warn("ECLYRA BatteryService: parse error:", e);
        }
    }

    Component.onCompleted: refresh()

    Process {
        id: readerProc
        command: [
            "python3", "-c",
            "import glob, json, os\n" +
            "bats = []\n" +
            "total_now = 0.0\n" +
            "total_full = 0.0\n" +
            "any_charging = False\n" +
            "any_discharging = False\n" +
            "any_full = False\n" +
            "def rf(p):\n" +
            "  try:\n" +
            "    with open(p) as f: return f.read().strip()\n" +
            "  except OSError: return ''\n" +
            "for d in sorted(glob.glob('/sys/class/power_supply/BAT*')):\n" +
            "  name = os.path.basename(d)\n" +
            "  st = rf(d + '/status') or 'Unknown'\n" +
            "  cap_s = rf(d + '/capacity')\n" +
            "  en_s = rf(d + '/energy_now') or rf(d + '/charge_now')\n" +
            "  ef_s = rf(d + '/energy_full') or rf(d + '/charge_full')\n" +
            "  cap = int(cap_s) if cap_s.isdigit() else 0\n" +
            "  en = float(en_s) if en_s else 0.0\n" +
            "  ef = float(ef_s) if ef_s else 0.0\n" +
            "  if ef > 0:\n" +
            "    total_now += en\n" +
            "    total_full += ef\n" +
            "  if st == 'Charging': any_charging = True\n" +
            "  elif st == 'Discharging': any_discharging = True\n" +
            "  elif st == 'Full': any_full = True\n" +
            "  bats.append({'name': name, 'status': st, 'percent': cap, 'energyWh': round(en / 1e6, 2), 'fullWh': round(ef / 1e6, 2)})\n" +
            "ac = False\n" +
            "for p in glob.glob('/sys/class/power_supply/AC*/online') + glob.glob('/sys/class/power_supply/ADP*/online'):\n" +
            "  if rf(p) == '1': ac = True\n" +
            "pct = int(round((total_now / total_full) * 100)) if total_full > 0 else (max((b['percent'] for b in bats), default=0) if bats else 0)\n" +
            "status = 'Charging' if any_charging else ('Discharging' if any_discharging else ('Full' if any_full else ('AC' if ac else 'Unknown')))\n" +
            "print(json.dumps({'present': len(bats) > 0, 'acOnline': ac, 'charging': any_charging, 'percent': pct, 'status': status, 'batteries': bats}))\n"
        ]
        stdout: SplitParser {
            splitMarker: "\n"
            onRead: line => root.parseOutput(line)
        }
    }

    // Low-wakeup 30s check (battery percentage changes slowly)
    Timer {
        interval: 30000
        repeat: true
        running: true
        onTriggered: root.refresh()
    }
}
