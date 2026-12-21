pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Mpris

// Native MPRIS integration — zero playerctl subprocess polling.
// Progress bar timers live inside MediaCard (active ONLY while popup is open & playing).
Singleton {
    id: root

    property int selectedIndex: 0

    readonly property var players: Mpris.players.values || []
    readonly property int playerCount: players.length
    readonly property bool hasPlayer: playerCount > 0

    readonly property MprisPlayer activePlayer: {
        if (playerCount === 0) return null;
        if (selectedIndex >= 0 && selectedIndex < playerCount) {
            return players[selectedIndex];
        }
        // Prefer currently playing player if index went stale
        for (let i = 0; i < playerCount; i++) {
            if (players[i] && players[i].playbackState === MprisPlaybackState.Playing) {
                return players[i];
            }
        }
        return players[0];
    }

    readonly property bool playing: activePlayer ? (activePlayer.playbackState === MprisPlaybackState.Playing) : false
    readonly property string title: activePlayer?.trackTitle || ""
    readonly property string artist: activePlayer?.trackArtist || ""
    readonly property string album: activePlayer?.trackAlbum || ""
    readonly property string artUrl: activePlayer?.trackArtUrl || ""
    readonly property string playerIdentity: activePlayer?.identity || ""
    readonly property real length: activePlayer?.length ?? 0
    readonly property bool positionSupported: activePlayer?.positionSupported ?? false
    readonly property bool canSeek: activePlayer?.canSeek ?? false
    readonly property bool canGoNext: activePlayer?.canGoNext ?? false
    readonly property bool canGoPrevious: activePlayer?.canGoPrevious ?? false
    readonly property bool canTogglePlaying: activePlayer?.canTogglePlaying ?? false

    function nextPlayer(): void {
        if (playerCount <= 1) return;
        selectedIndex = (selectedIndex + 1) % playerCount;
    }

    function selectPlayer(index: int): void {
        if (index >= 0 && index < playerCount) {
            selectedIndex = index;
        }
    }

    function togglePlay(): void {
        if (!activePlayer) return;
        if (activePlayer.canTogglePlaying) {
            activePlayer.togglePlaying();
        } else if (playing && activePlayer.canPause) {
            activePlayer.pause();
        } else if (!playing && activePlayer.canPlay) {
            activePlayer.play();
        }
    }

    function next(): void {
        if (activePlayer && activePlayer.canGoNext) activePlayer.next();
    }

    function previous(): void {
        if (activePlayer && activePlayer.canGoPrevious) activePlayer.previous();
    }

    function seekTo(seconds: real): void {
        if (!activePlayer || !activePlayer.canSeek || !activePlayer.positionSupported) return;
        activePlayer.position = Math.max(0, Math.min(length, seconds));
    }

    function formatTime(sec: real): string {
        const s = Math.max(0, Math.floor(sec || 0));
        const m = Math.floor(s / 60);
        const rem = s % 60;
        return m + ":" + (rem < 10 ? "0" + rem : rem);
    }

    onPlayerCountChanged: {
        if (selectedIndex >= playerCount) {
            selectedIndex = 0;
        }
    }
}
