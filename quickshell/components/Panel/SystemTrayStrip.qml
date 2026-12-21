import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import "../../config"

Row {
    id: root

    property var anchorWindow: null
    spacing: 4

    Repeater {
        model: SystemTray.items

        delegate: Rectangle {
            id: trayDelegate
            required property SystemTrayItem modelData

            width: 22
            height: 22
            radius: Theme.radiusSm
            color: trayMouse.containsMouse ? Theme.hover : "transparent"
            anchors.verticalCenter: parent.verticalCenter

            Image {
                anchors.centerIn: parent
                width: 15
                height: 15
                source: trayDelegate.modelData.icon
                sourceSize.width: 30
                sourceSize.height: 30
                smooth: true
                asynchronous: true
            }

            QsMenuAnchor {
                id: menuAnchor
                menu: trayDelegate.modelData.menu
                anchor.window: root.anchorWindow
                anchor.item: trayDelegate
                anchor.edges: Edges.Bottom
                anchor.gravity: Edges.Bottom
            }

            MouseArea {
                id: trayMouse
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                cursorShape: Qt.PointingHandCursor
                onClicked: event => {
                    if (event.button === Qt.RightButton) {
                        if (trayDelegate.modelData.hasMenu) {
                            menuAnchor.open();
                        } else {
                            trayDelegate.modelData.secondaryActivate();
                        }
                    } else if (event.button === Qt.MiddleButton) {
                        trayDelegate.modelData.secondaryActivate();
                    } else {
                        if (trayDelegate.modelData.onlyMenu && trayDelegate.modelData.hasMenu) {
                            menuAnchor.open();
                        } else {
                            trayDelegate.modelData.activate();
                        }
                    }
                }
            }
        }
    }
}
