import QtQuick
import QtQuick.Window
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: deckView
    required property var host
    readonly property string layoutIdentity: themeId
    property string themeId: "meridian"
    property string title: "MERIDIAN"
    property string subtitle: "REFRACTIVE SYSTEM INSTRUMENT"
    property string designer: "OpenCode"
    property bool vertical: true
    property color accent: "#4ce6ff"
    property color secondary: "#ff5fa2"
    property color warm: "#ffb04d"
    property color ink: "#eaf2ff"
    property color muted: "#8b9bb8"
    property color background: "#05080f"
    property real phase: 0
    property double lastTick: 0
    property int frameCount: 0
    readonly property var s: monitor.orbitState
    readonly property var gpu: s.gpu || ({})
    readonly property var samples: s.sampleTimes || []
    readonly property var families: s.orbitWorkloads ? s.orbitWorkloads.rows : []
    readonly property bool small: width < 1000
    readonly property bool gpuAvailable: GraphicsInfo.api === GraphicsInfo.OpenGL ||
        GraphicsInfo.api === GraphicsInfo.Vulkan || GraphicsInfo.api === GraphicsInfo.Metal ||
        GraphicsInfo.api === GraphicsInfo.Direct3D11 || GraphicsInfo.api === GraphicsInfo.Direct3D12
    property bool shaderFailed: false
    readonly property bool gpuField: gpuAvailable && !shaderFailed
    readonly property bool motion: visible && host.visible && host.visibility !== Window.Minimized &&
        host.motionEnabled && host.atlasQuality > 0 && !host.settingsOpen && !monitor.freshness.stale && !s.held && !s.replaying
    readonly property int motionInterval: host.atlasQuality === 2 ? 17 : 50
    readonly property int viewMode: host.viewMode
    onViewModeChanged: monitor.setView(viewMode)
    function percent(value) { return typeof value === "number" ? value.toFixed(1) + "%" : "—" }
    function number(value, unit) { return typeof value === "number" ? value.toFixed(1) + unit : "—" }
    function selectFamily(row) {
        monitor.select(row.pid, row.started, "family")
        scrollToInspector()
    }
    function reveal(item) {
        Qt.callLater(function() {
            if (item) page.contentY = Math.max(0, Math.min(item.y - 8, page.contentHeight - page.height))
        })
    }
    function scrollToTop() { page.contentY = 0 }
    function scrollToChart() { reveal(timeline) }
    function scrollToWorkloads() { reveal(directoryPanel) }
    function scrollToInspector() { reveal(inspector) }

    Rectangle { anchors.fill: parent; color: deckView.background }
    Timer {
        objectName: "futureMotionTimer"
        interval: deckView.motionInterval
        repeat: true
        running: deckView.motion && deckView.gpuField && page.contentY < heroDeck.y + heroDeck.height
        onRunningChanged: deckView.lastTick = Date.now()
        onTriggered: {
            var now = Date.now()
            deckView.phase += Math.min(.1, (now - deckView.lastTick) / 1000)
            deckView.lastTick = now
            deckView.frameCount++
        }
    }
    Shortcut {
        sequence: "Space"
        context: Qt.ApplicationShortcut
        enabled: !host.settingsOpen && !monitor.freshness.stale && !themePicker.activeFocus && !themePicker.popup.visible && !scrub.activeFocus && !query.activeFocus && !viewPicker.activeFocus
        autoRepeat: false
        onActivated: monitor.toggleHold()
    }
    Shortcut { sequence: "Ctrl+F"; enabled: !host.settingsOpen; onActivated: { scrollToWorkloads(); query.forceActiveFocus() } }
    Shortcut { sequence: "Ctrl+S"; enabled: !host.settingsOpen; onActivated: monitor.saveWindow() }
    Shortcut { sequence: "Left"; enabled: !host.settingsOpen && !themePicker.activeFocus && !scrub.activeFocus && !query.activeFocus && !viewPicker.activeFocus; onActivated: monitor.step(-1) }
    Shortcut { sequence: "Right"; enabled: !host.settingsOpen && !themePicker.activeFocus && !scrub.activeFocus && !query.activeFocus && !viewPicker.activeFocus; onActivated: monitor.step(1) }

    component Copy: Text {
        color: deckView.ink
        font.family: "sans-serif"
        font.pixelSize: 12
        textFormat: Text.PlainText
        elide: Text.ElideRight
    }
    component Micro: Copy {
        color: deckView.muted
        font.family: "monospace"
        font.pixelSize: 11
        font.letterSpacing: .6
    }
    component Action: Button {
        id: button
        padding: 9
        contentItem: Micro {
            text: button.text
            color: button.enabled ? deckView.accent : deckView.muted
            horizontalAlignment: Text.AlignHCenter
        }
        background: Rectangle {
            color: button.hovered ? Qt.rgba(deckView.accent.r, deckView.accent.g, deckView.accent.b, .12) : "#101725"
            border.color: button.activeFocus ? deckView.accent : "#253047"
            radius: deckView.vertical ? 3 : 0
        }
    }
    component Section: Rectangle {
        id: section
        default property alias content: contentColumn.data
        property string caption: ""
        property color tint: deckView.accent
        implicitHeight: contentColumn.implicitHeight + 46
        color: deckView.vertical ? "#0a101c" : "#0b1015"
        border.color: "#26313e"
        Rectangle { width: 22; height: 2; x: 12; y: 0; color: section.tint }
        Micro { x: 13; y: 12; width: parent.width - 26; text: section.caption; color: section.tint }
        ColumnLayout {
            id: contentColumn
            anchors.fill: parent
            anchors.margins: 13
            anchors.topMargin: 34
            spacing: 9
        }
    }
    component Gauge: ColumnLayout {
        id: gauge
        property string heading: ""
        property var value: null
        property color tint: deckView.accent
        property var history: []
        spacing: 6
        RowLayout {
            Layout.fillWidth: true
            Micro { text: gauge.heading; Layout.fillWidth: true }
            Copy { text: deckView.percent(gauge.value); font.family: "monospace"; color: gauge.tint }
        }
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 3
            color: "#1f2a39"
            Rectangle {
                height: parent.height
                width: typeof gauge.value === "number" ? parent.width * Math.max(0, Math.min(1, gauge.value / 100)) : 0
                color: gauge.tint
                Behavior on width { enabled: deckView.motion; NumberAnimation { duration: 230; easing.type: Easing.OutCubic } }
            }
        }
        HistoryPlot {
            visible: gauge.history.length > 0
            Layout.fillWidth: true
            Layout.preferredHeight: 34
            times: deckView.samples
            labels: deckView.s.sampleLabels || []
            traces: [{name: gauge.heading, values: gauge.history, color: gauge.tint}]
            selected: deckView.s.held || deckView.s.replaying ? deckView.s.position : -1
            onInspected: index => monitor.inspect(index)
        }
    }

    Flickable {
        id: page
        anchors.fill: parent
        anchors.margins: deckView.small ? 12 : 24
        contentWidth: width
        contentHeight: deck.height + 20
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar {}

        ColumnLayout {
            id: deck
            width: page.width
            spacing: deckView.small ? 12 : 18

            RowLayout {
                Layout.fillWidth: true
                spacing: 12
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4
                    Copy { text: deckView.title; font.pixelSize: deckView.small ? 25 : 35; font.letterSpacing: deckView.vertical ? 6 : 2; font.bold: !deckView.vertical }
                    Micro { text: deckView.subtitle; font.pixelSize: 11 }
                }
                Item { Layout.fillWidth: true }
                Micro { visible: !deckView.small; text: "DESIGN / " + deckView.designer.toUpperCase(); color: deckView.secondary }
                ComboBox {
                    id: themePicker
                    objectName: "themePicker"
                    Layout.preferredWidth: deckView.small ? 160 : 190
                    model: monitor.themeChoices
                    textRole: "name"
                    valueRole: "id"
                    currentIndex: monitor.themeIndex
                    onActivated: monitor.setTheme(currentValue)
                    Accessible.name: "Theme"
                    font.pixelSize: 12
                    palette.button: "#111a28"
                    palette.buttonText: deckView.ink
                    palette.base: "#111a28"
                    palette.text: deckView.ink
                    palette.window: "#111a28"
                    palette.windowText: deckView.ink
                    palette.highlight: "#30435a"
                    palette.highlightedText: "#ffffff"
                }
                Action {
                    text: s.replaying ? (s.playing ? "PAUSE" : "PLAY") : s.held ? "RESUME" : "HOLD"
                    onClicked: monitor.toggleHold()
                }
            }
            RowLayout {
                Layout.fillWidth: true
                Micro { text: s.host || "—"; color: deckView.ink }
                Rectangle { implicitWidth: 4; implicitHeight: 4; radius: 2; color: deckView.accent }
                Micro { text: s.replaying ? "RECORDED SESSION" : s.held ? "HELD SAMPLE" : (monitor.freshness.stale ? "STALE TELEMETRY":"LIVE TELEMETRY"); color: deckView.accent }
                Item { Layout.fillWidth: true }
                Micro { text: (s.samples || 0) + " SAMPLES"; }
                Micro { text: s.time || "—"; color: deckView.ink }
            }

            GridLayout {
                id: heroDeck
                Layout.fillWidth: true
                columns: deckView.small ? 1 : 3
                columnSpacing: 18
                rowSpacing: 12

                Section {
                    caption: "PROCESSOR / MACHINE CAPACITY"
                    Layout.row: deckView.small ? 1 : 0
                    Layout.column: 0
                    Layout.fillWidth: true
                    Layout.preferredWidth: 235
                    Layout.preferredHeight: deckView.small ? 285 : 510
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0
                        Copy { text: deckView.percent(s.cpu); font.pixelSize: 46; color: deckView.accent; font.family: "monospace" }
                        Micro { text: "TOTAL CPU UTILIZATION" }
                    }
                    Gauge { Layout.fillWidth: true; heading: "CPU HISTORY"; value: s.cpu ?? null; history: s.cpuHistory || [] }
                    Micro { text: "LOGICAL CORES / " + (s.cores || []).length }
                    GridLayout {
                        Layout.fillWidth: true
                        columns: deckView.small ? 16 : 8
                        columnSpacing: 3
                        rowSpacing: 4
                        Repeater {
                            model: Math.min(64, (s.cores || []).length)
                            Rectangle {
                                required property int index
                                readonly property var reading: (deckView.s.cores || [])[index]
                                Layout.fillWidth: true
                                implicitHeight: deckView.small ? 18 : 24
                                color: typeof reading === "number" ? Qt.rgba(deckView.accent.r, deckView.accent.g, deckView.accent.b, .12 + reading / 115) : "#111826"
                                Copy { anchors.centerIn: parent; text: index; font.pixelSize: 11; color: "#b9cadb" }
                                HoverHandler { id: coreHover }
                                ToolTip.visible: coreHover.hovered
                                ToolTip.text: "Core slot " + index + " / " + deckView.percent(reading)
                            }
                        }
                    }
                    Item { Layout.fillHeight: true }
                    Micro { visible: !deckView.small; text: "MEASURED LOAD / 0–100%" }
                }

                Item {
                    id: hero
                    objectName: "futureHero"
                    Layout.row: 0
                    Layout.column: deckView.small ? 0 : 1
                    Layout.fillWidth: true
                    Layout.preferredWidth: 560
                    Layout.preferredHeight: deckView.small ? 280 : 510
                    clip: true

                    Rectangle {
                        anchors.fill: parent
                        color: deckView.background
                        border.color: "#1d2a3b"
                    }
                    Loader {
                        anchors.fill: parent
                        sourceComponent: deckView.gpuField ? gpuComponent : fallbackComponent
                    }
                    Component {
                        id: gpuComponent
                        ShaderEffect {
                            objectName: "futureShader"
                            readonly property real phase: deckView.phase
                            readonly property real cpuLoad: typeof s.cpu === "number" ? s.cpu / 100 : 0
                            readonly property real gpuLoad: typeof gpu.util === "number" ? gpu.util / 100 : -1
                            readonly property real memoryLoad: typeof s.memory === "number" ? s.memory / 100 : -1
                            readonly property vector2d fieldSize: Qt.vector2d(width, height)
                            fragmentShader: "hero.frag.qsb"
                            onStatusChanged: if (status === ShaderEffect.Error) deckView.shaderFailed = true
                        }
                    }
                    Component {
                        id: fallbackComponent
                        Canvas {
                            onPaint: {
                                var c = getContext("2d")
                                c.reset()
                                c.strokeStyle = deckView.accent
                                c.lineWidth = 1
                                var x = width / 2, y = height / 2
                                c.beginPath()
                                if (deckView.vertical) {
                                    c.moveTo(x - 40, 30); c.lineTo(x + 40, 30); c.lineTo(x + 65, height - 40)
                                    c.lineTo(x - 65, height - 40); c.closePath()
                                    c.moveTo(x, 30); c.lineTo(x, height - 40)
                                } else {
                                    c.moveTo(30, y); c.lineTo(x, 30); c.lineTo(width - 30, y)
                                    c.lineTo(x, height - 30); c.closePath()
                                }
                                c.stroke()
                            }
                            onWidthChanged: requestPaint()
                            onHeightChanged: requestPaint()
                        }
                    }
                    Micro { x: 14; y: 13; text: deckView.vertical ? "OPTICAL TELEMETRY / PRISM" : "FIELD TOPOLOGY / LIVE"; color: deckView.accent }
                    Micro { anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 14; text: deckView.gpuField ? "GPU" : "STATIC"; color: deckView.muted }
                    Column {
                        x: 14
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 14
                        spacing: 4
                        Micro { text: deckView.vertical ? "CPU · FACET LIGHT   GPU · HEAT" : "CPU · PULSE   GPU · FIELD ENERGY"; color: deckView.ink }
                        Micro { text: deckView.vertical ? "RAM · LUMINOUS FLOOR" : "RAM · FIELD CONTOUR"; color: deckView.secondary }
                        Micro { text: "SCHEMATIC · SWEEPS DECORATIVE"; font.pixelSize: 11 }
                    }
                }

                Section {
                    caption: "GRAPHICS / PHYSICAL MEMORY"
                    tint: deckView.secondary
                    Layout.row: deckView.small ? 2 : 0
                    Layout.column: deckView.small ? 0 : 2
                    Layout.fillWidth: true
                    Layout.preferredWidth: 235
                    Layout.preferredHeight: deckView.small ? 285 : 510
                    Copy { Layout.fillWidth: true; text: gpu.name || "GPU unavailable"; font.pixelSize: 13; color: deckView.ink; wrapMode: Text.WordWrap }
                    Gauge { Layout.fillWidth: true; heading: "GPU UTILIZATION"; value: gpu.util ?? null; history: s.gpuHistory || []; tint: deckView.warm }
                    RowLayout {
                        Layout.fillWidth: true
                        ColumnLayout {
                            Layout.fillWidth: true
                            Micro { text: "TEMPERATURE" }
                            Copy { text: monitor.formatTemperature((s.thermalRecord || {}).temperature ?? null, s.temperatureUnit || "C"); font.pixelSize: 20; color: deckView.warm }
                        }
                        ColumnLayout {
                            Micro { text: "POWER" }
                            Copy { text: deckView.number(gpu.power, " W"); font.pixelSize: 20 }
                        }
                    }
                    Gauge { Layout.fillWidth: true; heading: "PHYSICAL RAM"; value: s.memory ?? null; history: s.memoryHistory || []; tint: deckView.secondary }
                    Gauge { Layout.fillWidth: true; heading: "GPU MEMORY"; value: gpu.total > 0 && typeof gpu.used === "number" ? gpu.used / gpu.total * 100 : null; tint: deckView.warm }
                    Item { Layout.fillHeight: true }
                    Micro { text: "FAN DUTY / " + deckView.percent(gpu.fan) }
                }
            }

            Section {
                id: timeline
                caption: "SIGNAL HISTORY / CPU · GPU · RAM / 0–100%"
                Layout.fillWidth: true
                HistoryPlot {
                    Layout.fillWidth: true
                    Layout.preferredHeight: deckView.small ? 46 : 64
                    times: deckView.samples
                    labels: s.sampleLabels || []
                    traces: [
                        {name: "CPU", values: s.cpuHistory || [], color: deckView.accent},
                        {name: "GPU", values: s.gpuHistory || [], color: deckView.warm},
                        {name: "RAM", values: s.memoryHistory || [], color: deckView.secondary}
                    ]
                    selected: s.held || s.replaying ? s.position : -1
                    onInspected: index => monitor.inspect(index)
                }
                RowLayout {
                    Layout.fillWidth: true
                    Micro { text: s.historyStart || (s.sampleLabels || [])[0] || "—" }
                    Slider {
                        id: scrub
                        objectName: "timelineScrub"
                        Layout.fillWidth: true
                        from: 0
                        to: Math.max(0, deckView.samples.length - 1)
                        value: s.position || 0
                        stepSize: 1
                        enabled: deckView.samples.length > 0
                        onMoved: monitor.inspect(Math.round(value))
                        Accessible.name: "Inspect telemetry sample"
                    }
                    Action { text: "SAVE"; onClicked: monitor.saveWindow() }
                    Action {
                        text: s.replaying && s.liveAvailable ? "LIVE" : "REPLAY"
                        onClicked: s.replaying && s.liveAvailable ? monitor.goLive() : monitor.replayLatest()
                    }
                }
            }

            Section {
                id: workloads
                caption: "WORKLOAD FAMILIES / RETAINED CPU RANK"
                Layout.fillWidth: true
                Repeater {
                    model: Math.min(deckView.small ? 4 : 6, deckView.families.length)
                    Action {
                        required property int index
                        readonly property var row: deckView.families[index]
                        Layout.fillWidth: true
                        text: row.name + "   /   " + row.count + " PROCESSES   /   " + deckView.percent(row.cpu) + " CPU"
                        onClicked: deckView.selectFamily(row)
                    }
                }
                Micro { visible: deckView.families.length === 0; text: "NO RETAINED FAMILIES" }
            }
            Section {
                id: directoryPanel
                caption: "WORKLOAD DIRECTORY / NAME OR PID"
                Layout.fillWidth: true
                RowLayout {
                    Layout.fillWidth: true
                    ComboBox {
                        id: viewPicker
                        model: ["Processes", "Families", "GPU processes", "Family members"]
                        currentIndex: deckView.viewMode
                        onActivated: index => {
                            if (index === 3) {
                                if (!s.selectedRecord || s.selection.kind !== "family") {
                                    currentIndex = deckView.viewMode
                                    return
                                }
                                monitor.focusFamily(s.selectedRecord.pid, s.selectedRecord.started)
                            }
                            host.viewMode = index
                        }
                    }
                    TextField {
                        id: query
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
                    Layout.preferredHeight: Math.min(7, Math.max(1, count)) * 32
                    model: monitor.rowsModel
                    clip: true
                    ScrollBar.vertical: ScrollBar {}
                    delegate: Action {
                        required property var record
                        width: directory.width - 12
                        height: 32
                        text: record.name + " / PID " + record.pid + " / CPU " + deckView.percent(record.cpu) + " / RSS " + record.memory + " MiB"
                        onClicked: {
                            monitor.select(record.pid, record.started, deckView.viewMode === 1 ? "family" : "process")
                            deckView.scrollToInspector()
                        }
                    }
                    Micro { anchors.centerIn: parent; visible: directory.count === 0; text: "NO MATCHING WORKLOADS" }
                }
            }
            Section {
                id: inspector
                visible: !!s.selection
                caption: "SELECTED WORKLOAD / MACHINE CPU SHARE"
                Layout.fillWidth: true
                RowLayout {
                    Layout.fillWidth: true
                    Copy { Layout.fillWidth: true; text: s.selectedRecord ? s.selectedRecord.name + " / PID " + s.selectedRecord.pid : "Unavailable at this sample" }
                    Action {
                        visible: !!s.selectedRecord && s.selection.kind === "family"
                        objectName: "inspectMembers"
                        text: "MEMBERS"
                        onClicked: {
                            monitor.focusFamily(s.selectedRecord.pid, s.selectedRecord.started)
                            host.viewMode = 3
                            query.text = ""
                            deckView.scrollToWorkloads()
                        }
                    }
                    Action { visible: !!s.selection && s.selection.kind === "process"; text: "DETAILS"; onClicked: host.openProcessDetails() }
                    Action { text: "CLEAR"; onClicked: monitor.clearSelection() }
                }
                HistoryPlot {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 64
                    times: deckView.samples
                    labels: s.sampleLabels || []
                    traces: [{name: "Workload CPU", values: s.selectedHistory ? s.selectedHistory.cpu : [], color: deckView.accent}]
                    onInspected: index => monitor.inspect(index)
                }
            }
            Micro {
                Layout.fillWidth: true
                text: s.collectionError || s.notice || ""
                visible: text.length > 0
                color: deckView.warm
            }
        }
    }
}
