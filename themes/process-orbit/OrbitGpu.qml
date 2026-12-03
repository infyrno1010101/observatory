import QtQuick

ShaderEffect {
    id: ring
    objectName: "orbitShader"
    required property real phase
    required property real load
    readonly property vector2d fieldSize: Qt.vector2d(width, height)
    readonly property int strands: 184
    readonly property int steps: 36
    readonly property int spokes: 540
    readonly property int segmentCount: strands * steps + spokes * 3
    readonly property vector4d geometrySpec: Qt.vector4d(strands, steps, spokes, segmentCount)
    mesh: GridMesh { resolution: Qt.size(1, ring.segmentCount * 2 - 1) }
    vertexShader: "orbit.vert.qsb"
    fragmentShader: "orbit.frag.qsb"
}
