pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property bool fastTick: false
    property date now: new Date()

    readonly property string timeText: Qt.formatTime(now, "hh:mm")
    readonly property string timeWithSeconds: Qt.formatTime(now, "hh:mm:ss")
    readonly property string dateShort: Qt.formatDate(now, "ddd dd MMM")
    readonly property string dateFull: Qt.formatDate(now, "dddd, dd MMMM yyyy")

    readonly property string greeting: {
        const h = now.getHours();
        if (h < 5) return "Quiet Hours";
        if (h < 12) return "Good Morning";
        if (h < 17) return "Good Afternoon";
        if (h < 21) return "Good Evening";
        return "Good Night";
    }

    function nextIntervalMs(): int {
        const d = new Date();
        if (root.fastTick) {
            return Math.max(250, 1000 - d.getMilliseconds() + 10);
        }
        return Math.max(1000, (60 - d.getSeconds()) * 1000 - d.getMilliseconds() + 50);
    }

    function sync(): void {
        root.now = new Date();
        clockTimer.interval = root.nextIntervalMs();
        clockTimer.restart();
    }

    onFastTickChanged: sync()
    Component.onCompleted: sync()

    Timer {
        id: clockTimer
        repeat: false
        running: true
        interval: 1000
        onTriggered: root.sync()
    }
}
