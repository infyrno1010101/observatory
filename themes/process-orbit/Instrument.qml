import QtQuick
import QtQuick.Layouts

Rectangle {
    id: instrument
    default property alias content: body.data
    property string heading: ""
    property color ink: "#e1ebf3"
    color: "#090f17"
    border.color: "#263544"
    implicitHeight: body.implicitHeight + 37

    Text {
        x: 11
        y: 8
        width: parent.width - 22
        text: instrument.heading
        color: instrument.ink
        font.family: "monospace"
        font.pixelSize: 11
        font.bold: true
        font.letterSpacing: .6
        elide: Text.ElideRight
    }
    ColumnLayout {
        id: body
        anchors.fill: parent
        anchors.margins: 11
        anchors.topMargin: 26
        spacing: 7
    }
}
