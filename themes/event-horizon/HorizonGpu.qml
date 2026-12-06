import QtQuick
ShaderEffect {
    objectName:"horizonShader"
    required property var source
    required property real phase
    required property vector4d layoutSpec
    required property vector4d activity
    readonly property vector2d fieldSize:Qt.vector2d(width,height)
    property bool tracks:true
    readonly property int segments:tracks ? 5088 : 2784
    readonly property vector4d geometrySpec:Qt.vector4d(tracks ? 53 : 29,96,segments,0)
    mesh:GridMesh { resolution:Qt.size(1,segments*4-1) }
    vertexShader:"horizon.vert.qsb"
    fragmentShader:"horizon.frag.qsb"
}
