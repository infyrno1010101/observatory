import QtQuick
import QtQuick.Window
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: deckView
    required property var host
    readonly property string layoutIdentity: themeId
    property string themeId: "isobar"
    property string title: "ISOBAR"
    property string subtitle: "TELEMETRY CARTOGRAPHY / CORE SURVEY"
    property string designer: "Claude"
    property bool vertical: false
    property color accent: "#ff5a36"
    property color secondary: "#a48bff"
    property color warm: "#8fb8d0"
    property color ink: "#e8dfc9"
    property color muted: "#8a93a6"
    property color background: "#070b14"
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

    property double arrivalPhase: 0
    property real priorSampleTime: -1
    property string priorSource: ""
    property bool smoothArrival: false
    readonly property real latestSampleTime: samples.length ? samples[samples.length - 1] : -1
    onLatestSampleTimeChanged: {
        smoothArrival = samples.length > 1 && samples[samples.length - 2] === priorSampleTime &&
                        priorSource === (s.ioSourceKey || "")
        priorSampleTime = latestSampleTime
        priorSource = s.ioSourceKey || ""
        arrivalPhase = phase
    }
    Image {
        id: terrainImage
        visible: false
        source: "image://terrain/" + monitor.terrainRevision
        cache: false
        smooth: true
    }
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
                    Copy { text: deckView.title; font.family: "serif"; font.italic: true; font.pixelSize: deckView.small ? 29 : 40; font.letterSpacing: deckView.vertical ? 6 : 2; font.bold: !deckView.vertical }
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

            Item {
                id: heroDeck
                Layout.fillWidth: true
                Layout.preferredHeight: deckView.small ? 330 : 460
                Item {
                    id: hero
                    objectName: "futureHero"
                    anchors.fill: parent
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
                            readonly property real sampleCount: deckView.samples.length
                            readonly property real coreCount: deckView.s.coreCount || 0
                            readonly property real sampleArrival: deckView.motion && deckView.smoothArrival
                                ? Math.max(0, Math.min(1, (deckView.phase - deckView.arrivalPhase) / .5)) : 1
                            property var source: terrainImage
                            mesh: GridMesh { resolution: Qt.size(Math.max(1, deckView.s.coreCount - 1), Math.max(1, deckView.samples.length - 1)) }
                            vertexShader: "hero.vert.qsb"
                            fragmentShader: "hero.frag.qsb"
                            onStatusChanged: if (status === ShaderEffect.Error) deckView.shaderFailed = true
                        }
                    }
                    Component {
                        id: fallbackComponent
                        Canvas {
                            id: fallbackTerrain
                            property var history: monitor.uiState.coreHistory || ({series:[]})
                            onHistoryChanged: requestPaint()
                            onPaint: {
                                var c=getContext("2d");c.reset()
                                var series=history.series || [];var count=Math.min(32,series.length)
                                for(var core=0;core<count;core++) {
                                    var values=series[core].values;var connected=false
                                    c.strokeStyle=deckView.accent;c.globalAlpha=.3+.7*(core+1)/count;c.lineWidth=1;c.beginPath()
                                    for(var i=0;i<values.length;i++) {
                                        if(typeof values[i]!=="number"){connected=false;continue}
                                        var x=20+(width-40)*i/Math.max(1,values.length-1)
                                        var y=height*.2+core/Math.max(1,count-1)*height*.65-Math.sqrt(values[i]/100)*height*.16
                                        if(connected)c.lineTo(x,y);else c.moveTo(x,y)
                                        connected=true
                                    }
                                    c.stroke()
                                }
                                c.globalAlpha=1
                            }
                            onWidthChanged: requestPaint()
                            onHeightChanged: requestPaint()
                        }
                    }
                    Micro { x: 14; y: 13; text: "PER-CORE HISTORY / HEIGHT = √(MEASURED LOAD)"; color: deckView.accent }
                    Micro { anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 14; text: deckView.gpuField ? "GPU" : "SOFTWARE · MEASURED CORE TRACES"; color: deckView.muted }
                    Column {
                        x: 14
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 14
                        spacing: 4
                        Micro { text: "CONTOURS · 10% STEPS   VERMILION · ABOVE 90%"; color: deckView.ink }
                        Micro { text: "BLUE WATERLINE · PHYSICAL RAM"; color: deckView.secondary }
                        Micro { text: "LEFT–RIGHT · CORE IDENTITY   DEPTH · SAMPLE ORDER"; font.pixelSize: 11 }
                    }
                }

                Column {
                    x: 18
                    y: 52
                    spacing: 14
                    Repeater {
                        model: [
                            {label: "CPU", value: deckView.s.cpu, tint: deckView.accent},
                            {label: "GPU", value: deckView.gpu.util, tint: deckView.secondary},
                            {label: "MEMORY", value: deckView.s.memory, tint: deckView.warm}
                        ]
                        Column {
                            required property var modelData
                            spacing: 2
                            Micro { text: modelData.label; color: modelData.tint }
                            Copy { text: deckView.percent(modelData.value); font.family: "monospace"; font.pixelSize: deckView.small ? 23 : 34; color: deckView.ink }
                        }
                    }
                }
                Column {
                    anchors.right: parent.right
                    anchors.rightMargin: 18
                    y: 52
                    spacing: 14
                    Micro { text: "GPU DOSSIER"; color: deckView.secondary }
                    Copy { text: monitor.formatTemperature((deckView.s.thermalRecord || {}).temperature ?? null, deckView.s.temperatureUnit || "C"); font.pixelSize: deckView.small ? 19 : 25; color: deckView.ink }
                    Copy { text: deckView.number(deckView.gpu.power, " W"); font.pixelSize: deckView.small ? 19 : 25 }
                    Micro { text: "FAN / " + deckView.percent(deckView.gpu.fan) }
                }
            }

            Section {
                id: timeline
                caption: "SIGNAL HISTORY / CPU · GPU · RAM / 0–100%"
                Layout.fillWidth: true
                Repeater {
                    model: [
                        {label: "CPU", value: deckView.s.cpu, history: deckView.s.cpuHistory || [], tint: deckView.accent},
                        {label: "GPU", value: deckView.gpu.util, history: deckView.s.gpuHistory || [], tint: deckView.secondary},
                        {label: "RAM", value: deckView.s.memory, history: deckView.s.memoryHistory || [], tint: deckView.warm}
                    ]
                    RowLayout {
                        required property var modelData
                        Layout.fillWidth: true
                        Micro { text: modelData.label; color: modelData.tint; Layout.preferredWidth: 38 }
                        HistoryPlot {
                            Layout.fillWidth: true
                            Layout.preferredHeight: deckView.small ? 30 : 44
                            times: deckView.samples
                            labels: deckView.s.sampleLabels || []
                            traces: [{name: modelData.label, values: modelData.history, color: modelData.tint}]
                            selected: deckView.s.held || deckView.s.replaying ? deckView.s.position : -1
                            onInspected: index => monitor.inspect(index)
                        }
                        Copy { text: deckView.percent(modelData.value); color: modelData.tint; Layout.preferredWidth: 70; horizontalAlignment: Text.AlignRight; font.family: "monospace" }
                    }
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
                Row {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 22
                    spacing: 2
                    Repeater {
                        model: deckView.families.length
                        Rectangle {
                            id: stratum
                            required property int index
                            readonly property var family: deckView.families[index]
                            readonly property real share: deckView.s.orbitWorkloads && deckView.s.orbitWorkloads.total > 0
                                ? family.cpu / deckView.s.orbitWorkloads.total : 0
                            width: Math.max(0, (parent.width - 16) * share)
                            height: 22
                            color: index === 0 ? deckView.accent : index % 2 ? "#43506a" : "#8b8299"
                            Rectangle { x: 0; y: 5; width: parent.width; height: 1; color: "#99e8dfc9" }
                            TapHandler { onTapped: deckView.selectFamily(stratum.family) }
                            HoverHandler { id: strataHover }
                            ToolTip.visible: strataHover.hovered
                            ToolTip.text: family.name + " / " + deckView.percent(family.cpu) + " CPU"
                        }
                    }
                }
                Flow {
                    Layout.fillWidth: true
                    Layout.preferredHeight: childrenRect.height
                    spacing: 6
                    Repeater {
                        model: Math.min(6, deckView.families.length)
                        Action {
                            required property int index
                            readonly property var row: deckView.families[index]
                            text: row.name + "  " + deckView.percent(row.cpu)
                            onClicked: deckView.selectFamily(row)
                        }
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
