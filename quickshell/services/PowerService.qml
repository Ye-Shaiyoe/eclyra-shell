pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../config"

// Manages Power Profiles (powerprofilesctl), Caffeine (native Wayland IdleInhibitor
// state consumed by TopBar), Night Light (smooth wl-gammarelay-rs DBus with wlsunset
// fallback), and real session power actions.
Singleton {
    id: root

    property bool powerProfilesAvailable: false
    property string powerProfile: "balanced"
    property bool caffeineOn: false

    property bool nightLightOn: false
    property bool nightLightAvailable: false
    property bool gammaRelayAvailable: false
    property bool wlsunsetAvailable: false
    property int nightLightTemp: {
        const parsed = parseInt(Settings.nightLightTemp || "4000");
        return isNaN(parsed) ? 4000 : Math.max(2500, Math.min(6000, parsed));
    }

    readonly property string profileLabel: {
        if (powerProfile === "power-saver") return "Saver";
        if (powerProfile === "performance") return "Perf";
        return "Balanced";
    }

    function refresh(): void {
        if (checkProc.running) return;
        checkProc.running = true;
    }

    function toggleCaffeine(): void {
        root.caffeineOn = !root.caffeineOn;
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

    function _applyGammaTemp(kelvin: int): void {
        const safeK = Math.max(2500, Math.min(6500, Math.round(kelvin)));
        gammaCmd.command = [
            "sh", "-c",
            "if ! busctl --user list 2>/dev/null | grep -q 'rs.wl-gammarelay'; then " +
            "  nohup wl-gammarelay-rs run </dev/null >/dev/null 2>&1 & " +
            "  i=0; while [ $i -lt 15 ]; do " +
            "    busctl --user introspect rs.wl-gammarelay / >/dev/null 2>&1 && break; " +
            "    sleep 0.08; i=$((i+1)); " +
            "  done; " +
            "fi; " +
            "busctl --user set-property rs.wl-gammarelay / rs.wl.gammarelay Temperature q \"$1\"",
            "sh", String(safeK)
        ];
        gammaCmd.running = false;
        gammaCmd.running = true;
    }

    function setNightLightTemp(kelvin: real): void {
        const k = Math.max(2500, Math.min(6000, Math.round(kelvin / 100) * 100));
        if (k === root.nightLightTemp) return;
        root.nightLightTemp = k;
        Settings.nightLightTemp = String(k);
        tempSaveTimer.restart();
        if (root.nightLightOn) {
            tempApplyTimer.restart();
        }
    }

    function _startNightLight(): void {
        if (root.gammaRelayAvailable) {
            _applyGammaTemp(root.nightLightTemp);
            return;
        }
        if (root.wlsunsetAvailable) {
            const safeLow = Math.max(2500, Math.min(6000, root.nightLightTemp));
            const safeHigh = Math.min(6500, safeLow + 1);
            nightProc.command = ["wlsunset", "-T", String(safeHigh), "-t", String(safeLow)];
            nightProc.running = false;
            nightProc.running = true;
        }
    }

    function _stopNightLight(): void {
        if (root.gammaRelayAvailable) {
            _applyGammaTemp(6500);
        }
        if (root.wlsunsetAvailable) {
            stopNightProc.running = false;
            stopNightProc.running = true;
        }
    }

    function toggleNightLight(): void {
        if (!root.nightLightAvailable) return;
        if (root.nightLightOn) {
            root.nightLightOn = false;
            _stopNightLight();
        } else {
            root.nightLightOn = true;
            _startNightLight();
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
            root.gammaRelayAvailable = Boolean(d.gr);
            root.wlsunsetAvailable = Boolean(d.wl);
            root.nightLightAvailable = root.gammaRelayAvailable || root.wlsunsetAvailable;
            root.nightLightOn = Boolean(d.nlActive);
            if (typeof d.temp === "number" && d.temp >= 2500 && d.temp < 6400) {
                root.nightLightTemp = Math.round(d.temp / 100) * 100;
            }
        } catch (e) {}
    }

    Component.onCompleted: refresh()

    Timer {
        id: tempApplyTimer
        interval: 90
        repeat: false
        onTriggered: {
            if (!root.nightLightOn) return;
            if (root.gammaRelayAvailable) {
                root._applyGammaTemp(root.nightLightTemp);
            } else if (root.wlsunsetAvailable) {
                stopNightProc.running = false;
                stopNightProc.running = true;
                restartWlsunsetTimer.restart();
            }
        }
    }

    Timer {
        id: restartWlsunsetTimer
        interval: 180
        repeat: false
        onTriggered: {
            if (root.nightLightOn && !root.gammaRelayAvailable) {
                root._startNightLight();
            }
        }
    }

    Timer {
        id: tempSaveTimer
        interval: 450
        repeat: false
        onTriggered: Settings.save()
    }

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
            "gr = bool(shutil.which('wl-gammarelay-rs')) and bool(shutil.which('busctl'))\n" +
            "wl = bool(shutil.which('wlsunset'))\n" +
            "nl_active = False\n" +
            "temp = None\n" +
            "if gr:\n" +
            "  t = subprocess.run(['busctl', '--user', 'get-property', 'rs.wl-gammarelay', '/', 'rs.wl.gammarelay', 'Temperature'], capture_output=True, text=True, timeout=1.5)\n" +
            "  if t.returncode == 0 and t.stdout.strip():\n" +
            "    parts = t.stdout.strip().split()\n" +
            "    if len(parts) >= 2 and parts[-1].isdigit():\n" +
            "      temp = int(parts[-1])\n" +
            "      nl_active = temp < 6400\n" +
            "if not nl_active and wl:\n" +
            "  nl_active = subprocess.run(['pgrep', '-x', 'wlsunset'], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL).returncode == 0\n" +
            "print(json.dumps({'pp': pp, 'profile': prof, 'gr': gr, 'wl': wl, 'nlActive': nl_active, 'temp': temp}))\n"
        ]
        stdout: SplitParser {
            splitMarker: "\n"
            onRead: line => root.parseCheck(line)
        }
    }

    Process {
        id: gammaCmd
    }

    Process {
        id: nightProc
        onExited: {
            if (!root.gammaRelayAvailable) root.nightLightOn = false;
        }
    }

    Process {
        id: stopNightProc
        command: ["pkill", "-x", "wlsunset"]
    }

    Process {
        id: actionProc
    }
}
