pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

Singleton {
    id: root

    // Bind active default sink & source via native PipeWire (zero polling subprocesses!)
    PwObjectTracker {
        objects: [Pipewire.defaultAudioSink, Pipewire.defaultAudioSource]
    }

    readonly property PwNode sink: Pipewire.defaultAudioSink
    readonly property PwNode source: Pipewire.defaultAudioSource

    readonly property bool available: sink !== null
    readonly property real volume: sink?.audio?.volume ?? 0.0
    readonly property int volumePercent: Math.round(volume * 100)
    readonly property bool muted: sink?.audio?.muted ?? false
    readonly property string sinkName: sink?.description ?? sink?.name ?? "No Output"

    readonly property real sourceVolume: source?.audio?.volume ?? 0.0
    readonly property int sourceVolumePercent: Math.round(sourceVolume * 100)
    readonly property bool sourceMuted: source?.audio?.muted ?? false
    readonly property string sourceName: source?.description ?? source?.name ?? "No Input"

    readonly property string iconName: {
        if (!available || muted || volumePercent === 0) return "󰝟";
        if (volumePercent < 35) return "󰕿";
        if (volumePercent < 70) return "󰖀";
        return "󰕾";
    }

    readonly property string micIconName: sourceMuted ? "󰍭" : "󰍬"

    function setVolume(nextVal: real): void {
        if (!sink?.audio) return;
        const clamped = Math.max(0.0, Math.min(1.5, nextVal));
        sink.audio.volume = clamped;
        if (muted && clamped > 0.0) {
            sink.audio.muted = false;
        }
    }

    function stepVolume(delta: real): void {
        setVolume(volume + delta);
    }

    function toggleMute(): void {
        if (!sink?.audio) return;
        sink.audio.muted = !sink.audio.muted;
    }

    function setSourceVolume(nextVal: real): void {
        if (!source?.audio) return;
        source.audio.volume = Math.max(0.0, Math.min(1.5, nextVal));
    }

    function toggleSourceMute(): void {
        if (!source?.audio) return;
        source.audio.muted = !source.audio.muted;
    }
}
