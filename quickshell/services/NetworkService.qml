pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// NetworkManager integration using event-driven `nmcli monitor`.
// Lazy Wi-Fi scanning runs ONLY when the user opens the Network pane.
// Never logs or stores Wi-Fi passwords.
Singleton {
    id: root

    property bool available: false
    property bool wifiEnabled: false
    property bool connected: false
    property string connectionType: "none" // wifi | ethernet | none
    property string ssid: ""
    property int signal: 0
    property string deviceName: ""
    property string ipAddress: ""
    property bool scanning: false
    property var networks: []
    property string statusMessage: ""

    readonly property string iconName: {
        if (!available) return "󰤮";
        if (connectionType === "ethernet") return "󰈀";
        if (!wifiEnabled) return "󰤮";
        if (!connected) return "󰤯";
        if (signal >= 75) return "󰤨";
        if (signal >= 50) return "󰤥";
        if (signal >= 25) return "󰤢";
        return "󰤟";
    }

    readonly property string summary: {
        if (!available) return "Unavailable";
        if (connectionType === "ethernet") return "Ethernet";
        if (!wifiEnabled) return "Wi-Fi Off";
        if (connected && ssid.length > 0) return ssid;
        return "Disconnected";
    }

    function refreshStatus(): void {
        if (statusProc.running) return;
        statusProc.running = true;
    }

    function toggleWifi(): void {
        const next = root.wifiEnabled ? "off" : "on";
        actionProc.command = ["nmcli", "radio", "wifi", next];
        actionProc.running = false;
        actionProc.running = true;
    }

    function scanWifi(): void {
        if (!root.available || !root.wifiEnabled || scanProc.running) return;
        root.scanning = true;
        root.statusMessage = "";
        scanProc.running = true;
    }

    function connectWifi(targetSsid: string, password: string): void {
        if (!targetSsid) return;
        root.statusMessage = "Connecting to " + targetSsid + "…";
        if (password && password.length > 0) {
            // Pass credentials directly via argv (never logged, never written to files)
            connectProc.command = ["nmcli", "device", "wifi", "connect", targetSsid, "password", password];
        } else {
            connectProc.command = ["nmcli", "device", "wifi", "connect", targetSsid];
        }
        connectProc.running = false;
        connectProc.running = true;
    }

    function disconnectDevice(): void {
        if (!root.deviceName) return;
        actionProc.command = ["nmcli", "device", "disconnect", root.deviceName];
        actionProc.running = false;
        actionProc.running = true;
    }

    function parseStatus(raw: string): void {
        try {
            const d = JSON.parse(raw);
            root.available = Boolean(d.available);
            root.wifiEnabled = Boolean(d.wifiEnabled);
            root.connected = Boolean(d.connected);
            root.connectionType = d.connectionType || "none";
            root.ssid = d.ssid || "";
            root.signal = (typeof d.signal === "number") ? d.signal : 0;
            root.deviceName = d.deviceName || "";
            root.ipAddress = d.ipAddress || "";
        } catch (e) {
            root.available = false;
        }
    }

    function parseScan(raw: string): void {
        root.scanning = false;
        try {
            const arr = JSON.parse(raw);
            root.networks = Array.isArray(arr) ? arr : [];
        } catch (e) {
            root.networks = [];
        }
    }

    Component.onCompleted: refreshStatus()

    Process {
        id: statusProc
        command: [
            "python3", "-c",
            "import json, re, shutil, subprocess\n" +
            "if not shutil.which('nmcli'):\n" +
            "  print(json.dumps({'available': False})); raise SystemExit(0)\n" +
            "def split_t(line):\n" +
            "  return [p.replace('\\\\:', ':').replace('\\\\\\\\', '\\\\') for p in re.split(r'(?<!\\\\):', line)]\n" +
            "def run(args):\n" +
            "  r = subprocess.run(args, capture_output=True, text=True, timeout=2)\n" +
            "  return r.stdout.strip() if r.returncode == 0 else ''\n" +
            "radio = run(['nmcli', 'radio', 'wifi']).lower() == 'enabled'\n" +
            "devs = run(['nmcli', '-t', '-f', 'DEVICE,TYPE,STATE,CONNECTION', 'device'])\n" +
            "conn_type = 'none'; dev_name = ''; active_name = ''; connected = False\n" +
            "for line in devs.splitlines():\n" +
            "  parts = split_t(line)\n" +
            "  if len(parts) >= 4 and parts[2] == 'connected':\n" +
            "    if parts[1] == 'ethernet': conn_type, dev_name, active_name, connected = 'ethernet', parts[0], parts[3], True; break\n" +
            "    if parts[1] == 'wifi': conn_type, dev_name, active_name, connected = 'wifi', parts[0], parts[3], True\n" +
            "sig = 0\n" +
            "if conn_type == 'wifi':\n" +
            "  for line in run(['nmcli', '-t', '-f', 'IN-USE,SSID,SIGNAL', 'device', 'wifi', 'list', '--rescan', 'no']).splitlines():\n" +
            "    if line.startswith('*:'):\n" +
            "      p = split_t(line)\n" +
            "      if len(p) >= 3:\n" +
            "        active_name = p[1] or active_name\n" +
            "        sig = int(p[2]) if p[2].isdigit() else 0\n" +
            "      break\n" +
            "ip = ''\n" +
            "if dev_name:\n" +
            "  out = run(['nmcli', '-t', '-f', 'IP4.ADDRESS', 'device', 'show', dev_name])\n" +
            "  if out: ip = out.splitlines()[0].split(':', 1)[-1].split('/')[0]\n" +
            "print(json.dumps({'available': True, 'wifiEnabled': radio, 'connected': connected, 'connectionType': conn_type, 'ssid': active_name, 'signal': sig, 'deviceName': dev_name, 'ipAddress': ip}))\n"
        ]
        stdout: SplitParser {
            splitMarker: "\n"
            onRead: line => root.parseStatus(line)
        }
    }

    Process {
        id: scanProc
        command: [
            "python3", "-c",
            "import json, re, subprocess\n" +
            "def split_t(line):\n" +
            "  return [p.replace('\\\\:', ':').replace('\\\\\\\\', '\\\\') for p in re.split(r'(?<!\\\\):', line)]\n" +
            "r = subprocess.run(['nmcli', '-t', '-f', 'IN-USE,SSID,SIGNAL,SECURITY', 'device', 'wifi', 'list', '--rescan', 'auto'], capture_output=True, text=True, timeout=8)\n" +
            "seen = {}\n" +
            "for line in (r.stdout or '').splitlines():\n" +
            "  parts = split_t(line)\n" +
            "  if len(parts) < 4: continue\n" +
            "  in_use = parts[0] == '*'\n" +
            "  ssid = parts[1].strip()\n" +
            "  if not ssid: continue\n" +
            "  sig = int(parts[2]) if parts[2].isdigit() else 0\n" +
            "  sec = ':'.join(parts[3:]).strip()\n" +
            "  if ssid not in seen or in_use or sig > seen[ssid]['signal']:\n" +
            "    seen[ssid] = {'ssid': ssid, 'signal': sig, 'security': sec, 'active': in_use, 'secured': sec not in ('', '--')}\n" +
            "nets = sorted(seen.values(), key=lambda x: (not x['active'], -x['signal']))[:16]\n" +
            "print(json.dumps(nets))\n"
        ]
        stdout: SplitParser {
            splitMarker: "\n"
            onRead: line => root.parseScan(line)
        }
        onExited: root.scanning = false
    }

    Process {
        id: actionProc
        onExited: refreshDelay.restart()
    }

    Process {
        id: connectProc
        onExited: exitCode => {
            root.statusMessage = (exitCode === 0) ? "Connected" : "Connection failed";
            refreshDelay.restart();
            statusClear.restart();
        }
    }

    // Event-driven NetworkManager watcher
    Process {
        id: monitorProc
        command: ["sh", "-c", "command -v nmcli >/dev/null 2>&1 && exec nmcli monitor"]
        running: true
        stdout: SplitParser {
            splitMarker: "\n"
            onRead: () => refreshDelay.restart()
        }
    }

    Timer {
        id: refreshDelay
        interval: 350
        repeat: false
        onTriggered: root.refreshStatus()
    }

    Timer {
        id: statusClear
        interval: 3500
        repeat: false
        onTriggered: root.statusMessage = ""
    }
}
