import QtQuick
ShaderEffect {
    id:flow
    objectName:"workloadFlowShader"
    required property var source
    required property real phase
    required property vector4d layoutSpec
    readonly property vector2d fieldSize:Qt.vector2d(width,height)
    readonly property vector4d geometrySpec:Qt.vector4d(7,64,12,5376)
    mesh:GridMesh { resolution:Qt.size(1,flow.geometrySpec.w*4-1) }
    vertexShader:"workloads.vert.qsb"
    fragmentShader:"workloads.frag.qsb"
}
