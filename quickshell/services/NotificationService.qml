pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import "../config"

// Native Freedesktop NotificationServer inside Quickshell (no external daemon needed in DriftWM).
// Caps history at 30 items and simultaneous popup toasts at 3 to stay lightweight.
Singleton {
    id: root

    property var history: []
    property var activePopups: []
    property bool dnd: Settings.dndEnabled
    readonly property int maxHistory: 30
    readonly property int maxPopups: 3

    readonly property int unreadCount: history.length

    onDndChanged: {
        if (Settings.dndEnabled !== dnd) {
            Settings.dndEnabled = dnd;
            Settings.save();
        }
    }

    function toggleDnd(): void {
        dnd = !dnd;
        if (dnd) {
            activePopups = [];
        }
    }

    function dismissPopup(uid: int): void {
        activePopups = activePopups.filter(n => n.uid !== uid);
    }

    function dismissHistory(uid: int): void {
        const target = history.find(n => n.uid === uid);
        if (target && target.ref) {
            try { target.ref.dismiss(); } catch (e) {}
        }
        history = history.filter(n => n.uid !== uid);
        dismissPopup(uid);
    }

    function clearAll(): void {
        for (let i = 0; i < history.length; i++) {
            const ref = history[i].ref;
            if (ref) {
                try { ref.dismiss(); } catch (e) {}
            }
        }
        history = [];
        activePopups = [];
    }

    property int _nextUid: 1

    NotificationServer {
        id: server
        keepOnReload: false
        bodySupported: true
        bodyMarkupSupported: false
        actionsSupported: false
        imageSupported: true

        onNotification: notif => {
            notif.tracked = true;
            const uid = root._nextUid++;
            const entry = {
                uid: uid,
                appName: notif.appName || "System",
                appIcon: notif.appIcon || "",
                summary: notif.summary || "Notification",
                body: notif.body || "",
                urgency: notif.urgency,
                time: Qt.formatTime(new Date(), "hh:mm"),
                ref: notif
            };

            const nextHist = [entry].concat(root.history).slice(0, root.maxHistory);
            root.history = nextHist;

            if (!root.dnd) {
                const nextPop = [entry].concat(root.activePopups).slice(0, root.maxPopups);
                root.activePopups = nextPop;
            }
        }
    }
}
