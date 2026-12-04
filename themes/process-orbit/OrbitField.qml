import QtQuick
import QtQuick.Controls
import "OrbitGeometry.js" as Geometry

Item {
    id: field
    property bool animating: false
    property double panelTickDeadline: 0
    property int displayedAngle: 0
    property double nextAngleUpdate: 0
    property int quality: 1
    property var workloads: []
    property var cpu: null
    function familyLoad(index) { var row=workloads[index]; return row && typeof row.cpu==='number' ? Math.max(0,Math.min(1,row.cpu/100)) : 0 }
    function familyAngle(index) { var row=workloads[index];return 1.62+index*1.72+(row ? row.pid%83*.002:0) }

    property real phase: .8
    property bool shaderFailed: false
    readonly property bool gpuRendering: !shaderFailed && gpuAvailable
    readonly property bool gpuAvailable: GraphicsInfo.api === GraphicsInfo.OpenGL ||
                                         GraphicsInfo.api === GraphicsInfo.Vulkan ||
                                         GraphicsInfo.api === GraphicsInfo.Metal ||
                                         GraphicsInfo.api === GraphicsInfo.Direct3D11 ||
                                         GraphicsInfo.api === GraphicsInfo.Direct3D12
    property double lastTick: 0
    property int paintedFrames: 0
    readonly property var camera: Geometry.camera(phase, width, height)
    signal chosen(var workload)
    signal frameTick(double now)

    Timer {
        objectName: "orbitMotionTimer"
        interval: field.gpuRendering ? (field.quality === 2 ? 17 : 50)
                                         : (field.quality === 2 ? 42 : 83)
        repeat: true
        running: field.animating
        onRunningChanged: field.lastTick = running ? Date.now() : 0
        onTriggered: {
            var now = Date.now()
            field.phase += Math.min(.15, Math.max(0, (now - field.lastTick) / 1000))
            field.lastTick = now
            if (now >= field.nextAngleUpdate) {
                field.displayedAngle = Math.round((field.phase * .49 * 180 / Math.PI) % 360)
                field.nextAngleUpdate = now + 125
            }
            if (field.gpuRendering) {
                field.paintedFrames++
                if (field.panelTickDeadline > 0 && now >= field.panelTickDeadline)
                    field.frameTick(now)
            }
        }
    }

    Canvas {
        anchors.centerIn: parent
        width: 180
        height: 180
        scale: Math.min(field.width * .45, field.height * .455) / 90
        transform: Scale { origin.x: 90; origin.y: 90; xScale: .89 }
        onPaint: {
            var ctx = getContext("2d")
            ctx.reset()
            var glow = ctx.createRadialGradient(90, 90, 5, 90, 90, 90)
            glow.addColorStop(0, "#070c13")
            glow.addColorStop(.37, "#0d1725")
            glow.addColorStop(.72, "#152336")
            glow.addColorStop(1, "transparent")
            ctx.fillStyle = glow
            ctx.fillRect(0, 0, width, height)
        }
    }

    Loader {
        anchors.fill: parent
        sourceComponent: field.gpuRendering ? shaderRenderer : softwareRenderer
    }

    Component {
        id: shaderRenderer
        OrbitGpu {
            anchors.fill: parent
            phase: field.phase
            onStatusChanged: {
                if (status === ShaderEffect.Error) {
                    console.warn("Process Orbit shader failed. Using Canvas.", log)
                    field.shaderFailed = true
                }
            }
            readonly property vector4d familyLoads: Qt.vector4d(field.familyLoad(0),field.familyLoad(1),field.familyLoad(2),0)
            readonly property vector4d familyAngles: Qt.vector4d(field.familyAngle(0),field.familyAngle(1),field.familyAngle(2),0)
            load: typeof field.cpu === "number" ? Math.min(1, Math.max(0, field.cpu / 100)) : 0
        }
    }

    Component {
        id: softwareRenderer
        Item {
            Canvas {
                id: canvas
                objectName: "orbitCanvas"
                anchors.centerIn: parent
                // Render to a bounded pixel budget, with Qt scaling the result to the panel.
                readonly property real density: Math.min(field.quality === 2 ? .57 : .45,
                                                          420 / Math.max(1, field.height),
                                                          620 / Math.max(1, field.width))
                width: Math.ceil(field.width * density)
                height: Math.ceil(field.height * density)
                scale: 1 / density
                renderStrategy: Canvas.Threaded
                property var mesh: Geometry.makeGeometry(118, 410)
                onAvailableChanged: if (available) requestPaint()
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                onPaint: {
                    var ctx = getContext("2d")
                    ctx.reset()
                    Geometry.draw(ctx, mesh, Geometry.camera(field.phase, width, height), field.phase, field.cpu)
                }
                onPainted: field.paintedFrames++
                Connections {
                    target: field
                    function onCameraChanged() { canvas.requestPaint() }
                    function onCpuChanged() { if (field.animating) canvas.requestPaint() }
                }
            }
        }
    }

    Repeater {
        model: 3
        delegate: Button {
            id: marker
            required property int index
            readonly property var workload: field.workloads[index] || null
            readonly property point position: visible ? Geometry.marker(field.camera, field.phase, index, workload.pid) : Qt.point(0, 0)
            visible: !!workload && workload.cpu > 0
            objectName: "orbitMarker" + index
            x: position.x - width / 2
            y: position.y - height / 2
            width: 25
            height: 25
            hoverEnabled: true
            Accessible.name: workload ? workload.name + " · " + workload.cpu.toFixed(1) + "% CPU" : ""
            onClicked: field.chosen(workload)
            ToolTip.visible: hovered || activeFocus
            ToolTip.text: Accessible.name + (workload ? " · machine capacity · PID " + workload.pid + " · start " + workload.started : "")
            contentItem: Item {
                Text {
                    visible: marker.hovered || marker.activeFocus
                    x: 22; y: -8
                    text: marker.Accessible.name
                    color: "#ffe4b8";font.pixelSize:12;font.family:"monospace"
                }
            }
            background: Rectangle {
                anchors.centerIn: parent
                width: (marker.hovered || marker.activeFocus ? 16 : 10) + 12*Math.sqrt(field.familyLoad(marker.index))
                height: width
                radius: width / 2
                border.color: "#ffd183"
                color: "#754d20"
                Rectangle {
                    anchors.centerIn: parent
                    width: 3
                    height: 3
                    radius: 2
                    color: "#fff0c2"
                }
            }
        }
    }
}
