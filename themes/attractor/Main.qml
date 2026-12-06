import QtQuick
import QtQuick.Window
import QtQuick.Controls
import QtQuick.Layouts
import "Projection.js" as Projection

Item {
    id: deckView
    objectName: themeIdentity+"Root"
    required property var host
    property string themeIdentity:"attractor"
    property string themeTitle:"Attractor"
    property bool sceneActive:currents.active
    property string readingCaption:"Every ribbon is a real workload · how to read"
    property string mappingTitle:"Reading the workload currents"
    property string mappingIntro:"Each ribbon is one named workload in the current process directory. Color and width use the fixed resource scale shown below the ribbons. CPU is a percentage of whole-machine capacity. Memory is RSS in MiB; a family shows Σ RSS, so shared pages can be counted more than once. Reported GPU memory is across devices; ≥ means an incomplete family report."
    property string mappingDetails:"Click a name or ribbon, or focus its name and press Enter, to inspect its real PID and start-time identity. Gray dashed ribbons mean unknown readings; measured zero stays blue. The moving light is emphasis, not data-transfer speed. Hold and replay show the selected sample. Families are current ancestry groups, keyed by root PID and start time; changing roots creates a different family. A lane marked new to view is not necessarily a newly started process. Colors saturate at the top of the displayed scale while the exact value stays visible. The view is bounded to 12 workloads from the directory, rather than every operating-system process."
    property string footerCaption:"Workload currents · names and colors come from the selected sample"
    property real sceneExtraHeight:0
    property Component sceneSwitch:null
    property Component sceneOptions:null
    property Component backgroundComponent:null
    readonly property rect sceneBounds:Qt.rect(page.x+hero.x,page.y+hero.y-page.contentY,hero.width,hero.height)
    property var workloadState:workloadFlow.state
    property Component workloadComponent:Component { WorkloadScene { view:deckView } }
    readonly property string layoutIdentity:themeIdentity
    readonly property var s: monitor.orbitState
    readonly property var portraitData: portrait.state
    readonly property var samples: s.sampleTimes || []
    readonly property var currents: workloadState
    readonly property int resourceSort: host.sortMode
    onResourceSortChanged: monitor.setSort(resourceSort)
    readonly property var families: s.orbitWorkloads ? s.orbitWorkloads.rows : []
    readonly property bool small: width < 1000
    property color accent: "#c2eaf1"
    property color secondary: "#a6b5ff"
    property color warm: "#ffbd73"
    property color ink: "#eff5f7"
    property color muted: "#9caebd"
    property color background: "#05080d"
    property int channel: 0
    property var focusedScope: null
    property bool precisionMode: false
    property bool flat: true
    property bool detail: false
    property real phase: 0
    property double lastTick: 0
    property int frameCount: 0
    property bool shaderFailed: false
    readonly property bool gpuAvailable: GraphicsInfo.api === GraphicsInfo.OpenGL || GraphicsInfo.api === GraphicsInfo.Vulkan || GraphicsInfo.api === GraphicsInfo.Metal || GraphicsInfo.api === GraphicsInfo.Direct3D11 || GraphicsInfo.api === GraphicsInfo.Direct3D12
    readonly property bool gpuField: gpuAvailable && !shaderFailed
    readonly property var plane: portraitData.planes[channel]
    readonly property var points: plane.points
    readonly property int position: Math.max(0, Math.min(s.position || 0, points.length-1))
    readonly property var selected: points[position] || ({valid:false,x:null,y:null,nx:0,ny:0,t:1})
    readonly property color tint: channel === 3 ? secondary : accent
    readonly property bool selectorOpen: flowViewPicker.popup.visible || flowMetricPicker.popup.visible || mappingInfo.visible || themePicker.popup.visible || diskPicker.popup.visible || viewPicker.popup.visible || sortPicker.popup.visible || historyMetric.popup.visible
    readonly property bool motion: visible && host.visible && host.visibility !== Window.Minimized && host.motionEnabled && host.atlasQuality > 0 && !host.settingsOpen && !selectorOpen && !monitor.freshness.stale && !s.held && !s.replaying
    readonly property int viewMode: host.viewMode
    onViewModeChanged: monitor.setView(viewMode)
    function percent(v) { return typeof v === "number" ? v.toFixed(1)+"%" : "—" }
    function number(v,u) { return typeof v === "number" ? v.toFixed(1)+u : "—" }
    function reading(index) { return portraitData.planes[index].points[position] || ({x:null,y:null,nx:0,ny:0}) }
    function has(value) { return typeof value === "number" && isFinite(value) }
    function normal(value) { return has(value) ? Math.max(0,Math.min(1,value/100)) : 0 }
    function focusPlane(index) { channel=index; var control=scopeRepeater.itemAt(index); if(control)control.forceActiveFocus() }
    function xy(p) { return Projection.point(p, flat, detail) }
    function selectCurrent(row) { monitor.select(row.pid,row.started,row.kind); scrollToInspector() }
    function setCurrentView(index,picker) {
        if(index===3){if(!s.selectedRecord || !s.selection || s.selection.kind!=="family"){picker.currentIndex=Qt.binding(function(){return host.viewMode});return}monitor.focusFamily(s.selectedRecord.pid,s.selectedRecord.started)}
        host.viewMode=index
    }
    function selectFamily(row) { monitor.select(row.pid,row.started,"family"); scrollToInspector() }
    // Model contents affect layout hints. Gate against the panel's top only,
    // never the geometry of the children whose creation this gate controls.
    // Already reached panels stay populated above the viewport; all are bounded.
    function modelReached(item) { return item.y<=page.contentY+page.height }
    function reveal(item) { Qt.callLater(function() { page.contentY=Math.max(0,Math.min(item.y-8,page.contentHeight-page.height)) }) }
    function scrollToTop() { page.contentY=0 }
    function scrollToChart() { reveal(timeline) }
    function scrollToWorkloads() { reveal(directoryPanel) }
    function scrollToInspector() { reveal(inspector) }
    function regime() {
        if (!selected.valid) return "NO SIGNAL · incomplete coordinates"
        if (channel===3) return "OCCUPANCY · utilization / allocated VRAM"
        var high=selected.x >= (channel===2 ? plane.xMax*.8 : 80)
        return (selected.y >= 10 ? "PRESSURE PRESENT" : "LOW PRESSURE") + (high ? " / HIGH ACTIVITY" : " / BELOW HIGH ACTIVITY")
    }
    Rectangle { anchors.fill:parent; color:deckView.background }
    Loader { anchors.fill:parent;clip:true;sourceComponent:deckView.backgroundComponent }
    Timer {
        objectName: "futureMotionTimer"
        interval: host.atlasQuality === 2 ? 17 : 50
        repeat: true
        running: deckView.motion && deckView.gpuField && (deckView.precisionMode || deckView.sceneActive) && page.contentY < hero.y + hero.height && page.contentY + page.height > hero.y
        onRunningChanged: deckView.lastTick=Date.now()
        onTriggered: { var now=Date.now(); deckView.phase+=Math.min(.1,(now-deckView.lastTick)/1000); deckView.lastTick=now; deckView.frameCount++ }
    }
    Shortcut {
        sequence: "Space"; context: Qt.ApplicationShortcut; autoRepeat:false
        enabled: !host.settingsOpen && !deckView.selectorOpen && !sortPicker.activeFocus && !historyMetric.activeFocus && !(deckView.focusedScope && deckView.focusedScope.activeFocus) && !themePicker.activeFocus && !themePicker.popup.visible && !flowSearch.activeFocus && !flowViewPicker.activeFocus && !flowMetricPicker.activeFocus && !scrub.activeFocus && !query.activeFocus && !viewPicker.activeFocus && !diskPicker.activeFocus
        onActivated: monitor.toggleHold()
    }
    Shortcut { sequence:"Alt+1";enabled:deckView.precisionMode && !host.settingsOpen;onActivated:deckView.focusPlane(0) }
    Shortcut { sequence:"Alt+2";enabled:deckView.precisionMode && !host.settingsOpen;onActivated:deckView.focusPlane(1) }
    Shortcut { sequence:"Alt+3";enabled:deckView.precisionMode && !host.settingsOpen;onActivated:deckView.focusPlane(2) }
    Shortcut { sequence:"Alt+4";enabled:deckView.precisionMode && !host.settingsOpen;onActivated:deckView.focusPlane(3) }
    Shortcut { sequence:"Alt+P";enabled:!host.settingsOpen && !deckView.selectorOpen;onActivated:deckView.precisionMode=!deckView.precisionMode }
    Shortcut { sequence:"Ctrl+F"; enabled:!host.settingsOpen; onActivated:{scrollToTop();flowSearch.forceActiveFocus()} }
    Shortcut { sequence:"Ctrl+S"; enabled:!host.settingsOpen; onActivated:monitor.saveWindow() }
    Shortcut { sequence:"Left"; enabled:!host.settingsOpen && !deckView.selectorOpen && !sortPicker.activeFocus && !historyMetric.activeFocus && !flowSearch.activeFocus && !flowViewPicker.activeFocus && !flowMetricPicker.activeFocus && !scrub.activeFocus && !query.activeFocus && !themePicker.activeFocus && !viewPicker.activeFocus && !diskPicker.activeFocus; onActivated:monitor.step(-1) }
    Shortcut { sequence:"Right"; enabled:!host.settingsOpen && !deckView.selectorOpen && !sortPicker.activeFocus && !historyMetric.activeFocus && !flowSearch.activeFocus && !flowViewPicker.activeFocus && !flowMetricPicker.activeFocus && !scrub.activeFocus && !query.activeFocus && !themePicker.activeFocus && !viewPicker.activeFocus && !diskPicker.activeFocus; onActivated:monitor.step(1) }
    component Copy: Text {
        color:deckView.ink;font.family:"sans-serif";font.pixelSize:13
        textFormat:Text.PlainText;elide:Text.ElideRight
    }
    component Micro: Copy { color:deckView.muted;font.family:"monospace";font.pixelSize:11 }
    component Action: Button {
        id:button
        property bool leftAligned:false
        Keys.onShortcutOverride:event=>{if(event.key===Qt.Key_Return || event.key===Qt.Key_Enter)event.accepted=true}
        Keys.onReturnPressed:button.clicked()
        Keys.onEnterPressed:button.clicked()
        padding:9
        implicitHeight:Math.max(32,contentItem.implicitHeight+topPadding+bottomPadding)
        contentItem:Copy { text:button.text;color:button.enabled ? (button.checked ? deckView.ink : deckView.muted) : "#6d7d8b";font.pixelSize:12;horizontalAlignment:button.leftAligned ? Text.AlignLeft : Text.AlignHCenter }
        background:Rectangle { radius:16;color:button.down || button.checked ? "#17232d" : button.hovered ? "#101923" : "transparent";border.width:button.activeFocus ? 1 : 0;border.color:deckView.accent }
    }
    component Picker: ComboBox {
        id:picker
        padding:8;rightPadding:28;implicitHeight:34;font.pixelSize:12
        contentItem:Copy { text:picker.displayText;font.pixelSize:12;verticalAlignment:Text.AlignVCenter }
        indicator:Copy { x:picker.width-20;anchors.verticalCenter:parent.verticalCenter;text:"⌄";color:deckView.muted }
        background:Rectangle { radius:17;color:picker.hovered ? "#101923" : "transparent";border.width:picker.activeFocus ? 1 : 0;border.color:deckView.accent }
        delegate:ItemDelegate {
            id:option
            required property int index
            required property var modelData
            width:picker.width;height:34
            contentItem:Copy { text:picker.textRole ? option.modelData[picker.textRole] : option.modelData;font.pixelSize:12 }
            background:Rectangle { radius:10;color:option.highlighted || option.hovered ? "#24313d" : "transparent" }
            highlighted:picker.highlightedIndex===index
        }
        popup:Popup {
            y:picker.height+4;width:picker.width;padding:6
            implicitHeight:Math.min(contentItem.implicitHeight+12,250)
            contentItem:ListView { clip:true;implicitHeight:contentHeight;model:picker.popup.visible ? picker.delegateModel : null;currentIndex:picker.highlightedIndex;ScrollIndicator.vertical:ScrollIndicator{} }
            background:Rectangle { radius:14;color:"#101923";border.color:"#263441" }
        }
    }
    component Section: Item {
        id:section
        default property alias content:body.data
        property string caption:""
        property color tint:deckView.accent
        implicitHeight:body.implicitHeight+34
        Micro { y:0;width:parent.width;text:section.caption;color:deckView.muted }
        ColumnLayout { id:body;anchors.fill:parent;anchors.topMargin:30;spacing:9 }
    }
    component Scope: Item {
        id:scope
        objectName:"phaseScope"+channelIndex
        property int channelIndex:0
        readonly property var p:deckView.portraitData.planes[channelIndex]
        implicitHeight:34;implicitWidth:80
        Copy { anchors.centerIn:parent;text:["Processor","Memory","Storage","Graphics"][scope.channelIndex];font.pixelSize:12;color:deckView.channel===scope.channelIndex ? deckView.ink : deckView.muted }
        Rectangle { anchors.bottom:parent.bottom;anchors.horizontalCenter:parent.horizontalCenter;width:22;height:2;radius:1;color:scope.channelIndex===3 ? deckView.secondary : deckView.accent;visible:deckView.channel===scope.channelIndex }
        MouseArea { anchors.fill:parent;onClicked:deckView.channel=scope.channelIndex;cursorShape:Qt.PointingHandCursor }
        Accessible.role:Accessible.Button;Accessible.name:"Show "+p.name+" resource";Accessible.onPressAction:deckView.channel=channelIndex
        activeFocusOnTab:true
        onActiveFocusChanged:{if(activeFocus)deckView.focusedScope=scope;else if(deckView.focusedScope===scope)deckView.focusedScope=null}
        Keys.onShortcutOverride:event=>{if(event.key===Qt.Key_Space || event.key===Qt.Key_Return || event.key===Qt.Key_Enter)event.accepted=true}
        Keys.onSpacePressed:deckView.channel=channelIndex
        Keys.onReturnPressed:deckView.channel=channelIndex
        Keys.onEnterPressed:deckView.channel=channelIndex
        Rectangle { anchors.fill:parent;radius:17;color:"transparent";border.color:deckView.accent;visible:scope.activeFocus }
    }
    Popup {
        id:mappingInfo;objectName:"lightfoldMappingInfo"
        parent:Overlay.overlay;anchors.centerIn:parent;width:Math.min(440,host.width-40);height:Math.min(host.height-40,contentItem.implicitHeight+44);padding:22;focus:true
        background:Rectangle { radius:20;color:"#101923";border.color:"#2a3946" }
        contentItem:Flickable {
            implicitHeight:mappingBody.implicitHeight;contentHeight:mappingBody.implicitHeight;clip:true;boundsBehavior:Flickable.StopAtBounds
            ScrollBar.vertical:ScrollBar{}
            ColumnLayout {
            id:mappingBody;width:parent.width;spacing:14
            Copy { text:deckView.mappingTitle;font.pixelSize:23 }
            Copy { Layout.fillWidth:true;elide:Text.ElideNone;wrapMode:Text.WordWrap;text:deckView.mappingIntro;font.pixelSize:13 }
            Copy { Layout.fillWidth:true;elide:Text.ElideNone;wrapMode:Text.WordWrap;text:deckView.mappingDetails;font.pixelSize:13;color:deckView.muted }
            Loader { sourceComponent:deckView.sceneOptions;visible:sourceComponent!==null;Layout.fillWidth:true;Layout.preferredHeight:item ? item.implicitHeight : 0 }
            Action { text:"Close";onClicked:mappingInfo.close();Layout.alignment:Qt.AlignRight }
            }
        }
    }
    Flickable {
        id:page;objectName:"attractorPage"
        anchors.fill:parent;anchors.margins:deckView.small ? 18 : 32
        contentWidth:width;contentHeight:deck.height+24;clip:true;boundsBehavior:Flickable.StopAtBounds
        ScrollBar.vertical:ScrollBar{}
        ColumnLayout {
            id:deck;width:page.width;spacing:24
            RowLayout {
                Layout.fillWidth:true
                Copy { Layout.fillWidth:true;text:deckView.themeTitle;font.pixelSize:deckView.small ? 23 : 27;font.letterSpacing:.3;font.weight:Font.Light }
                Picker { id:themePicker;objectName:"themePicker";Layout.preferredWidth:deckView.small ? 180 : 210;model:monitor.themeChoices;textRole:"name";valueRole:"id";currentIndex:monitor.themeIndex;onActivated:monitor.setTheme(currentValue);Accessible.name:"Theme" }
            }
            RowLayout {
                Layout.fillWidth:true;spacing:8
                RowLayout {
                    visible:!deckView.precisionMode;Layout.fillWidth:true;spacing:8
                    Picker { id:flowViewPicker;objectName:"currentViewPicker";Layout.preferredWidth:deckView.small ? 135 : 180;model:["Processes","Families","GPU processes","Family members"];currentIndex:host.viewMode;onActivated:index=>deckView.setCurrentView(index,flowViewPicker);Accessible.name:"Workload grouping" }
                    Picker { id:flowMetricPicker;objectName:"currentMetricPicker";Layout.preferredWidth:deckView.small ? 132 : 180;model:["CPU","Memory · RSS","GPU memory"];currentIndex:deckView.currents.metric;enabled:host.viewMode!==2;onActivated:index=>{host.sortMode=index;monitor.setSort(index)};Accessible.name:"Ribbon resource metric";ToolTip.visible:hovered && !enabled;ToolTip.text:"GPU processes are ranked by reported GPU memory" }
                    TextField {
                        id:flowSearch;objectName:"currentFilter";Layout.fillWidth:true;implicitHeight:34
                        text:host.filterText;placeholderText:"Name or PID";color:deckView.ink;placeholderTextColor:deckView.muted;font.pixelSize:12
                        onTextChanged:{host.filterText=text;monitor.setFilter(text)}
                        background:Rectangle { color:"transparent";Rectangle { anchors.bottom:parent.bottom;width:parent.width;height:1;color:flowSearch.activeFocus ? deckView.accent : "#253441" } }
                        Accessible.name:"Filter workload currents"
                    }
                }
                RowLayout {
                    objectName:"phaseScopeRail";visible:deckView.precisionMode;Layout.fillWidth:true;spacing:0
                    Repeater { id:scopeRepeater;model:4;Scope { required property int index;channelIndex:index;Layout.fillWidth:true;Layout.maximumWidth:115 } }
                }
                Loader { visible:!deckView.precisionMode && sourceComponent!==null;sourceComponent:deckView.sceneSwitch;Layout.preferredWidth:item ? item.implicitWidth : 0;Layout.preferredHeight:34 }
                Action { id:precisionButton;objectName:"precisionToggle";text:deckView.precisionMode ? "Currents" : "System phases";checked:deckView.precisionMode;onClicked:deckView.precisionMode=!deckView.precisionMode;Accessible.name:"Toggle system phase view";ToolTip.visible:hovered;ToolTip.text:"System phase portrait · Alt+P" }
            }
            RowLayout {
                visible:!deckView.precisionMode;Layout.fillWidth:true
                Copy { Layout.fillWidth:true;text:deckView.currents.title;font.pixelSize:13 }
                Micro { text:deckView.currents.visibleCount+" / "+deckView.currents.directoryCount+" · "+deckView.currents.scope }
            }
            Item {
                id:hero;objectName:"attractorHero"
                Layout.fillWidth:true;Layout.preferredHeight:(deckView.small ? 300 : 440)+deckView.sceneExtraHeight
                clip:true
                Loader { anchors.fill:parent;sourceComponent:deckView.workloadComponent;visible:!deckView.precisionMode }
                PrecisionField { anchors.fill:parent;view:deckView;visible:deckView.precisionMode }
            }
            RowLayout {
                Layout.fillWidth:true
                Action { objectName:"mappingDisclosure";visible:!deckView.precisionMode;text:deckView.readingCaption;onClicked:mappingInfo.open();ToolTip.visible:hovered;ToolTip.text:"Fixed resource colors; gray dashed means unknown, ≥ means partial GPU memory. Click or Enter for details." }
                Action { objectName:"phaseProjection";visible:deckView.precisionMode;text:deckView.flat ? "Flat 2D" : "Time depth";onClicked:deckView.flat=!deckView.flat }
                Action { objectName:"phaseDetail";visible:deckView.precisionMode;text:deckView.detail ? "√ scale on" : "√ detail";onClicked:deckView.detail=!deckView.detail }
                Item { Layout.fillWidth:true }
                Micro { visible:!deckView.small;text:(s.samples||0)+" samples · "+(s.time||"—") }
            }
            Item {
                visible:!deckView.precisionMode;Layout.fillWidth:true;Layout.preferredHeight:46
                Rectangle {
                    id:resourceRamp;width:parent.width;height:5;radius:2
                    gradient:Gradient {
                        orientation:Gradient.Horizontal
                        GradientStop { position:0;color:"#5881bf" }
                        GradientStop { position:.16;color:"#458fe0" }
                        GradientStop { position:.34;color:"#4dd3e5" }
                        GradientStop { position:.55;color:"#84e8ae" }
                        GradientStop { position:.78;color:"#ffb24a" }
                        GradientStop { position:1;color:"#ff5963" }
                    }
                }
                Repeater {
                    model:deckView.currents.legend.length
                    Text {
                        required property int index
                        readonly property var modelData:deckView.currents.legend[index]
                        y:11;width:deckView.currents.metric===0 ? 48 : 90
                        x:Math.max(0,Math.min(parent.width-width,modelData.heat*parent.width-width/2))
                        text:modelData.label;color:deckView.muted;font.family:"monospace";font.pixelSize:11
                        horizontalAlignment:modelData.heat===0 ? Text.AlignLeft : modelData.heat===1 ? Text.AlignRight : Text.AlignHCenter
                    }
                }
                Micro { y:31;width:parent.width;text:"Fixed absolute color scale · gray dashes = unknown"+(deckView.currents.metric===0 ? " · "+(deckView.currents.logicalCpus ? "1 logical CPU ≈ "+(100/deckView.currents.logicalCpus).toFixed(1)+"% of machine" : "CPU % of machine") : deckView.currents.metric===1 ? " · RSS can include shared pages" : " · ≥ is partial family memory across reported GPUs") }
            }
            Section {
                visible:deckView.precisionMode
                caption:"Measured sample / "+(s.time || "—")
                tint:deckView.tint;Layout.fillWidth:true
                RowLayout {
                    Layout.fillWidth:true
                    Copy { Layout.fillWidth:true;text:deckView.number(deckView.selected.x," "+deckView.plane.unit)+"  ×  "+deckView.number(deckView.selected.y,"%");font.family:"monospace";font.pixelSize:deckView.small ? 24 : 34;color:deckView.tint }
                    Copy { Layout.fillWidth:true;text:deckView.regime();color:deckView.selected.valid && deckView.channel!==3 && deckView.selected.y>=10 ? deckView.warm : deckView.ink;font.pixelSize:12;wrapMode:Text.WordWrap;elide:Text.ElideNone }
                }
                Micro { Layout.fillWidth:true;visible:deckView.channel!==3;text:"DESCRIPTIVE THRESHOLDS: PRESSURE ≥ 10% · HIGH ACTIVITY ≥ "+(deckView.channel===2 ? (deckView.plane.xMax*.8).toFixed(1)+" MiB/s" : "80%")+" · NOT CAUSAL DIAGNOSIS" }
                RowLayout {
                    visible:deckView.channel===2;Layout.fillWidth:true
                    Micro { text:"DISK / SINGLE DEVICE" }
                    Picker {
                        id:diskPicker;objectName:"phaseDiskPicker";Layout.fillWidth:true
                        model:deckView.portraitData.diskChoices;textRole:"name";valueRole:"id"
                        currentIndex:Math.max(-1,deckView.portraitData.diskChoices.findIndex(c=>c.id===deckView.portraitData.diskId))
                        onActivated:portrait.selectDisk(currentValue)
                        Accessible.name:"Phase portrait disk"
                    }
                    Micro { text:"0–"+deckView.plane.xMax+" MiB/s" }
                }
                Micro { visible:deckView.channel===3;Layout.fillWidth:true;text:"SOURCE / "+deckView.portraitData.gpuLabel+" / "+deckView.portraitData.gpuId }
                Micro { visible:deckView.channel===2;Layout.fillWidth:true;text:"SOURCE / "+deckView.portraitData.diskLabel+" · RANGE / RETAINED WINDOW · DISAPPEARANCE LEAVES A GAP" }
            }
            Section {
                id: inspector
                visible: !!s.selection
                caption: "SELECTED WORKLOAD / MEASURED HISTORY"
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
                            host.filterText = ""
                            monitor.setFilter("")
                            deckView.scrollToWorkloads()
                        }
                    }
                    Action { visible: !!s.selection && s.selection.kind === "process"; text: "DETAILS"; onClicked: host.openProcessDetails() }
                    Action { text:"CURRENTS";onClicked:deckView.scrollToTop() }
                    Action { text: "CLEAR"; onClicked: monitor.clearSelection() }
                }
                Micro { Layout.fillWidth: true; text: "CPU " + deckView.percent(s.selectedRecord ? s.selectedRecord.cpu : null) + "   ·   RSS " + deckView.number(s.selectedRecord ? s.selectedRecord.memory : null, " MiB") + "   ·   GPU MEMORY " + deckView.number(s.selectedRecord ? s.selectedRecord.gpuMemory : null, " MiB") }
                RowLayout {
                    Layout.fillWidth:true
                    Picker {
                        id:historyMetric
                        model:["CPU % of machine","RSS MiB","GPU memory MiB"]
                        Accessible.name:"Selected workload history metric"
                    }
                    Micro { Layout.fillWidth:true;text:"HISTORY / 0–"+workloadPlot.maximum.toFixed(1)+workloadPlot.unit+" · MISSING READINGS LEAVE GAPS" }
                }
                HistoryPlot {
                    id:workloadPlot
                    readonly property var values:s.selectedHistory ? s.selectedHistory[["cpu","memory","gpuMemory"][historyMetric.currentIndex]] : []
                    maximum:historyMetric.currentIndex===0 ? 100 : Math.max(1,Math.ceil(Math.max.apply(null,values.filter(v=>typeof v==="number"))/100)*100)
                    unit:historyMetric.currentIndex===0 ? "%" : " MiB"
                    Layout.fillWidth:true;Layout.preferredHeight:64
                    times:deckView.samples;labels:s.sampleLabels || []
                    traces:[{name:historyMetric.currentText,values:values,color:deckView.accent}]
                    selected:deckView.position
                    onInspected:index=>monitor.inspect(index)
                }
            }

            Section {
                id:timeline;caption:"History · CPU / RAM / GPU · 0–100%";Layout.fillWidth:true
                HistoryPlot {
                    objectName:"overviewTrace"
                    Layout.fillWidth:true;Layout.preferredHeight:32
                    times:deckView.samples;labels:s.sampleLabels || []
                    traces:[{name:"CPU",values:s.cpuHistory||[],color:deckView.accent},{name:"RAM",values:s.memoryHistory||[],color:"#d3e6f2"},{name:"GPU",values:s.gpuHistory||[],color:deckView.secondary}]
                    selected:deckView.position
                    onInspected:index=>monitor.inspect(index)
                }
                RowLayout {
                    Layout.fillWidth:true
                    Slider { id:scrub;
                        implicitHeight:32
                        background:Rectangle { x:scrub.leftPadding;y:scrub.topPadding+(scrub.availableHeight-height)/2;width:scrub.availableWidth;height:2;radius:1;color:"#263541" }
                        handle:Rectangle { x:scrub.leftPadding+scrub.visualPosition*(scrub.availableWidth-width);y:scrub.topPadding+(scrub.availableHeight-height)/2;width:4;height:14;radius:2;color:scrub.activeFocus ? deckView.accent : deckView.ink }
                        objectName:"timelineScrub";Layout.fillWidth:true;from:0;to:Math.max(0,deckView.samples.length-1);value:deckView.position;stepSize:1;enabled:deckView.samples.length>0;onMoved:monitor.inspect(Math.round(value));Accessible.name:"Inspect telemetry sample" }
                    Micro { text:(deckView.position+1)+" / "+deckView.samples.length }
                    Action { text:"SAVE";onClicked:monitor.saveWindow() }
                    Action { text:s.replaying && s.liveAvailable ? "LIVE" : "REPLAY";onClicked:s.replaying && s.liveAvailable ? monitor.goLive() : monitor.replayLatest() }
                }
            }
            Section {
                id:corePanel;objectName:"corePanel";caption:"CORE RUG / SELECTED SNAPSHOT · MACHINE CPU SHARE";Layout.fillWidth:true
                readonly property var snapshot:deckView.modelReached(corePanel) ? deckView.s : ({})
                property var knownCores:(s.cores||[]).filter(v=>typeof v==="number")
                Micro { Layout.fillWidth:true;text:"KNOWN "+corePanel.knownCores.length+" / "+(s.cores||[]).length+"   ·   MEAN "+deckView.percent(corePanel.knownCores.length ? corePanel.knownCores.reduce((a,b)=>a+b,0)/corePanel.knownCores.length : null)+"   ·   MAX "+deckView.percent(corePanel.knownCores.length ? Math.max.apply(null,corePanel.knownCores) : null) }
                GridLayout {
                    id:coreGrid;objectName:"coreGrid"
                    Layout.fillWidth:true;columns:deckView.small ? 16 : 32;columnSpacing:4;rowSpacing:4
                    Layout.preferredHeight:Math.max(0,Math.ceil((deckView.s.cores||[]).length/columns)*34-4)
                    Repeater {
                        model:(corePanel.snapshot.cores||[]).length
                        Rectangle {
                            required property int index
                            readonly property var reading:corePanel.snapshot.cores[index]
                            readonly property string identity:(corePanel.snapshot.cpuIds||[]).length===(corePanel.snapshot.cores||[]).length ? "CPU "+corePanel.snapshot.cpuIds[index] : "SLOT "+index
                            Layout.fillWidth:true;implicitHeight:30
                            color:"transparent"
                            Rectangle { width:parent.width;height:typeof reading==="number" ? 3+reading*.15 : 2;y:parent.height-height;radius:1;color:typeof reading==="number" ? Qt.rgba(deckView.accent.r,deckView.accent.g,deckView.accent.b,.25+reading/135) : "#263541" }
                            Copy { anchors.centerIn:parent;text:typeof reading==="number" ? reading.toFixed(0) : "—";font.pixelSize:11;color:deckView.muted }
                            HoverHandler { id:coreHover }
                            ToolTip.visible:coreHover.hovered;ToolTip.text:identity+" / "+deckView.percent(reading)
                        }
                    }
                }
            }
            Section {
                id:familyLedger
                caption:"WORKLOAD LEDGER / TOP RETAINED FAMILIES · CPU SHARE OF MACHINE";Layout.fillWidth:true
                readonly property var rows:deckView.modelReached(familyLedger) ? deckView.families : []
                Micro { Layout.fillWidth:true;text:"RANKED WITHIN RETAINED FAMILIES · NOT ALL SYSTEM WORK · NO CORE AFFINITY IMPLIED" }
                Item {
                    id:ledgerBody
                    Layout.fillWidth:true;Layout.preferredHeight:Math.max(0,deckView.families.length*47-9)
                    Column {
                        width:parent.width;spacing:9
                        Repeater {
                            model:familyLedger.rows.length
                            Action {
                                required property int index
                                readonly property var modelData:familyLedger.rows[index]
                                width:parent.width;height:38
                                leftAligned:true
                                text:modelData.name+" / PID "+modelData.pid+" / "+modelData.count+" MEMBERS   ·   "+deckView.percent(modelData.cpu)+" CPU   ·   Δ "+(typeof modelData.previousCpu==="number" ? (modelData.cpu-modelData.previousCpu).toFixed(1)+" pp" : "—")
                                onClicked:deckView.selectFamily(modelData)
                                Rectangle { x:1;y:parent.height-3;height:2;width:(parent.width-2)*Math.min(1,Math.max(0,modelData.cpu/100));color:deckView.accent }
                            }
                        }
                    }
                }
                Micro { visible:!deckView.families.length;text:"NO KNOWN FAMILY CPU READINGS" }
            }
            Section {
                id: directoryPanel
                caption: "WORKLOAD DIRECTORY / NAME OR PID"
                Layout.fillWidth: true
                RowLayout {
                    Layout.fillWidth: true
                    Picker {
                        id: viewPicker
                        objectName: "viewPicker"
                        model: ["Processes", "Families", "GPU processes", "Family members"]
                        currentIndex: deckView.viewMode
                        onActivated: index => {
                            if (index === 3) {
                                if (!s.selectedRecord || s.selection.kind !== "family") {
                                    currentIndex = Qt.binding(function(){return deckView.viewMode})
                                    return
                                }
                                monitor.focusFamily(s.selectedRecord.pid, s.selectedRecord.started)
                            }
                            host.viewMode = index
                        }
                    }
                    Picker {
                        id:sortPicker
                        objectName: "sortPicker"
                        model: ["CPU", "Memory", "GPU memory"]
                        currentIndex: host.sortMode
                        onActivated: index => { host.sortMode=index; monitor.setSort(index) }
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
                    Layout.preferredHeight: Math.min(7, Math.max(1, deckView.currents.directoryCount)) * 32
                    model: deckView.modelReached(directoryPanel) ? monitor.rowsModel : null
                    clip: true
                    ScrollBar.vertical: ScrollBar {}
                    delegate: Action {
                        required property var record
                        width: directory.width - 12
                        height: 32
                        leftAligned:true
                        text: record.name + " / PID " + record.pid + " / CPU " + deckView.percent(record.cpu) + " / RSS " + record.memory + " MiB"
                        onClicked: {
                            monitor.select(record.pid, record.started, deckView.viewMode === 1 ? "family" : "process")
                            deckView.scrollToInspector()
                        }
                    }
                    Micro { anchors.centerIn: parent; visible: directory.count === 0; text: "NO MATCHING WORKLOADS" }
                }
            }

            Micro { Layout.fillWidth:true;text:s.collectionError || s.notice || "";visible:text.length>0;color:deckView.warm }
            Micro { Layout.fillWidth:true;text:deckView.footerCaption }
        }
    }
}
