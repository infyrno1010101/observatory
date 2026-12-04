import QtQuick
import QtQuick.Window
import QtQuick.Controls
import QtQuick.Layouts
import "Projection.js" as Projection
import "LightfoldGeometry.js" as LightGeometry

Item {
    id: deckView
    objectName: "attractorRoot"
    required property var host
    readonly property string layoutIdentity: "attractor"
    readonly property var s: monitor.orbitState
    readonly property var portraitData: portrait.state
    readonly property var samples: s.sampleTimes || []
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
    readonly property bool selectorOpen: mappingInfo.visible || themePicker.popup.visible || diskPicker.popup.visible || viewPicker.popup.visible || sortPicker.popup.visible || historyMetric.popup.visible
    readonly property bool motion: visible && host.visible && host.visibility !== Window.Minimized && host.motionEnabled && host.atlasQuality > 0 && !host.settingsOpen && !selectorOpen && !monitor.freshness.stale && !s.held && !s.replaying
    readonly property int viewMode: host.viewMode
    onViewModeChanged: monitor.setView(viewMode)
    function percent(v) { return typeof v === "number" ? v.toFixed(1)+"%" : "—" }
    function number(v,u) { return typeof v === "number" ? v.toFixed(1)+u : "—" }
    function reading(index) { return portraitData.planes[index].points[position] || ({x:null,y:null,nx:0,ny:0}) }
    function has(value) { return typeof value === "number" && isFinite(value) }
    function normal(value) { return has(value) ? Math.max(0,Math.min(1,value/100)) : 0 }
    readonly property vector4d sceneReadings:Qt.vector4d(normal(reading(0).x),normal(reading(1).x),normal(reading(3).x),normal(reading(0).y))
    readonly property vector4d sceneKnown:Qt.vector4d(has(reading(0).x)?1:0,has(reading(1).x)?1:0,has(reading(3).x)?1:0,has(reading(0).y)?1:0)
    function focusPlane(index) { channel=index; var control=scopeRepeater.itemAt(index); if(control)control.forceActiveFocus() }
    function xy(p) { return Projection.point(p, flat, detail) }
    function selectFamily(row) { monitor.select(row.pid,row.started,"family"); scrollToInspector() }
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
    Timer {
        objectName: "futureMotionTimer"
        interval: host.atlasQuality === 2 ? 17 : 50
        repeat: true
        running: deckView.motion && deckView.gpuField && page.contentY < hero.y + hero.height && page.contentY + page.height > hero.y
        onRunningChanged: deckView.lastTick=Date.now()
        onTriggered: { var now=Date.now(); deckView.phase+=Math.min(.1,(now-deckView.lastTick)/1000); deckView.lastTick=now; deckView.frameCount++ }
    }
    Shortcut {
        sequence: "Space"; context: Qt.ApplicationShortcut; autoRepeat:false
        enabled: !host.settingsOpen && !deckView.selectorOpen && !sortPicker.activeFocus && !historyMetric.activeFocus && !(deckView.focusedScope && deckView.focusedScope.activeFocus) && !themePicker.activeFocus && !themePicker.popup.visible && !scrub.activeFocus && !query.activeFocus && !viewPicker.activeFocus && !diskPicker.activeFocus
        onActivated: monitor.toggleHold()
    }
    Shortcut { sequence:"Alt+1";enabled:!host.settingsOpen;onActivated:deckView.focusPlane(0) }
    Shortcut { sequence:"Alt+2";enabled:!host.settingsOpen;onActivated:deckView.focusPlane(1) }
    Shortcut { sequence:"Alt+3";enabled:!host.settingsOpen;onActivated:deckView.focusPlane(2) }
    Shortcut { sequence:"Alt+4";enabled:!host.settingsOpen;onActivated:deckView.focusPlane(3) }
    Shortcut { sequence:"Alt+P";enabled:!host.settingsOpen && !deckView.selectorOpen;onActivated:deckView.precisionMode=!deckView.precisionMode }
    Shortcut { sequence:"Ctrl+F"; enabled:!host.settingsOpen; onActivated:{scrollToWorkloads();query.forceActiveFocus()} }
    Shortcut { sequence:"Ctrl+S"; enabled:!host.settingsOpen; onActivated:monitor.saveWindow() }
    Shortcut { sequence:"Left"; enabled:!host.settingsOpen && !deckView.selectorOpen && !sortPicker.activeFocus && !historyMetric.activeFocus && !scrub.activeFocus && !query.activeFocus && !themePicker.activeFocus && !viewPicker.activeFocus && !diskPicker.activeFocus; onActivated:monitor.step(-1) }
    Shortcut { sequence:"Right"; enabled:!host.settingsOpen && !deckView.selectorOpen && !sortPicker.activeFocus && !historyMetric.activeFocus && !scrub.activeFocus && !query.activeFocus && !themePicker.activeFocus && !viewPicker.activeFocus && !diskPicker.activeFocus; onActivated:monitor.step(1) }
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
        parent:Overlay.overlay;anchors.centerIn:parent;width:Math.min(440,host.width-40);padding:22;focus:true
        background:Rectangle { radius:20;color:"#101923";border.color:"#2a3946" }
        contentItem:ColumnLayout {
            spacing:14
            Copy { text:"Lightfold";font.pixelSize:24 }
            Copy { Layout.fillWidth:true;elide:Text.ElideNone;wrapMode:Text.WordWrap;text:"The sculpture is schematic. Its slow movement and white sweeps are decorative and continue at idle. CPU adds ice light; RAM changes the ribbon width within ±12%; GPU adds a violet edge. CPU PSI ≥10% adds amber. Missing inputs skip their measured accent.";font.pixelSize:13 }
            Copy { Layout.fillWidth:true;elide:Text.ElideNone;wrapMode:Text.WordWrap;text:"Use Precision for measured coordinates, units and gaps. The history strip selects exact samples. No ribbon represents a core or workload.";font.pixelSize:13;color:deckView.muted }
            Action { text:"Close";onClicked:mappingInfo.close();Layout.alignment:Qt.AlignRight }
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
                Copy { Layout.fillWidth:true;text:"Attractor";font.pixelSize:deckView.small ? 23 : 27;font.letterSpacing:.3;font.weight:Font.Light }
                Picker { id:themePicker;objectName:"themePicker";Layout.preferredWidth:deckView.small ? 180 : 210;model:monitor.themeChoices;textRole:"name";valueRole:"id";currentIndex:monitor.themeIndex;onActivated:monitor.setTheme(currentValue);Accessible.name:"Theme" }
            }
            RowLayout {
                Layout.fillWidth:true;spacing:4
                RowLayout {
                    objectName:"phaseScopeRail"
                    Layout.fillWidth:true;spacing:0
                    Repeater { id:scopeRepeater;model:4;Scope { required property int index;channelIndex:index;Layout.fillWidth:true;Layout.maximumWidth:115 } }
                }
                Action { id:precisionButton;objectName:"precisionToggle";text:deckView.precisionMode ? "Lightfold" : "Precision";checked:deckView.precisionMode;onClicked:deckView.precisionMode=!deckView.precisionMode;Accessible.name:"Toggle Precision view";ToolTip.visible:hovered;ToolTip.text:"Measured phase portrait · Alt+P" }
            }
            Item {
                id:hero;objectName:"attractorHero"
                Layout.fillWidth:true;Layout.preferredHeight:deckView.small ? 300 : 440
                clip:true
                Item {
                    id:scene
                    anchors.fill:parent;visible:!deckView.precisionMode
                    Item {
                        id:sculpture;x:parent.width*(deckView.small ? .24 : .23);width:parent.width-x;height:parent.height
                        Loader { anchors.fill:parent;sourceComponent:deckView.gpuField ? foldGpu : foldStatic }
                        Component {
                            id:foldGpu
                            Lightfold { phase:deckView.phase;readings:deckView.sceneReadings;known:deckView.sceneKnown;onStatusChanged:if(status===ShaderEffect.Error)deckView.shaderFailed=true }
                        }
                        Component {
                            id:foldStatic
                            Canvas {
                                property vector4d readings:deckView.sceneReadings
                                property vector4d known:deckView.sceneKnown
                                onReadingsChanged:requestPaint()
                                onKnownChanged:requestPaint()
                                onWidthChanged:requestPaint()
                                onHeightChanged:requestPaint()
                                onPaint:{
                                    var c=getContext("2d");c.reset()
                                    for(var strand=0;strand<64;strand++){
                                        var v=strand/63*2-1
                                        c.strokeStyle="rgba(185,215,229,"+(.15+.16*Math.abs(v)+readings.x*known.x*.10)+")";c.lineWidth=1.2;c.beginPath()
                                        for(var step=0;step<=64;step++){
                                            var q=LightGeometry.point(step/64,v,width,height,0,readings.y,known.y>0)
                                            if(!step)c.moveTo(q.x,q.y);else c.lineTo(q.x,q.y)
                                        }c.stroke()
                                    }
                                    if(known.z>0 && readings.z>0){c.strokeStyle="rgba(166,181,255,"+(.25*readings.z)+")";c.lineWidth=2;c.beginPath();for(var j=0;j<=64;j++){var r=LightGeometry.point(j/64,1,width,height,0,readings.y,known.y>0);if(j)c.lineTo(r.x,r.y);else c.moveTo(r.x,r.y)}c.stroke()}
                                    if(known.w>0 && readings.w>=.1){c.strokeStyle="#ffbd73";c.lineWidth=1;c.beginPath();for(var k=0;k<=64;k++){var a=LightGeometry.point(k/64,-1,width,height,0,readings.y,known.y>0);if(k)c.lineTo(a.x,a.y);else c.moveTo(a.x,a.y)}c.stroke()}
                                }
                            }
                        }
                    }
                    Column {
                        x:0;y:deckView.small ? 30 : 54;width:parent.width*(deckView.small ? .30 : .31);spacing:deckView.small ? 10 : 14
                        Copy { width:parent.width;text:deckView.channel===2 ? "Storage / "+deckView.portraitData.diskLabel : ["Processor","Memory","Storage","Graphics"][deckView.channel];color:deckView.muted;font.pixelSize:12 }
                        Copy { width:parent.width;text:deckView.has(deckView.selected.x) ? deckView.selected.x.toFixed(1)+(deckView.channel===2 ? "" : "%") : "—";font.family:"sans-serif";font.weight:Font.Light;font.pixelSize:deckView.small ? 36 : 66;color:deckView.ink }
                        Copy { width:parent.width;text:(deckView.channel===2 ? "MiB/s · " : "")+["CPU PSI avg10 ","Memory PSI avg10 ","I/O PSI avg10 ","VRAM "][deckView.channel]+deckView.percent(deckView.selected.y);color:deckView.channel!==3 && deckView.has(deckView.selected.y) && deckView.selected.y>=10 ? deckView.warm : deckView.muted;font.pixelSize:12 }
                        Item { width:1;height:deckView.small ? 2 : 16 }
                        Row { spacing:18
                            Column { spacing:4;Copy{text:"RAM";font.pixelSize:11;color:deckView.muted}Copy{text:deckView.percent(deckView.reading(1).x);font.pixelSize:deckView.small ? 18 : 24;color:"#b5dbd9"} }
                            Column { spacing:4;Copy{text:"GPU";font.pixelSize:11;color:deckView.muted}Copy{text:deckView.percent(deckView.reading(3).x);font.pixelSize:deckView.small ? 18 : 24;color:deckView.secondary} }
                        }
                        Copy { visible:deckView.channel!==0;width:parent.width;text:"CPU PSI "+deckView.percent(deckView.reading(0).y);font.pixelSize:11;color:deckView.has(deckView.reading(0).y) && deckView.reading(0).y>=10 ? deckView.warm : deckView.muted }
                    }
                    Micro { anchors.right:parent.right;anchors.bottom:parent.bottom;visible:!deckView.gpuField;text:"Static light · software";font.pixelSize:11 }
                }
                PrecisionField { anchors.fill:parent;view:deckView;visible:deckView.precisionMode }
            }
            RowLayout {
                Layout.fillWidth:true
                Action { objectName:"mappingDisclosure";visible:!deckView.precisionMode;text:"Schematic light · measured readings";onClicked:mappingInfo.open();ToolTip.visible:hovered;ToolTip.text:"CPU adds ice light · RAM sets width ±12% · GPU adds violet · CPU PSI ≥10% adds amber. Click for details." }
                Action { objectName:"phaseProjection";visible:deckView.precisionMode;text:deckView.flat ? "Flat 2D" : "Time depth";onClicked:deckView.flat=!deckView.flat }
                Action { objectName:"phaseDetail";visible:deckView.precisionMode;text:deckView.detail ? "√ scale on" : "√ detail";onClicked:deckView.detail=!deckView.detail }
                Item { Layout.fillWidth:true }
                Micro { visible:!deckView.small;text:(s.samples||0)+" samples · "+(s.time||"—") }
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
                id:corePanel;caption:"CORE RUG / SELECTED SNAPSHOT · MACHINE CPU SHARE";Layout.fillWidth:true
                property var knownCores:(s.cores||[]).filter(v=>typeof v==="number")
                Micro { Layout.fillWidth:true;text:"KNOWN "+corePanel.knownCores.length+" / "+(s.cores||[]).length+"   ·   MEAN "+deckView.percent(corePanel.knownCores.length ? corePanel.knownCores.reduce((a,b)=>a+b,0)/corePanel.knownCores.length : null)+"   ·   MAX "+deckView.percent(corePanel.knownCores.length ? Math.max.apply(null,corePanel.knownCores) : null) }
                GridLayout {
                    Layout.fillWidth:true;columns:deckView.small ? 16 : 32;columnSpacing:4;rowSpacing:4
                    Repeater {
                        model:(s.cores||[]).length
                        Rectangle {
                            required property int index
                            readonly property var reading:s.cores[index]
                            readonly property string identity:(s.cpuIds||[]).length===(s.cores||[]).length ? "CPU "+s.cpuIds[index] : "SLOT "+index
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
                caption:"WORKLOAD LEDGER / TOP RETAINED FAMILIES · CPU SHARE OF MACHINE";Layout.fillWidth:true
                Micro { Layout.fillWidth:true;text:"RANKED WITHIN RETAINED FAMILIES · NOT ALL SYSTEM WORK · NO CORE AFFINITY IMPLIED" }
                Repeater {
                    model:deckView.families
                    Action {
                        required property var modelData
                        Layout.fillWidth:true;implicitHeight:38
                        leftAligned:true
                        text:modelData.name+" / PID "+modelData.pid+" / "+modelData.count+" MEMBERS   ·   "+deckView.percent(modelData.cpu)+" CPU   ·   Δ "+(typeof modelData.previousCpu==="number" ? (modelData.cpu-modelData.previousCpu).toFixed(1)+" pp" : "—")
                        onClicked:deckView.selectFamily(modelData)
                        Rectangle { x:1;y:parent.height-3;height:2;width:(parent.width-2)*Math.min(1,Math.max(0,modelData.cpu/100));color:deckView.accent }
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
                                    currentIndex = deckView.viewMode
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
                    Layout.preferredHeight: Math.min(7, Math.max(1, count)) * 32
                    model: monitor.rowsModel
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

            Micro { Layout.fillWidth:true;text:s.collectionError || s.notice || "";visible:text.length>0;color:deckView.warm }
            Micro { Layout.fillWidth:true;text:"Lightfold · Codex × Claude × OpenCode" }
        }
    }
}
