import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Pam
import "../../config"
import "../../services"
import "../Common"

// Native Wayland session lock using ext-session-lock-v1 + real system PAM.
// Single shared PamContext across all outputs. Never uses fake auth or custom password storage.
WlSessionLock {
    id: sessionLock

    property bool active: false
    property string statusText: ""
    property bool authFailed: false
    property int clearTick: 0

    locked: active

    function startPam(): void {
        if (!sessionLock.locked) return;
        const ok = pam.start();
        if (!ok) {
            sessionLock.authFailed = true;
            sessionLock.statusText = "PAM failed to start — use eclyra-lock --fallback";
        }
    }

    onLockedChanged: {
        TimeService.fastTick = locked;
        if (locked) {
            authFailed = false;
            statusText = "";
            clearTick++;
            startPam();
        } else if (pam.active) {
            pam.abort();
        }
    }

    PamContext {
        id: pam
        config: "login"

        onCompleted: result => {
            if (result === PamResult.Success) {
                sessionLock.authFailed = false;
                sessionLock.statusText = "";
                sessionLock.active = false;
            } else {
                sessionLock.authFailed = true;
                sessionLock.statusText = (result === PamResult.MaxTries)
                    ? "Too many attempts — try again"
                    : "Authentication failed — try again";
                sessionLock.clearTick++;
                if (sessionLock.locked) {
                    sessionLock.startPam();
                }
            }
        }

        onError: err => {
            sessionLock.authFailed = true;
            sessionLock.statusText = "PAM error: " + PamError.toString(err);
            sessionLock.clearTick++;
        }
    }

    surface: Component {
        WlSessionLockSurface {
            id: lockSurface
            color: Theme.background

            Component.onCompleted: pwField.forceActiveFocus()

            Connections {
                target: sessionLock
                function onClearTickChanged() {
                    pwField.text = "";
                    pwField.forceActiveFocus();
                }
            }

            // Wallpaper background (uses saved wallpaper if available)
            Image {
                anchors.fill: parent
                source: Theme.wallpaperPath.length > 0 ? ("file://" + Theme.wallpaperPath) : ""
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                visible: Theme.wallpaperPath.length > 0 && status === Image.Ready
            }

            // Translucent cosmic scrim for crisp clock/input readability
            Rectangle {
                anchors.fill: parent
                color: Theme.withAlpha(Theme.background, Theme.isDark ? 0.62 : 0.48)
            }

            // Tap anywhere to restore keyboard focus to password input
            MouseArea {
                anchors.fill: parent
                onClicked: pwField.forceActiveFocus()
            }

            Column {
                anchors.centerIn: parent
                spacing: 16
                width: 320

                // Large clean clock
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: TimeService.timeText
                    color: Theme.textPrimary
                    font.family: Theme.fontDisplay
                    font.pixelSize: Theme.fontClock
                    font.weight: Font.Bold
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: TimeService.dateFull
                    color: Theme.textSecondary
                    font.family: Theme.fontBody
                    font.pixelSize: Theme.fontMd
                }

                Item { width: 1; height: 6 }

                // Auth Card
                Surface {
                    width: parent.width
                    height: authCol.implicitHeight + 32
                    elevated: true
                    activeOutline: !sessionLock.authFailed
                    rimColor: sessionLock.authFailed ? Theme.error : Theme.borderStrong

                    Column {
                        id: authCol
                        anchors.fill: parent
                        anchors.margins: 16
                        spacing: 10

                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: 8

                            Icon {
                                glyph: "󰀄"
                                size: 16
                                iconColor: Theme.primary
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: Quickshell.env("USER") || "user"
                                color: Theme.textPrimary
                                font.family: Theme.fontDisplay
                                font.pixelSize: Theme.fontLg
                                font.weight: Font.DemiBold
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        Rectangle {
                            width: parent.width
                            height: 38
                            radius: Theme.radiusMd
                            color: Theme.surfaceSoft
                            border.width: 1
                            border.color: pwField.activeFocus ? Theme.borderStrong : Theme.border

                            TextInput {
                                id: pwField
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 12
                                verticalAlignment: TextInput.AlignVCenter
                                horizontalAlignment: TextInput.AlignHCenter
                                echoMode: pam.responseVisible ? TextInput.Normal : TextInput.Password
                                enabled: pam.responseRequired
                                focus: true
                                color: Theme.textPrimary
                                font.family: Theme.fontBody
                                font.pixelSize: Theme.fontMd
                                clip: true

                                onAccepted: {
                                    if (pam.responseRequired && text.length > 0) {
                                        sessionLock.authFailed = false;
                                        sessionLock.statusText = "Verifying…";
                                        pam.respond(text);
                                        text = "";
                                    }
                                }

                                Text {
                                    visible: pwField.text.length === 0
                                    anchors.centerIn: parent
                                    text: pam.responseRequired ? "Enter password" : "Waiting for PAM…"
                                    color: Theme.textSecondary
                                    font.family: Theme.fontBody
                                    font.pixelSize: Theme.fontSm
                                }
                            }
                        }

                        Text {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            visible: sessionLock.statusText.length > 0 || pam.message.length > 0
                            text: sessionLock.statusText.length > 0 ? sessionLock.statusText : pam.message
                            color: (sessionLock.authFailed || pam.messageIsError) ? Theme.error : Theme.textSecondary
                            font.family: Theme.fontBody
                            font.pixelSize: Theme.fontXs
                            wrapMode: Text.WordWrap
                        }

                        Text {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            visible: DriftService.capsLock
                            text: "󰪛 Caps Lock is on"
                            color: Theme.warning
                            font.family: Theme.fontBody
                            font.pixelSize: Theme.fontXs
                        }
                    }
                }
            }
        }
    }
}
