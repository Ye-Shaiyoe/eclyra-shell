pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Lazy Bluetooth service via bluetoothctl.
// Discovery NEVER runs in the background — only while the Bluetooth pane is open.
Singleton {
    id: root

    property bool available: false
    property bool powered: false
    property bool discovering: false
    property int connectedCount: 0
    property string connectedName: ""
    property var devices: []

    readonly property string iconName: {
        if (!available || !powered) return "󰂲";
        if (connectedCount > 0) return "󰂱";
        return "󰂯";
    }

    readonly property string summary: {
        if (!available) return "No Adapter";
        if (!powered) return "Off";
        if (connectedCount > 1) return connectedCount + " connected";
        if (connectedCount === 1) return connectedName || "Connected";
        return "On";
    }

    function refresh(): void {
        if (queryProc.running) return;
        queryProc.running = true;
    }

    function togglePower(): void {
        if (!root.available) return;
        actionProc.command = ["bluetoothctl", "power", root.powered ? "off" : "on"];
        actionProc.running = false;
        actionProc.running = true;
    }

    function setDiscovery(enabled: bool): void {
        if (!root.available || !root.powered) {
            scanProc.running = false;
            root.discovering = false;
            return;
        }
        if (enabled) {
            root.discovering = true;
            scanProc.running = false;
            scanProc.running = true;
            discoveryStopTimer.restart();
        } else {
            root.discovering = false;
            scanProc.running = false;
            discoveryStopTimer.stop();
        }
    }

    function connectDevice(mac: string, connected: bool): void {
        if (!mac) return;
        actionProc.command = ["bluetoothctl", connected ? "disconnect" : "connect", mac];
        actionProc.running = false;
        actionProc.running = true;
    }

    function parseResult(raw: string): void {
        try {
            const d = JSON.parse(raw);
            root.available = Boolean(d.available);
            root.powered = Boolean(d.powered);
            root.connectedCount = (typeof d.connectedCount === "number") ? d.connectedCount : 0;
            root.connectedName = d.connectedName || "";
            root.devices = Array.isArray(d.devices) ? d.devices : [];
        } catch (e) {
            root.available = false;
        }
    }

    Component.onCompleted: refresh()

    Process {
        id: queryProc
        command: [
            "python3", "-c",
            "import json, shutil, subprocess\n" +
            "if not shutil.which('bluetoothctl'):\n" +
            "  print(json.dumps({'available': False})); raise SystemExit(0)\n" +
            "def run(args):\n" +
            "  try:\n" +
            "    r = subprocess.run(args, capture_output=True, text=True, timeout=2.5)\n" +
            "    return r.stdout if r.returncode == 0 else ''\n" +
            "  except Exception: return ''\n" +
            "show = run(['bluetoothctl', 'show'])\n" +
            "if 'Controller ' not in show:\n" +
            "  print(json.dumps({'available': False})); raise SystemExit(0)\n" +
            "powered = 'Powered: yes' in show\n" +
            "devs = []\n" +
            "conn_count = 0; conn_name = ''\n" +
            "for line in run(['bluetoothctl', 'devices']).splitlines():\n" +
            "  parts = line.split(' ', 2)\n" +
            "  if len(parts) < 3 or parts[0] != 'Device': continue\n" +
            "  mac, name = parts[1], parts[2].strip()\n" +
            "  info = run(['bluetoothctl', 'info', mac])\n" +
            "  paired = 'Paired: yes' in info\n" +
            "  conn = 'Connected: yes' in info\n" +
            "  if conn:\n" +
            "    conn_count += 1\n" +
            "    if not conn_name: conn_name = name\n" +
            "  if paired or conn or powered:\n" +
            "    devs.append({'mac': mac, 'name': name, 'paired': paired, 'connected': conn})\n" +
            "devs.sort(key=lambda x: (not x['connected'], not x['paired'], x['name'].lower()))\n" +
            "print(json.dumps({'available': True, 'powered': powered, 'connectedCount': conn_count, 'connectedName': conn_name, 'devices': devs[:14]}))\n"
        ]
        stdout: SplitParser {
            splitMarker: "\n"
            onRead: line => root.parseResult(line)
        }
    }

    Process {
        id: actionProc
        onExited: delayedRefresh.restart()
    }

    Process {
        id: scanProc
        command: ["bluetoothctl", "--timeout", "12", "scan", "on"]
        onExited: {
            root.discovering = false;
            root.refresh();
        }
    }

    Timer {
        id: delayedRefresh
        interval: 600
        repeat: false
        onTriggered: root.refresh()
    }

    Timer {
        id: discoveryStopTimer
        interval: 12500
        repeat: false
        onTriggered: root.setDiscovery(false)
    }
}
