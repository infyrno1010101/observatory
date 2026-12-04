import QtQuick
import QtQuick.Window
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: orbit
    required property var host
    readonly property bool gpuField: field.gpuRendering
    readonly property string layoutIdentity: "process-orbit"
    readonly property var s: typeof monitor.orbitState === "undefined" ? monitor.uiState : monitor.orbitState
    readonly property var workloads: s.orbitWorkloads || ({total: 0, count: 0, rows: []})
    readonly property var times: s.sampleTimes || []
    readonly property var gpu: s.gpu || ({})
    readonly property var thermal: s.thermalRecord || ({})
    readonly property var cores: s.cores || []
    readonly property real fieldBottom: fieldPanel.y + fieldPanel.height
    readonly property int quality: typeof host.atlasQuality === "number" ? host.atlasQuality : 1
    readonly property color cyan: "#71decf"
    readonly property color gold: "#f4b654"
    readonly property color violet: "#b8aafb"
    readonly property bool canAnimate: visible && host.visible && host.visibility !== Window.Minimized &&
                                      !host.settingsOpen && !monitor.freshness.stale && host.motionEnabled && quality > 0 && !s.held && !s.replaying

    readonly property double latestTime: times.length ? times[times.length - 1] : -1
    property double previousTime: -1
    property real arrival: 1
    property double nextArrivalTick: 0

    function panelInView(panel) {
        var top = panel.y + deck.y - page.contentY
        return top < page.height && top + panel.height > 0
    }

    onLatestTimeChanged: {
        var contiguous = times.length > 1 && times[times.length - 2] === previousTime
        previousTime = latestTime
        if (canAnimate && contiguous) {
            arrival = 0
            nextArrivalTick = Date.now() + arrivalTimer.interval
            if (!field.animating || !field.gpuRendering) arrivalTimer.restart()
        } else {
            arrivalTimer.stop()
            arrival = 1
        }
    }
    onCanAnimateChanged: {
        if (!canAnimate) {
            arrivalTimer.stop()
            arrival = 1
        }
    }

    function advanceArrival(now) {
        if (arrival === 1 || now < nextArrivalTick) return
        nextArrivalTick = now + arrivalTimer.interval
        arrival = Math.min(1, Math.round(arrival * 3 + 1) / 3)
        if (arrival === 1) arrivalTimer.stop()
    }

    Timer {
        id: arrivalTimer
        objectName: "orbitArrivalTimer"
        interval: 90
        repeat: true
        onTriggered: orbit.advanceArrival(Date.now())
    }

    readonly property real easedArrival: arrival * arrival * (3 - 2 * arrival)
    function mixReading(prior, current, progress) {
        return typeof prior === "number" && typeof current === "number"
               ? prior + (current - prior) * progress : current
    }

    readonly property int viewMode: host.viewMode
    readonly property int sortMode: host.sortMode
    onViewModeChanged: monitor.setView(viewMode)
    onSortModeChanged: monitor.setSort(sortMode)

    function reading(value) { return typeof value === "number" ? value.toFixed(1) + "%" : "—" }
    function choose(row) {
        monitor.select(row.pid, row.started, "family")
        scrollToInspector()
    }
    function reveal(item) {
        Qt.callLater(function() {
            if (item) page.contentY = Math.max(0, Math.min(item.mapToItem(deck, 0, 0).y - 10,
                                                           page.contentHeight - page.height))
        })
    }
    function scrollToTop() { page.contentY = 0 }
    function scrollToChart() { reveal(timeline) }
    function scrollToWorkloads() { reveal(workloadList) }
    function scrollToInspector() {
        if (s.selection) reveal(inspector)
        else scrollToWorkloads()
    }

    readonly property bool spaceAvailable: !host.settingsOpen && !monitor.freshness.stale && !scrub.activeFocus &&
                                         !filter.activeFocus && !viewPicker.activeFocus && !viewPicker.popup.visible && !themePicker.activeFocus && !themePicker.popup.visible
    Shortcut {
        sequence: "Space"
        context: Qt.ApplicationShortcut
        enabled: orbit.spaceAvailable
        autoRepeat: false
        onActivated: monitor.toggleHold()
    }
    Shortcut { sequence: "Left"; enabled: !host.settingsOpen && !scrub.activeFocus && !filter.activeFocus && !viewPicker.activeFocus && !viewPicker.popup.visible && !themePicker.activeFocus && !themePicker.popup.visible; onActivated: monitor.step(-1) }
    Shortcut { sequence: "Right"; enabled: !host.settingsOpen && !scrub.activeFocus && !filter.activeFocus && !viewPicker.activeFocus && !viewPicker.popup.visible && !themePicker.activeFocus && !themePicker.popup.visible; onActivated: monitor.step(1) }
    Shortcut { sequence: "Ctrl+S"; enabled: !host.settingsOpen; onActivated: monitor.saveWindow() }
    Shortcut { sequence: "Ctrl+F"; enabled: !host.settingsOpen; onActivated: { scrollToWorkloads(); filter.forceActiveFocus() } }
    Shortcut { sequence: "Ctrl+D"; enabled: !host.settingsOpen; onActivated: host.compact = !host.compact }

    component Readout: Text {
        color: "#abbccc"
        textFormat: Text.PlainText
        font.family: "monospace"
        font.pixelSize: 11
        elide: Text.ElideRight
    }

    component Key: Button {
        id: key
        property color tone: orbit.cyan
        hoverEnabled: true
        padding: 5
        leftPadding: 8
        rightPadding: 8
        contentItem: Readout {
            text: key.text
            color: key.enabled ? key.tone : "#718395"
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
        background: Rectangle {
            color: key.down ? "#243446" : key.hovered ? "#192633" : Qt.rgba(key.tone.r, key.tone.g, key.tone.b, .10)
            border.color: key.activeFocus ? key.tone : Qt.rgba(key.tone.r, key.tone.g, key.tone.b, .30)
            radius: 2
        }
    }

    component Meter: ColumnLayout {
        id: meter
        required property string title
        property var value: null
        property string label: orbit.reading(value)
        property color tone: orbit.cyan
        property var series: []
        property string traceStyle: "line"
        spacing: 4
        RowLayout {
            Layout.fillWidth: true
            Readout { text: meter.title; Layout.fillWidth: true }
            Readout { text: meter.label; color: meter.tone; font.bold: true }
        }
        HistoryPlot {
            visible: meter.series.length > 0
            Layout.fillWidth: true
            Layout.preferredHeight: orbit.host.compact ? 16 : 23
            style: meter.traceStyle
            arrival: orbit.panelInView(fieldPanel) ? orbit.easedArrival : 1
            times: orbit.times
            labels: orbit.s.sampleLabels || []
            selected: orbit.s.held || orbit.s.replaying ? orbit.s.position : -1
            traces: [{name: meter.title, values: meter.series, color: meter.tone}]
            onInspected: index => monitor.inspect(index)
        }
    }

    Flickable {
        id: page
        anchors.fill: parent
        clip: true
        contentWidth: width
        contentHeight: deck.height + 18
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

        ColumnLayout {
            id: deck
            x: 12
            y: 9
            width: page.width - 24
            spacing: 6

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: header.implicitHeight + 16
                layer.enabled: orbit.gpuField
                color: "#090f17"
                border.color: "#263544"
                radius: 3
                ColumnLayout {
                    id: header
                    anchors.fill: parent
                    anchors.margins: 8
                    spacing: 6
                    RowLayout {
                        Layout.fillWidth: true
                        Readout { text: "OBSERVATORY  /  PROCESS ORBIT"; color: "#e2edf5"; font.pixelSize: 15; font.bold: true; Layout.fillWidth: true }
                        Readout { text: (s.host || "—") + "  /  " + (s.time || "—"); Layout.maximumWidth: 230 }
                        Readout { text: s.replaying ? "REPLAY" : s.held ? "HELD" : (monitor.freshness.stale ? "STALE":"LIVE"); color: s.held ? orbit.gold : orbit.cyan; font.bold: true }
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 5
                        Key { text: "FIELD"; onClicked: orbit.scrollToTop() }
                        Key { text: "TIMELINE"; onClicked: orbit.scrollToChart() }
                        Key { text: "WORKLOADS"; onClicked: orbit.reveal(workloadCharts) }
                        ComboBox {
                            id: themePicker
                            objectName: "orbitThemePicker"
                            Layout.preferredWidth: 164
                            model: monitor.themeChoices
                            textRole: "name"
                            valueRole: "id"
                            currentIndex: monitor.themeIndex
                            onActivated: monitor.setTheme(currentValue)
                            Accessible.name: "Theme"
                            font.family: "monospace"
                            font.pixelSize: 11
                            palette.button: "#101923"
                            palette.buttonText: "#e1ebf3"
                            palette.base: "#0a111a"
                            palette.text: "#e1ebf3"
                            palette.window: "#0a111a"
                            palette.windowText: "#e1ebf3"
                            palette.highlight: "#314459"
                            palette.highlightedText: "#ffffff"
                            ToolTip.visible: hovered
                            ToolTip.text: "Change theme"
                        }
                        Item { Layout.fillWidth: true }
                        Readout { visible: deck.width >= 1000; text: (s.processCount ?? "—") + " PROCESSES  /  " + workloads.count + " FAMILIES RETAINED" }
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 4
                        Repeater {
                            model: Math.min(workloads.rows.length, deck.width >= 1040 ? 8 : 5)
                            delegate: Key {
                                required property int index
                                readonly property var modelData: workloads.rows[index]
                                Layout.fillWidth: true
                                Layout.preferredWidth: 100
                                tone: index === 0 ? orbit.gold : index % 2 ? orbit.violet : orbit.cyan
                                text: modelData.name + "  " + orbit.reading(modelData.cpu)
                                ToolTip.text: text
                                ToolTip.visible: hovered
                                onClicked: orbit.choose(modelData)
                            }
                        }
                    }
                }
            }

            RowLayout {
                id: fieldPanel
                Layout.fillWidth: true
                Layout.preferredHeight: Math.max(465, Math.min(deck.width * .76, page.height - (host.compact ? 365 : 455)))
                spacing: 6

                Instrument {
                    heading: "PROCESS FIELD  /  WORKLOAD SCHEMATIC"
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        OrbitField {
                            id: field
                            objectName: "orbitField"
                            anchors.fill: parent
                            animating: orbit.canAnimate && page.contentY < fieldBottom + deck.y
                            panelTickDeadline: orbit.arrival < 1 ? orbit.nextArrivalTick : 0
                            onFrameTick: now => {
                                if (gpuRendering && orbit.arrival < 1) orbit.advanceArrival(now)
                            }
                            onAnimatingChanged: {
                                if (!animating && orbit.canAnimate && orbit.arrival < 1)
                                    arrivalTimer.restart()
                            }
                            onGpuRenderingChanged: {
                                if (!gpuRendering && orbit.canAnimate && orbit.arrival < 1)
                                    arrivalTimer.restart()
                            }
                            quality: orbit.quality
                            cpu: s.cpu ?? null
                            workloads: orbit.workloads.rows
                            onChosen: row => orbit.choose(row)
                        }
                        Repeater {
                            model: ["0°", "90°", "180°", "270°", "360°"]
                            Readout {
                                required property int index
                                required property string modelData
                                text: "┄ " + modelData
                                color: "#637c95"
                                y: index * (parent.height - height) / 4
                            }
                        }
                        Readout {
                            anchors.right: parent.right
                            text: quality === 0 || !host.motionEnabled ? "MOTION OFF" : s.held || s.replaying ? "PHASE HELD" : "ORBIT " + field.displayedAngle + "°"
                            color: "#859bb0"
                        }
                        Rectangle {
                            anchors.left: parent.left
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 17
                            width: Math.min(parent.width - 20, legend.implicitWidth + 20)
                            height: legend.implicitHeight + 12
                            color: "#ee0a1018"
                            border.color: "#8b673c"
                            Column {
                                id: legend
                                x: 10
                                y: 5
                                width: parent.width - 20
                                Readout {
                                    width: parent.width
                                    text: workloads.rows.length && workloads.rows[0].cpu > 0
                                          ? workloads.rows[0].name + "  /  " + orbit.reading(workloads.rows[0].cpu) + " CPU"
                                          : "NO ACTIVE RETAINED FAMILY"
                                    color: orbit.gold
                                }
                                Readout { text: "CYAN = CPU ACCENT · AMBER MARKERS = FAMILY CPU · SWEEPS DECORATIVE" }
                            }
                        }
                    }
                }

                Instrument {
                    heading: "SYSTEM LOAD  /  TELEMETRY"
                    layer.enabled: orbit.gpuField
                    Layout.fillHeight: true
                    Layout.preferredWidth: Math.max(215, deck.width * .25)
                    Meter { Layout.fillWidth: true; title: "HOST CPU"; traceStyle: "step"; value: s.cpu ?? null; series: s.cpuHistory || []; tone: orbit.gold }
                    Meter { Layout.fillWidth: true; title: "GPU LOAD"; traceStyle: "bars"; value: gpu.util ?? null; series: s.gpuHistory || []; tone: orbit.violet
                        ToolTip.visible: gpuHover.hovered
                        ToolTip.text: gpu.name || "GPU unavailable"
                        HoverHandler { id: gpuHover }
                    }
                    Meter { Layout.fillWidth: true; title: "PHYSICAL RAM"; value: s.memory ?? null; series: s.memoryHistory || [] }
                    Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: "#263544" }
                    Meter {
                        Layout.fillWidth: true
                        title: "TEMPERATURE"
                        label: monitor.formatTemperature(thermal.temperature ?? null, s.temperatureUnit || "C")
                        tone: orbit.gold
                    }
                    Readout { Layout.fillWidth: true; text: thermal.label || "—"; color: "#8097ad" }
                    Meter {
                        Layout.fillWidth: true
                        title: "GPU POWER"
                        label: typeof gpu.power === "number" ? gpu.power.toFixed(1) + " W" : "—"
                        tone: orbit.violet
                    }
                    Meter {
                        Layout.fillWidth: true
                        title: "GPU FAN DUTY"
                        value: gpu.fan ?? null
                        tone: orbit.violet
                    }
                    Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: "#263544" }
                    Readout {
                        Layout.fillWidth: true
                        text: "CORE LOAD  /  " + (cores.length > 64 ? "64 OF " : "") + (cores.length || "—")
                        color: "#d5e2ee"
                    }
                    GridLayout {
                        columns: 8
                        rowSpacing: 3
                        columnSpacing: 3
                        Layout.fillWidth: true
                        Repeater {
                            model: Math.min(cores.length, 64)
                            delegate: Rectangle {
                                required property int index
                                readonly property var modelData: cores[index]
                                implicitHeight: host.compact ? 7 : 9
                                Layout.fillWidth: true
                                border.color: "#263544"
                                color: {
                                    if (typeof modelData !== "number") return "#080e16"
                                    var v = Math.min(1, modelData / 100)
                                    return v > .67 ? Qt.rgba(.95, .68, .29, .35 + v * .65)
                                                   : Qt.rgba(.37, .83, .77, .10 + v * .90)
                                }
                                HoverHandler { id: coreHover }
                                ToolTip.visible: coreHover.hovered
                                ToolTip.text: (s.cpuIds && s.cpuIds.length === cores.length ? "CPU " + s.cpuIds[index]
                                                                                           : "Slot " + index)
                                              + " · " + orbit.reading(modelData)
                            }
                        }
                    }
                    Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: "#263544" }
                    Readout { Layout.fillWidth: true; text: "LOGICAL CPU DISTRIBUTION  /  0–100%"; color: "#d5e2ee" }
                    ColumnLayout {
                        Layout.fillHeight: true
                        Layout.fillWidth: true
                        spacing: 3
                        readonly property var bins: {
                            var counts = [0, 0, 0, 0, 0]
                            for (var i = 0; i < cores.length; ++i) {
                                if (typeof cores[i] === "number")
                                    counts[Math.min(4, Math.max(0, Math.floor(cores[i] / 20)))]++
                            }
                            return counts
                        }
                        id: distribution
                        Repeater {
                            model: 5
                            RowLayout {
                                required property int index
                                readonly property int modelData: distribution.bins[index]
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                Readout { text: (index * 20) + "–" + ((index + 1) * 20) }
                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 6
                                    color: "#1a2836"
                                    Rectangle {
                                        width: parent.width * modelData / Math.max(1, ...distribution.bins)
                                        height: parent.height
                                        color: index >= 3 ? orbit.gold : "#529b9c"
                                    }
                                }
                                Readout { text: cores.length ? modelData : "—"; Layout.preferredWidth: 22; horizontalAlignment: Text.AlignRight }
                            }
                        }
                    }
                    Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: "#263544" }
                    Readout {
                        Layout.fillWidth: true
                        text: "CAPACITY  /  USED"
                        color: "#d5e2ee"
                    }
                    Repeater {
                        model: ["RAM", "VRAM", "ROOT"]
                        RowLayout {
                            id: capacity
                            required property string modelData
                            readonly property color tint: modelData === "RAM" ? orbit.cyan : modelData === "VRAM" ? orbit.violet : orbit.gold
                            readonly property var reading: modelData === "RAM" ? s.memory : modelData === "ROOT" ? s.disk
                                : gpu.total > 0 && typeof gpu.used === "number" ? gpu.used / gpu.total * 100 : null
                            readonly property string sourceKey: (s.ioSourceKey || "") + (modelData === "VRAM" ? (gpu.id || "") : "")
                            property var priorReading: null
                            property var lastReading: null
                            property string lastSource: ""
                            readonly property real progress: orbit.panelInView(fieldPanel) ? orbit.easedArrival : 1
                            onReadingChanged: {
                                priorReading = lastSource === sourceKey ? lastReading : null
                                lastReading = reading
                                lastSource = sourceKey
                            }
                            onSourceKeyChanged: priorReading = null
                            Connections {
                                target: orbit
                                function onArrivalChanged() {
                                    if (orbit.arrival === 1) capacity.priorReading = capacity.reading
                                }
                            }
                            readonly property var displayed: orbit.mixReading(priorReading, reading, progress)
                            Layout.fillWidth: true
                            Readout { text: capacity.modelData; Layout.preferredWidth: 32 }
                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: 4
                                color: "#24313f"
                                Rectangle {
                                    height: parent.height
                                    width: typeof capacity.displayed === "number" ? parent.width * Math.max(0, Math.min(1, capacity.displayed / 100)) : 0
                                    color: capacity.tint
                                    Rectangle {
                                        visible: parent.width > 0 && capacity.progress < 1 && capacity.priorReading !== capacity.reading
                                        anchors.right: parent.right
                                        width: Math.min(4, parent.width)
                                        height: parent.height
                                        color: "#eaf5ff"
                                        opacity: 1 - capacity.progress
                                    }
                                }
                            }
                            Readout { text: orbit.reading(capacity.reading); color: capacity.tint; Layout.preferredWidth: 48; horizontalAlignment: Text.AlignRight }
                        }
                    }
                    Readout {
                        Layout.fillWidth: true
                        text: s.collectionError ? s.collectionError : (s.samples || 0) + " SAMPLES  /  " + (s.replaying ? "RECORDED" : s.held ? "HELD" : "COLLECTING")
                        color: orbit.cyan
                        ToolTip.visible: statusHover.hovered && !!s.collectionError
                        ToolTip.text: s.collectionError || ""
                        HoverHandler { id: statusHover }
                    }
                }
            }

            Instrument {
                id: timeline
                layer.enabled: orbit.gpuField
                heading: "TELEMETRY STREAM  /  CPU · GPU · RAM  /  0–100%"
                Layout.fillWidth: true
                HistoryPlot {
                    Layout.fillWidth: true
                    Layout.preferredHeight: host.compact ? 25 : 36
                    arrival: orbit.panelInView(timeline) ? orbit.easedArrival : 1
                    times: orbit.times
                    labels: s.sampleLabels || []
                    selected: s.held || s.replaying ? s.position : -1
                    traces: [
                        {name: "CPU", color: orbit.gold, values: s.cpuHistory || []},
                        {name: "GPU", color: orbit.violet, values: s.gpuHistory || []},
                        {name: "RAM", color: orbit.cyan, values: s.memoryHistory || []}
                    ]
                    onInspected: index => monitor.inspect(index)
                }
                RowLayout {
                    spacing: 14
                    Readout { text: "CPU " + orbit.reading(s.cpu); color: orbit.gold }
                    Readout { text: "GPU " + orbit.reading(gpu.util); color: orbit.violet }
                    Readout { text: "RAM " + orbit.reading(s.memory); color: orbit.cyan }
                    Item { Layout.fillWidth: true }
                    Readout {
                        text: times.length > 1 ? (times[times.length - 1] - times[0]).toFixed(0) + " S RETAINED" : "—"
                        color: "#8da3b7"
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 5
                    Key {
                        text: s.replaying ? (s.playing ? "PAUSE" : "PLAY") : (s.held ? "RESUME" : "HOLD")
                        enabled: times.length > 0
                        onClicked: monitor.toggleHold()
                    }
                    Slider {
                        id: scrub
                        objectName: "timelineScrub"
                        Layout.fillWidth: true
                        enabled: times.length > 0
                        from: 0
                        to: Math.max(0, times.length - 1)
                        stepSize: 1
                        value: s.position || 0
                        onMoved: monitor.inspect(Math.round(value))
                        Accessible.name: "Inspect telemetry sample"
                    }
                    Key { text: "SAVE"; enabled: times.length > 0; onClicked: monitor.saveWindow() }
                    Key {
                        text: s.replaying && s.liveAvailable ? "RETURN LIVE" : "REPLAY SAVED"
                        onClicked: s.replaying && s.liveAvailable ? monitor.goLive() : monitor.replayLatest()
                    }
                }
                Readout { visible: !!s.notice; Layout.fillWidth: true; text: s.notice || ""; color: orbit.gold }
            }

            GridLayout {
                id: workloadCharts
                layer.enabled: orbit.gpuField
                Layout.fillWidth: true
                columns: deck.width >= 870 ? 3 : 2
                columnSpacing: 6
                rowSpacing: 6
                Repeater {
                    model: [
                        {title: "CPU SHARE  /  TOP 8 RETAINED FAMILIES", mode: "radial", legend: "SHADED REMAINDER · OTHER RETAINED FAMILIES"},
                        {title: "FAMILY CPU  /  PRIOR → CURRENT", mode: "compare", legend: "○ PRIOR SAMPLE   ● CURRENT SAMPLE"},
                        {title: "FAMILY CPU RANK  /  TOP 8", mode: "rank", legend: "LINE · CUMULATIVE SHARE OF RETAINED CPU"}
                    ]
                    delegate: Instrument {
                        required property var modelData
                        heading: modelData.title
                        Layout.fillWidth: true
                        Layout.preferredWidth: 260
                        WorkloadPlot {
                            Layout.fillWidth: true
                            Layout.preferredHeight: host.compact ? 118 : 156
                            mode: modelData.mode
                            rows: workloads.rows
                            total: workloads.total
                            previousTotal: workloads.previousTotal ?? null
                            arrival: orbit.panelInView(workloadCharts) ? orbit.easedArrival : 1
                            onChosen: row => orbit.choose(row)
                        }
                        Readout {
                            Layout.fillWidth: true
                            text: modelData.legend
                            color: "#8da3b7"
                            font.pixelSize: 11
                        }
                    }
                }
            }

            Instrument {
                id: workloadList
                layer.enabled: orbit.gpuField
                heading: "WORKLOAD DIRECTORY  /  NAME OR PID"
                Layout.fillWidth: true
                RowLayout {
                    Layout.fillWidth: true
                    ComboBox {
                        id: viewPicker
                        model: ["Processes", "Families", "GPU processes", "Family members"]
                        currentIndex: orbit.viewMode
                        font.family: "monospace"
                        onActivated: index => {
                            if (index === 3) {
                                if (!s.selectedRecord || s.selection.kind !== "family") {
                                    currentIndex = orbit.viewMode
                                    return
                                }
                                monitor.focusFamily(s.selectedRecord.pid, s.selectedRecord.started)
                            }
                            host.viewMode = index
                        }
                    }
                    TextField {
                        id: filter
                        objectName: "processFilter"
                        Layout.fillWidth: true
                        placeholderText: "Find a workload"
                        text: host.filterText
                        onTextChanged: {
                            host.filterText = text
                            monitor.setFilter(text)
                        }
                    }
                }
                ListView {
                    id: directory
                    objectName: "processList"
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.min(7, Math.max(1, count)) * 28
                    clip: true
                    model: monitor.rowsModel
                    boundsBehavior: Flickable.StopAtBounds
                    ScrollBar.vertical: ScrollBar {}
                    delegate: Key {
                        required property var record
                        width: directory.width - 12
                        height: 28
                        text: record.name + "  /  PID " + record.pid + "  /  CPU " + orbit.reading(record.cpu)
                              + "  /  RSS " + record.memory + " MiB"
                        onClicked: {
                            if (orbit.viewMode === 1) orbit.choose(record)
                            else {
                                monitor.select(record.pid, record.started, "process")
                                orbit.scrollToInspector()
                            }
                        }
                    }
                    Readout { anchors.centerIn: parent; visible: directory.count === 0; text: "NO MATCHING WORKLOADS" }
                }
            }

            Instrument {
                id: inspector
                visible: !!s.selection
                Layout.fillWidth: true
                heading: "WORKLOAD INSPECTOR  /  " + (s.selection ? s.selection.name : "")
                RowLayout {
                    Layout.fillWidth: true
                    Readout {
                        Layout.fillWidth: true
                        text: s.selectedRecord ? "PID " + s.selectedRecord.pid + "  /  CPU " + orbit.reading(s.selectedRecord.cpu)
                                                + "  /  RSS " + s.selectedRecord.memory + " MiB"
                                               : "WORKLOAD UNAVAILABLE IN THIS SAMPLE"
                    }
                    Key {
                        objectName: "inspectMembers"
                        visible: !!s.selectedRecord && s.selection.kind === "family"
                        text: "MEMBERS"
                        onClicked: {
                            monitor.focusFamily(s.selectedRecord.pid, s.selectedRecord.started)
                            host.viewMode = 3
                            filter.text = ""
                            scrollToWorkloads()
                        }
                    }
                    Key {
                        visible: !!s.selection && s.selection.kind === "process"
                        text: "DETAILS"
                        onClicked: host.openProcessDetails()
                    }
                    Key { text: "CLEAR"; onClicked: monitor.clearSelection() }
                }
                HistoryPlot {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 42
                    times: orbit.times
                    labels: s.sampleLabels || []
                    selected: s.held || s.replaying ? s.position : -1
                    traces: [{name: "Workload CPU", color: orbit.gold, values: s.selectedHistory ? s.selectedHistory.cpu : []}]
                    onInspected: index => monitor.inspect(index)
                }
            }
        }
    }
}
