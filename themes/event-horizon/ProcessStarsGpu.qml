import QtQuick
ShaderEffect {
    objectName:"processStarsShader"
    required property var source
    required property real phase
    required property vector4d pinSpec
    required property vector2d pinCopies
    required property real selectedSlot
    readonly property vector2d fieldSize:Qt.vector2d(width,height)
    mesh:GridMesh { resolution:Qt.size(1,64*4-1) }
    vertexShader:"stars.vert.qsb"
    fragmentShader:"stars.frag.qsb"
}
