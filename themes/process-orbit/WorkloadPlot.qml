import QtQuick
import QtQuick.Controls

Item {
    id: plot
    property string mode: "radial"
    property var rows: []
    property real arrival: 1
    property var previousTotal: null
    readonly property real visibleTotal: previousTotal > 0 && total > 0
        ? previousTotal + (total - previousTotal) * arrival : total
    property real total: 0
    property var tones: ["#f4b654", "#577a9a", "#8278bf", "#4f9a9b", "#4c647e", "#6386a2", "#bea886", "#667b91"]
    signal chosen(var row)
    readonly property int hovered: pointer.hovered ? hit(pointer.point.position.x, pointer.point.position.y) : -1

    function visibleCpu(row) {
        return typeof row.previousCpu === "number"
            ? row.previousCpu + (row.cpu - row.previousCpu) * arrival : row.cpu
    }

    function visibleShare(index, consumed) {
        return Math.max(0, Math.min(1 - consumed, visibleCpu(rows[index]) / visibleTotal))
    }

    function activeColor(index) {
        return index === hovered || (hovered < 0 && index === 0) ? "#ffc467" : tones[index]
    }

    function lane(index) { return 8 + (height - 24) / Math.max(1, rows.length) * (index + .5) }
    function slot() { return (width - 36) / Math.max(1, rows.length) }
    function hit(x, y) {
        if (!rows.length) return -1
        if (mode === "compare")
            return y >= 8 && y < height - 16 ? Math.floor((y - 8) * rows.length / (height - 24)) : -1
        if (mode === "rank")
            return x >= 24 && x < width - 12 ? Math.floor((x - 24) / slot()) : -1
        var dx = x - width / 2, dy = y - height / 2
        var r = Math.hypot(dx, dy), radius = Math.min(width, height) * .45
        if (!total || r < radius * .36 || r > radius) return -1
        var fraction = (Math.atan2(dy, dx) + 2.5 * Math.PI) % (2 * Math.PI) / (2 * Math.PI)
        var sum = 0
        for (var i = 0; i < rows.length; ++i) {
            sum += visibleShare(i, sum)
            if (fraction < sum) return i
        }
        return -1
    }

    onArrivalChanged: if (mode === "radial" && (total > 0 || arrival === 1)) canvas.requestPaint()
    onPreviousTotalChanged: if (mode === "radial") canvas.requestPaint()
    onRowsChanged: if (mode === "radial") canvas.requestPaint()
    onTotalChanged: if (mode === "radial") canvas.requestPaint()
    onHoveredChanged: if (mode === "radial") canvas.requestPaint()
    onWidthChanged: if (mode === "radial") canvas.requestPaint()
    onHeightChanged: if (mode === "radial") canvas.requestPaint()
    Canvas {
        id: canvas
        anchors.fill: parent
        visible: plot.mode === "radial"
        onPaint: {
            var ctx = getContext("2d")
            ctx.reset()
            ctx.font = "10px monospace"
            if (plot.mode === "radial") plot.drawRadial(ctx)
        }
    }

    component ChartLabel: Text {
        font.family: "monospace"
        font.pixelSize: 10
        color: "#a3b3c3"
        textFormat: Text.PlainText
        elide: Text.ElideRight
    }

    Item {
        id: compare
        anchors.fill: parent
        visible: plot.mode === "compare"
        readonly property real leftEdge: width * .37
        readonly property real rightEdge: width - 48
        readonly property real scaleMax: Math.max(1, ...plot.rows.map(row => Math.max(row.cpu, row.previousCpu || 0)))

        Repeater {
            model: compare.visible ? 5 : 0
            Rectangle {
                required property int index
                x: compare.leftEdge + (compare.rightEdge - compare.leftEdge) * index / 4
                y: 8
                width: 1
                height: Math.max(0, compare.height - 26)
                color: "#20303e"
            }
        }

        Repeater {
            model: compare.visible ? plot.rows.length : 0
            Item {
                id: laneItem
                required property int index
                readonly property var row: plot.rows[index]
                readonly property bool known: typeof row.previousCpu === "number"
                readonly property real priorX: compare.leftEdge + (compare.rightEdge - compare.leftEdge) * (known ? row.previousCpu : 0) / compare.scaleMax
                readonly property real currentX: compare.leftEdge + (compare.rightEdge - compare.leftEdge) * plot.visibleCpu(row) / compare.scaleMax
                readonly property color tint: plot.activeColor(index)
                width: compare.width
                y: plot.lane(index)

                ChartLabel {
                    x: 1
                    y: -height / 2
                    width: compare.leftEdge - 8
                    text: laneItem.row.name
                    color: laneItem.index === plot.hovered ? "#fff0c2" : "#a3b3c3"
                }
                Rectangle {
                    visible: laneItem.known
                    x: Math.min(laneItem.priorX, laneItem.currentX)
                    width: Math.abs(laneItem.currentX - laneItem.priorX)
                    height: 1
                    color: "#506274"
                }
                Rectangle {
                    visible: laneItem.known
                    x: laneItem.priorX - 3
                    y: -3
                    width: 6
                    height: 6
                    radius: 3
                    color: "transparent"
                    border.color: "#8196a9"
                }
                Rectangle {
                    visible: opacity > 0
                    x: laneItem.currentX - 6
                    y: -6
                    width: 12
                    height: 12
                    radius: 6
                    color: laneItem.tint
                    opacity: laneItem.known && laneItem.row.cpu !== laneItem.row.previousCpu ? .55 * (1 - plot.arrival) : 0
                }
                Rectangle {
                    x: laneItem.currentX - 3
                    y: -3
                    width: 6
                    height: 6
                    radius: 3
                    color: laneItem.tint
                }
                ChartLabel {
                    anchors.right: parent.right
                    y: -height / 2
                    text: laneItem.row.cpu.toFixed(1) + "%"
                    color: "#b7c9d7"
                }
            }
        }

        ChartLabel {
            x: compare.leftEdge
            anchors.bottom: parent.bottom
            text: plot.rows.length ? "0–" + compare.scaleMax.toFixed(1) + "% CPU" : "—"
            color: "#899eb0"
        }
    }

    function drawRadial(ctx) {
        var x = width / 2, y = height / 2
        var r = Math.min(width, height) * .45
        var angle = -Math.PI / 2
        ctx.beginPath()
        ctx.arc(x, y, r, 0, Math.PI * 2)
        ctx.lineWidth = 1
        ctx.strokeStyle = "#243447"
        ctx.stroke()
        ctx.beginPath()
        ctx.arc(x, y, r * .67, 0, Math.PI * 2)
        ctx.strokeStyle = "#202d3a"
        ctx.lineWidth = r * .62
        ctx.stroke()
        if (total > 0) {
            for (var i = 0; i < rows.length; ++i) {
                var sweep = Math.PI * 2 * visibleShare(i, (angle + Math.PI / 2) / (Math.PI * 2))
                if (sweep > .006) {
                    var gap = Math.min(.055, sweep / 4)
                    var outer = r * (i === hovered ? 1 : .94 - i * .038 + (i === 0 ? .06 * (1 - arrival) : 0))
                    ctx.beginPath()
                    ctx.arc(x, y, outer, angle + gap, angle + sweep - gap)
                    ctx.arc(x, y, r * .36, angle + sweep - gap, angle + gap, true)
                    ctx.closePath()
                    ctx.fillStyle = activeColor(i)
                    ctx.fill()
                }
                angle += sweep
            }
        }
        ctx.beginPath()
        ctx.arc(x, y, r * .36, 0, Math.PI * 2)
        ctx.lineWidth = 1
        ctx.strokeStyle = "#a87d46"
        ctx.stroke()
        ctx.fillStyle = "#ebc077"
        ctx.textAlign = "center"
        ctx.fillText(rows.length ? total.toFixed(1) + "%" : "—", x, y + 4)
        ctx.font="9px monospace";ctx.fillText("KNOWN RETAINED CPU",x,y+18)
    }

    Item {
        id: rank
        anchors.fill: parent
        visible: plot.mode === "rank"
        readonly property real barBase: height - 28
        readonly property real span: Math.max(0, barBase - 13)
        readonly property real cap: Math.max(1, ...plot.rows.map(row => Math.max(row.cpu, row.previousCpu || 0)))
        readonly property real step: plot.slot()
        readonly property var shares: {
            var sum = 0
            return plot.rows.map((row, index) => {
                if (plot.total > 0) sum += plot.visibleShare(index, sum)
                return sum
            })
        }
        Repeater {
            model: rank.visible ? 5 : 0
            Rectangle {
                required property int index
                x: 24
                y: rank.barBase - rank.span * index / 4
                width: Math.max(0, rank.width - 36)
                height: 1
                color: "#20303e"
            }
        }
        Repeater {
            model: rank.visible ? plot.rows.length : 0
            Item {
                id: column
                required property int index
                readonly property var row: plot.rows[index]
                readonly property real pointY: rank.barBase - rank.span * rank.shares[index]
                readonly property real previousY: index > 0 ? rank.barBase - rank.span * rank.shares[index - 1] : pointY
                x: 24 + index * rank.step
                width: rank.step
                height: rank.height

                Rectangle {
                    y: rank.barBase - height
                    width: Math.max(0, column.width - 3)
                    height: plot.visibleCpu(column.row) * rank.span / rank.cap
                    color: plot.activeColor(column.index)
                    Rectangle {
                        width: parent.width
                        height: Math.min(2, parent.height)
                        color: "#fff2c8"
                        opacity: typeof column.row.previousCpu === "number" && column.row.previousCpu !== column.row.cpu
                                 ? .8 * (1 - plot.arrival) : 0
                        visible: opacity > 0
                    }
                }
                ChartLabel {
                    width: Math.max(0, column.width - 3)
                    horizontalAlignment: Text.AlignHCenter
                    y: rank.barBase
                    text: column.index + 1
                }
                Rectangle {
                    visible: plot.total > 0 && column.index > 0
                    x: -column.width / 2
                    y: column.previousY
                    height: 1
                    width: Math.hypot(column.width, column.pointY - column.previousY)
                    transformOrigin: Item.Left
                    rotation: Math.atan2(column.pointY - column.previousY, column.width) * 180 / Math.PI
                    color: "#d7e4f1"
                }
                Rectangle {
                    visible: plot.total > 0
                    x: column.width / 2 - 1.5
                    y: column.pointY - 1.5
                    width: 3
                    height: 3
                    color: "#e3edf4"
                }
            }
        }
        ChartLabel {
            anchors.bottom: parent.bottom
            text: "0–" + rank.cap.toFixed(1) + "% CPU"
            color: "#899eb0"
        }
        ChartLabel {
            anchors.right: parent.right
            text: "100%"
            color: "#899eb0"
        }
    }

    HoverHandler { id: pointer }
    TapHandler { onTapped: (point) => { var i = plot.hit(point.position.x, point.position.y); if (i >= 0 && i < plot.rows.length) plot.chosen(plot.rows[i]) } }
    ToolTip.visible: hovered >= 0 && hovered < rows.length
    ToolTip.text: {
        if (hovered < 0 || hovered >= rows.length) return ""
        var row = rows[hovered]
        var reading = row.name + " · " + row.cpu.toFixed(1) + "% CPU"
        if (mode === "compare")
            return reading + " · prior " + (typeof row.previousCpu === "number" ? row.previousCpu.toFixed(1) + "%" : "—")
        if (mode === "radial" && total > 0)
            return reading + " · " + (100 * row.cpu / total).toFixed(1) + "% of retained CPU"
        if (mode === "rank" && total > 0) {
            var cumulative = rows.slice(0, hovered + 1).reduce((sum, entry) => sum + entry.cpu, 0)
            return reading + " · cumulative " + (100 * cumulative / total).toFixed(1) + "%"
        }
        return reading
    }
}
