pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../config"

// Manages Power Profiles (powerprofilesctl), Night Light (wlsunset / wl-gammarelay-rs),
// and real session power actions.
Singleton {
    id: root

    property bool powerProfilesAvailable: false
    property string powerProfile: "balanced"
    property bool nightLightOn: false
    property bool nightLightAvailable: false

    readonly property string profileLabel: {
        if (powerProfile === "power-saver") return "Saver";
        if (powerProfile === "performance") return "Perf";
        return "Balanced";
    }

    function refresh(): void {
        if (checkProc.running) return;
        checkProc.running = true;
    }

    function setPowerProfile(profile: string): void {
        if (!powerProfilesAvailable) return;
        root.powerProfile = profile;
        actionProc.command = ["powerprofilesctl", "set", profile];
        actionProc.running = false;
        actionProc.running = true;
    }

    function cyclePowerProfile(): void {
        const order = ["power-saver", "balanced", "performance"];
        const idx = order.indexOf(root.powerProfile);
        setPowerProfile(order[(idx + 1) % order.length]);
    }

    function toggleNightLight(): void {
        if (root.nightLightOn) {
            root.nightLightOn = false;
            nightProc.running = false;
            stopNightProc.running = false;
            stopNightProc.running = true;
        } else {
            root.nightLightOn = true;
            const lowTemp = parseInt(Settings.nightLightTemp || "4000");
            const safeLow = isNaN(lowTemp) ? 4000 : Math.max(2500, Math.min(6000, lowTemp));
            const safeHigh = Math.min(6500, safeLow + 1);
            nightProc.command = ["wlsunset", "-T", String(safeHigh), "-t", String(safeLow)];
            nightProc.running = false;
            nightProc.running = true;
        }
    }

    function lockScreen(): void {
        actionProc.command = ["eclyra-lock"];
        actionProc.running = false;
        actionProc.running = true;
    }

    function suspend(): void {
        actionProc.command = ["systemctl", "suspend"];
        actionProc.running = false;
        actionProc.running = true;
    }

    function reboot(): void {
        actionProc.command = ["systemctl", "reboot"];
        actionProc.running = false;
        actionProc.running = true;
    }

    function poweroff(): void {
        actionProc.command = ["systemctl", "poweroff"];
        actionProc.running = false;
        actionProc.running = true;
    }

    function parseCheck(raw: string): void {
        try {
            const d = JSON.parse(raw);
            root.powerProfilesAvailable = Boolean(d.pp);
            if (d.profile) root.powerProfile = d.profile;
            root.nightLightAvailable = Boolean(d.nl);
            root.nightLightOn = Boolean(d.nlActive);
        } catch (e) {}
    }

    Component.onCompleted: refresh()

    Process {
        id: checkProc
        command: [
            "python3", "-c",
            "import json, shutil, subprocess\n" +
            "pp = bool(shutil.which('powerprofilesctl'))\n" +
            "prof = 'balanced'\n" +
            "if pp:\n" +
            "  r = subprocess.run(['powerprofilesctl', 'get'], capture_output=True, text=True, timeout=2)\n" +
            "  if r.returncode == 0 and r.stdout.strip(): prof = r.stdout.strip()\n" +
            "nl = bool(shutil.which('wlsunset'))\n" +
            "nl_active = subprocess.run(['pgrep', '-x', 'wlsunset'], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL).returncode == 0\n" +
            "print(json.dumps({'pp': pp, 'profile': prof, 'nl': nl, 'nlActive': nl_active}))\n"
        ]
        stdout: SplitParser {
            splitMarker: "\n"
            onRead: line => root.parseCheck(line)
        }
    }

    Process {
        id: nightProc
        onExited: root.nightLightOn = false
    }

    Process {
        id: stopNightProc
        command: ["pkill", "-x", "wlsunset"]
    }

    Process {
        id: actionProc
    }
}
