import QtQuick
import QtQuick.Controls

Item {
    id: plot
    property var times: []
    property var labels: []
    property var traces: []
    property string style: "line"
    property bool gridVisible: false
    property real maximum: 100
    property string unit: "%"
    property real arrival: 1
    property int selected: -1
    signal inspected(int index)
    readonly property real inset: 2
    readonly property int newest: times.length - 1
    readonly property int hovered: pointer.hovered ? indexAt(pointer.point.position.x) : -1
    readonly property real barWidth: Math.max(1, Math.min(12, width / Math.max(times.length, 12) - 1))

    readonly property var sampleX: {
        var count = times.length
        if (count < 2) return [width - inset]
        var start = times[0]
        var span = times[count - 1] - start
        var extent = width - 2 * inset
        return times.map((time, index) => inset + extent * (span > 0 ? (time - start) / span : index / (count - 1)))
    }

    readonly property real maxGap: {
        var gaps=[]
        for(var i=1;i<times.length;i++) if(times[i]>times[i-1]) gaps.push(times[i]-times[i-1])
        gaps.sort((a,b)=>a-b)
        return gaps.length ? Math.min(5, Math.max(1,gaps[Math.floor((gaps.length-1)/2)]))*2.5 : 3.75
    }
    function xFor(index) {
        return sampleX[index] ?? width - inset
    }

    function yFor(value) {
        return inset + (height - 2 * inset) * (1 - Math.max(0, Math.min(plot.maximum, value)) / plot.maximum)
    }

    function indexAt(x) {
        var count = times.length
        if (!count || !isFinite(x)) return -1
        var positions = sampleX
        // During initial layout the extent can be zero or reversed.
        if (width <= 2 * inset) {
            var best = -1, distance = Infinity
            for (var i = 0; i < count; ++i) {
                var delta = Math.abs(positions[i] - x)
                if (delta < distance) { best = i; distance = delta }
            }
            return best
        }
        // Live and validated replay timestamps are ordered. Avoid rescanning
        // the whole retained window for every high-rate pointer move.
        var low = 0, high = count
        while (low < high) {
            var middle = (low + high) >>> 1
            if (positions[middle] < x) low = middle + 1
            else high = middle
        }
        var nearest = low === 0 ? 0 : low === count ? count - 1
            : x - positions[low - 1] <= positions[low] - x ? low - 1 : low
        // Preserve the earliest equal distance, including subtraction rounded
        // to the same value across a very large timestamp gap.
        var distance = Math.abs(positions[nearest] - x)
        if (nearest > 0 && Math.abs(positions[nearest - 1] - x) === distance) {
            low = 0; high = nearest
            while (low < high) {
                var middle = (low + high) >>> 1
                if (Math.abs(positions[middle] - x) > distance) low = middle + 1
                else high = middle
            }
            nearest = low
        }
        return nearest
    }

    onStyleChanged: history.requestPaint()
    onTimesChanged: history.requestPaint()
    onTracesChanged: history.requestPaint()

    Canvas {
        id: history
        anchors.fill: parent
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            var ctx = getContext("2d")
            ctx.reset()
            ctx.strokeStyle = "#20303e"
            ctx.lineWidth = 1
            ctx.beginPath()
            for (var grid = 0; plot.gridVisible && grid <= 4; ++grid) {
                var y = plot.yFor(grid * plot.maximum / 4)
                ctx.moveTo(0, y)
                ctx.lineTo(width, y)
            }
            ctx.stroke()
            // Keep the retained trace cached while scene items animate the newest sample.
            var traces = plot.traces
            var positions = plot.sampleX
            var last = plot.newest
            var inset = plot.inset
            var usableHeight = height - 2 * inset
            var bars = plot.style === "bars"
            var step = plot.style === "step"
            var barWidth = plot.barWidth
            for (var t = 0; t < traces.length; ++t) {
                var trace = traces[t]
                var values = trace.values
                var connected = false
                var lastY = 0
                ctx.strokeStyle = trace.color
                ctx.fillStyle = trace.color
                ctx.beginPath()
                for (var i = 0; i < last; ++i) {
                    if(i>0 && plot.times[i]-plot.times[i-1]>plot.maxGap) connected=false
                    var value = values[i]
                    if (typeof value !== "number") {
                        connected = false
                        continue
                    }
                    var px = positions[i]
                    var py = inset + usableHeight * (1 - Math.max(0, Math.min(plot.maximum, value)) / plot.maximum)
                    if (bars) {
                        ctx.fillRect(px - barWidth, py, barWidth, Math.max(1, height - inset - py))
                    } else if (connected) {
                        if (step) ctx.lineTo(px, lastY)
                        ctx.lineTo(px, py)
                    } else {
                        ctx.moveTo(px, py)
                        ctx.fillRect(px - 1, py - 1, 2, 2)
                    }
                    lastY = py
                    connected = true
                }
                ctx.stroke()
            }
        }
    }

    component Segment: Rectangle {
        required property real startX
        required property real startY
        required property real endX
        required property real endY
        x: startX
        y: startY - .5
        width: Math.hypot(endX - startX, endY - startY)
        height: 1
        transformOrigin: Item.Left
        rotation: Math.atan2(endY - startY, endX - startX) * 180 / Math.PI
    }

    Repeater {
        model: plot.traces.length
        Item {
            id: endpoint
            required property int index
            readonly property var trace: plot.traces[index]
            readonly property var current: trace.values[plot.newest]
            readonly property var prior: trace.values[plot.newest - 1]
            readonly property bool linked: plot.newest > 0 && typeof prior === "number" && plot.times[plot.newest]-plot.times[plot.newest-1]<=plot.maxGap
            readonly property bool bars: plot.style === "bars"
            readonly property real fromX: plot.xFor(Math.max(0, plot.newest - 1))
            readonly property real fromY: linked ? plot.yFor(prior) : atY
            readonly property real targetX: plot.xFor(Math.max(0, plot.newest))
            readonly property real atX: linked && !bars ? fromX + (targetX - fromX) * plot.arrival : targetX
            readonly property real atY: typeof current === "number"
                ? plot.yFor(linked ? prior + (current - prior) * plot.arrival : current) : 0
            anchors.fill: parent
            visible: plot.newest >= 0 && typeof current === "number"

            Segment {
                visible: endpoint.linked && !endpoint.bars
                startX: endpoint.fromX
                startY: endpoint.fromY
                endX: endpoint.atX
                endY: plot.style === "step" ? endpoint.fromY : endpoint.atY
                color: endpoint.trace.color
            }
            Segment {
                visible: endpoint.linked && plot.style === "step"
                startX: endpoint.atX
                endX: endpoint.atX
                startY: endpoint.fromY
                endY: endpoint.atY
                color: endpoint.trace.color
            }
            Rectangle {
                visible: endpoint.bars || !endpoint.linked
                x: endpoint.atX - (endpoint.bars ? width : 1)
                y: endpoint.atY - (endpoint.bars ? 0 : 1)
                width: endpoint.bars ? plot.barWidth : 2
                height: endpoint.bars ? Math.max(1, plot.height - plot.inset - y) : 2
                color: endpoint.trace.color
            }
            Rectangle {
                x: endpoint.atX - 3
                y: endpoint.atY - 3
                width: 6
                height: 6
                radius: 3
                color: endpoint.trace.color
                opacity: (1 - plot.arrival) * .72
                visible: opacity > 0
            }
        }
    }

    Rectangle {
        readonly property int cursor: plot.hovered >= 0 ? plot.hovered : plot.selected
        visible: cursor >= 0 && cursor < plot.times.length
        x: visible ? plot.xFor(cursor) : 0
        width: 1
        height: plot.height
        color: "#8198ad"
    }

    HoverHandler { id: pointer }
    TapHandler { onTapped: (point) => { var i = plot.indexAt(point.position.x); if (i >= 0) plot.inspected(i) } }
    ToolTip.visible: hovered >= 0
    ToolTip.text: hovered < 0 ? "" : (labels[hovered] || "") + "  " + traces.map(trace => {
        var value = trace.values[hovered]
        return trace.name + " " + (typeof value === "number" ? value.toFixed(1) + plot.unit : "—")
    }).join("   ")
}
