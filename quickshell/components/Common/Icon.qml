import QtQuick
import "../../config"

Text {
    id: root

    property string glyph: ""
    property int size: 14
    property color iconColor: Theme.textPrimary

    text: glyph
    color: iconColor
    font.family: Theme.fontIcon
    font.pixelSize: size
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
    renderType: Text.NativeRendering
}
