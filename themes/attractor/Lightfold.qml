import QtQuick

ShaderEffect {
    id:fold
    objectName:"lightfoldShader"
    required property real phase
    required property vector4d readings
    required property vector4d known
    readonly property vector2d fieldSize:Qt.vector2d(width,height)
    readonly property vector4d geometrySpec:Qt.vector4d(64,96,68,6528)
    mesh:GridMesh { resolution:Qt.size(1,fold.geometrySpec.w*4-1) }
    vertexShader:"lightfold.vert.qsb"
    fragmentShader:"lightfold.frag.qsb"
}
