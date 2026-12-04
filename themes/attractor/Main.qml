import QtQuick
import QtQuick.Window
import QtQuick.Controls
import QtQuick.Layouts
import "Projection.js" as Projection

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
    property color accent: "#c7f36b"
    property color secondary: "#8fa8ff"
    property color warm: "#ff6a4d"
    property color ink: "#edf4f7"
    property color muted: "#8fa2ae"
    property color background: "#06090c"
    property int channel: 0
    property var focusedScope: null
    property bool flat: false
    Component.onCompleted: Qt.callLater(function(){flat = !host.motionEnabled || host.atlasQuality === 0})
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
    readonly property bool selectorOpen: themePicker.popup.visible || diskPicker.popup.visible || viewPicker.popup.visible || sortPicker.popup.visible || historyMetric.popup.visible
    readonly property bool motion: visible && host.visible && host.visibility !== Window.Minimized && host.motionEnabled && host.atlasQuality > 0 && !host.settingsOpen && !selectorOpen && !monitor.freshness.stale && !s.held && !s.replaying
    readonly property int viewMode: host.viewMode
    onViewModeChanged: monitor.setView(viewMode)
    function percent(v) { return typeof v === "number" ? v.toFixed(1)+"%" : "—" }
    function number(v,u) { return typeof v === "number" ? v.toFixed(1)+u : "—" }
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
        running: deckView.motion && deckView.gpuField && page.contentY < heroDeck.y + hero.height && page.contentY + page.height > heroDeck.y
        onRunningChanged: deckView.lastTick=Date.now()
        onTriggered: { var now=Date.now(); deckView.phase+=Math.min(.1,(now-deckView.lastTick)/1000); deckView.lastTick=now; deckView.frameCount++ }
    }
    Shortcut {
        sequence: "Space"; context: Qt.ApplicationShortcut; autoRepeat:false
        enabled: !host.settingsOpen && !(deckView.focusedScope && deckView.focusedScope.activeFocus) && !themePicker.activeFocus && !themePicker.popup.visible && !scrub.activeFocus && !query.activeFocus && !viewPicker.activeFocus && !diskPicker.activeFocus
        onActivated: monitor.toggleHold()
    }
    Shortcut { sequence:"Alt+1";enabled:!host.settingsOpen;onActivated:deckView.focusPlane(0) }
    Shortcut { sequence:"Alt+2";enabled:!host.settingsOpen;onActivated:deckView.focusPlane(1) }
    Shortcut { sequence:"Alt+3";enabled:!host.settingsOpen;onActivated:deckView.focusPlane(2) }
    Shortcut { sequence:"Alt+4";enabled:!host.settingsOpen;onActivated:deckView.focusPlane(3) }
    Shortcut { sequence:"Ctrl+F"; enabled:!host.settingsOpen; onActivated:{scrollToWorkloads();query.forceActiveFocus()} }
    Shortcut { sequence:"Ctrl+S"; enabled:!host.settingsOpen; onActivated:monitor.saveWindow() }
    Shortcut { sequence:"Left"; enabled:!host.settingsOpen && !deckView.selectorOpen && !sortPicker.activeFocus && !historyMetric.activeFocus && !scrub.activeFocus && !query.activeFocus && !themePicker.activeFocus && !viewPicker.activeFocus && !diskPicker.activeFocus; onActivated:monitor.step(-1) }
    Shortcut { sequence:"Right"; enabled:!host.settingsOpen && !deckView.selectorOpen && !sortPicker.activeFocus && !historyMetric.activeFocus && !scrub.activeFocus && !query.activeFocus && !themePicker.activeFocus && !viewPicker.activeFocus && !diskPicker.activeFocus; onActivated:monitor.step(1) }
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
        implicitHeight: Math.max(32, contentItem.implicitHeight + topPadding + bottomPadding)
        contentItem: Micro {
            text: button.text
            color: button.enabled ? deckView.accent : deckView.muted
            horizontalAlignment: Text.AlignHCenter
        }
        background: Rectangle {
            color: button.hovered ? Qt.rgba(deckView.accent.r, deckView.accent.g, deckView.accent.b, .12) : "#101725"
            border.color: button.activeFocus ? deckView.accent : "#253047"
            radius: 2
        }
    }
    component Section: Rectangle {
        id: section
        default property alias content: contentColumn.data
        property string caption: ""
        property color tint: deckView.accent
        implicitHeight: contentColumn.implicitHeight + 46
        color: "#0b1117"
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

    component Scope: Item {
        id: scope
        objectName:"phaseScope"+channelIndex
        property int channelIndex: 0
        readonly property var p: deckView.portraitData.planes[channelIndex]
        implicitHeight: 112
        Rectangle { anchors.fill:parent; color:deckView.channel===scope.channelIndex ? "#142019" : "#0b1117"; border.color:deckView.channel===scope.channelIndex ? deckView.tint : "#22303a" }
        Micro { x:12;y:10; text:scope.p.name; color:scope.channelIndex===3 ? deckView.secondary : deckView.accent }
        Micro { anchors.right:parent.right;anchors.rightMargin:12;y:10;width:parent.width-80;horizontalAlignment:Text.AlignRight; text:deckView.number((scope.p.points[deckView.position]||{}).x,scope.p.unit)+" / "+deckView.number((scope.p.points[deckView.position]||{}).y,"%"); color:deckView.ink }
        Canvas {
            id: mini
            x:12;y:35;width:parent.width-24;height:parent.height-47
            property var path: scope.p.points
            onPathChanged:requestPaint()
            onWidthChanged:requestPaint()
            onHeightChanged:requestPaint()
            onPaint: {
                var c=getContext("2d");c.reset();c.strokeStyle="#26343d";c.lineWidth=1
                c.strokeRect(.5,.5,width-1,height-1)
                c.strokeStyle=scope.channelIndex===3 ? deckView.secondary : deckView.accent
                c.beginPath()
                for(var i=0;i<path.length;i++) {
                    var p=path[i];if(!p.valid)continue
                    var x=p.nx*width,y=(1-p.ny)*height
                    if(p.connected)c.lineTo(x,y);else c.moveTo(x,y)
                }
                c.stroke()
                var q=path[deckView.position]
                if(q && q.valid){c.fillStyle=deckView.ink;c.beginPath();c.arc(q.nx*width,(1-q.ny)*height,2.5,0,Math.PI*2);c.fill()}
            }
            Connections { target:deckView; function onPositionChanged(){mini.requestPaint()} }
        }
        MouseArea { anchors.fill:parent;onClicked:deckView.channel=scope.channelIndex;cursorShape:Qt.PointingHandCursor }
        Accessible.role:Accessible.Button
        Accessible.name: "Show "+p.name+" phase plane"
        Accessible.onPressAction:deckView.channel=channelIndex
        activeFocusOnTab:true
        onActiveFocusChanged: { if(activeFocus)deckView.focusedScope=scope; else if(deckView.focusedScope===scope)deckView.focusedScope=null }
        Keys.onShortcutOverride:event=>{if(event.key===Qt.Key_Space || event.key===Qt.Key_Return)event.accepted=true}
        Keys.onSpacePressed:deckView.channel=channelIndex
        Keys.onReturnPressed:deckView.channel=channelIndex
        Rectangle { anchors.fill:parent;color:"transparent";border.color:deckView.accent;visible:scope.activeFocus }
    }
    Flickable {
        id:page
        objectName:"attractorPage"
        anchors.fill:parent;anchors.margins:deckView.small ? 12 : 24
        contentWidth:width;contentHeight:deck.height+20;clip:true;boundsBehavior:Flickable.StopAtBounds
        ScrollBar.vertical:ScrollBar {}
        ColumnLayout {
            id:deck;width:page.width;spacing:16
            RowLayout {
                Layout.fillWidth:true
                ColumnLayout {
                    Layout.fillWidth:true;spacing:2
                    Copy { text:"ATTRACTOR";font.pixelSize:deckView.small ? 29 : 42;font.letterSpacing:4;font.weight:Font.Light }
                    Micro { text:"ACTIVITY × PRESSURE / OPTICAL INSTRUMENT" }
                }
                ComboBox {
                    id:themePicker;objectName:"themePicker"
                    Layout.preferredWidth:deckView.small ? 180 : 210
                    model:monitor.themeChoices;textRole:"name";valueRole:"id";currentIndex:monitor.themeIndex
                    onActivated:monitor.setTheme(currentValue)
                    Accessible.name:"Theme";font.pixelSize:12
                }
            }
            RowLayout {
                Layout.fillWidth:true
                Micro { Layout.fillWidth:true;text:(s.host||"—")+" / "+(s.replaying ? "RECORDED" : s.held ? "HELD" : monitor.freshness.stale ? "STALE" : "LIVE");color:deckView.ink }
                Action { objectName:"phaseProjection";text:deckView.flat ? "FLAT 2D" : "TIME DEPTH";onClicked:deckView.flat=!deckView.flat;Accessible.name:"Toggle flat or schematic time depth" }
                Action { objectName:"phaseDetail";text:deckView.detail ? "√ SCALE ON" : "√ DETAIL";onClicked:deckView.detail=!deckView.detail;Accessible.name:"Toggle square root low load detail" }
                Action { text:s.replaying ? (s.playing ? "PAUSE" : "PLAY") : s.held ? "RESUME" : "HOLD";onClicked:monitor.toggleHold() }
            }
            GridLayout {
                id:heroDeck
                Layout.fillWidth:true;columns:deckView.small ? 1 : 4;columnSpacing:16;rowSpacing:12
                Item {
                    id:hero;objectName:"attractorHero"
                    Layout.fillWidth:true;Layout.columnSpan:deckView.small ? 1 : 3
                    Layout.preferredHeight:deckView.small ? 340 : 530
                    Layout.preferredWidth:850;clip:true
                    Rectangle { anchors.fill:parent;color:"#080e13";border.color:"#22303a" }
                    Micro { x:18;y:14;text:"01 / "+deckView.plane.name+" PHASE PORTRAIT";color:deckView.tint }
                    Micro { anchors.right:parent.right;anchors.rightMargin:18;y:14;text:deckView.gpuField ? "GPU / PHOSPHOR" : "STATIC / SOFTWARE" }
                    Item {
                        id:chamber
                        x:20;y:48;width:parent.width-40;height:parent.height-122
                        Canvas {
                            id:grid;anchors.fill:parent
                            property bool flatView:deckView.flat
                            property bool scaleDetail:deckView.detail
                            property real rangeMax:deckView.plane.xMax
                            onFlatViewChanged:requestPaint()
                            onScaleDetailChanged:requestPaint()
                            onRangeMaxChanged:requestPaint()
                            onWidthChanged:requestPaint()
                            onHeightChanged:requestPaint()
                            onPaint: {
                                var c=getContext("2d");c.reset();c.font="11px monospace"
                                function p(x,y,t){return Projection.point({nx:x,ny:y,t:t},deckView.flat,deckView.detail)}
                                function line(a,b){c.beginPath();c.moveTo(a.x*width,a.y*height);c.lineTo(b.x*width,b.y*height);c.stroke()}
                                for(var depth=0;depth<(deckView.flat ? 1 : 2);depth++) {
                                    c.strokeStyle=depth ? "#26353c" : "#15232b";c.lineWidth=1
                                    for(var i=0;i<=4;i++) {line(p(i/4,0,depth),p(i/4,1,depth));line(p(0,i/4,depth),p(1,i/4,depth))}
                                }
                                if(!deckView.flat){c.strokeStyle="#26353c";line(p(0,0,0),p(0,0,1));line(p(1,0,0),p(1,0,1));line(p(0,1,0),p(0,1,1));line(p(1,1,0),p(1,1,1))}
                                c.fillStyle="#8fa2ae"
                                for(var j=0;j<=4;j++) {
                                    var q=p(j/4,0,1);c.fillText((deckView.plane.xMax*j/4).toFixed(deckView.plane.xMax<10 ? 1 : 0),q.x*width-4,q.y*height+18)
                                    q=p(0,j/4,1);c.fillText((25*j)+"",q.x*width-29,q.y*height+4)
                                }
                            }
                        }
                        Image { id:texture;source:"image://portrait/"+deckView.portraitData.revision;visible:false;smooth:false;cache:false }
                        Loader { anchors.fill:parent;sourceComponent:deckView.gpuField ? gpuPath : staticPath }
                        Component {
                            id:gpuPath
                            ShaderEffect {
                                objectName:"attractorShader"
                                property variant source:texture
                                property real phase:deckView.phase
                                property vector2d fieldSize:Qt.vector2d(width,height)
                                property real plane:deckView.channel
                                property real count:deckView.portraitData.count
                                property real flatView:deckView.flat ? 1 : 0
                                property real detail:deckView.detail ? 1 : 0
                                property color tint:deckView.tint
                                mesh:GridMesh { resolution:Qt.size(119,2) }
                                vertexShader:"path.vert.qsb";fragmentShader:"path.frag.qsb"
                                onStatusChanged:if(status===ShaderEffect.Error)deckView.shaderFailed=true
                            }
                        }
                        Component {
                            id:staticPath
                            Canvas {
                                property var path:deckView.points
                                property bool flatView:deckView.flat
                                property bool scaleDetail:deckView.detail
                                onPathChanged:requestPaint()
                                onFlatViewChanged:requestPaint()
                                onScaleDetailChanged:requestPaint()
                                onWidthChanged:requestPaint()
                                onHeightChanged:requestPaint()
                                onPaint:{
                                    var c=getContext("2d");c.reset();c.strokeStyle=deckView.tint;c.lineWidth=1.5;c.beginPath()
                                    for(var i=0;i<path.length;i++){var p=path[i];if(!p.valid)continue;var q=deckView.xy(p);if(p.connected)c.lineTo(q.x*width,q.y*height);else c.moveTo(q.x*width,q.y*height)}c.stroke()
                                }
                            }
                        }
                        Canvas {
                            id:isolatedPoints
                            anchors.fill:parent
                            property var path:deckView.points
                            property bool flatView:deckView.flat
                            property bool scaleDetail:deckView.detail
                            onPathChanged:requestPaint()
                            onFlatViewChanged:requestPaint()
                            onScaleDetailChanged:requestPaint()
                            onWidthChanged:requestPaint()
                            onHeightChanged:requestPaint()
                            onPaint: {
                                var c=getContext("2d");c.reset();c.fillStyle=deckView.tint
                                for(var i=0;i<path.length;i++) {
                                    var p=path[i]
                                    if(!p.valid || p.connected || (i+1<path.length && path[i+1].connected))continue
                                    var q=deckView.xy(p);c.beginPath();c.arc(q.x*width,q.y*height,1.5,0,Math.PI*2);c.fill()
                                }
                            }
                        }
                        Rectangle {
                            objectName:"selectedPhasePoint"
                            visible:deckView.selected.valid
                            x:deckView.xy(deckView.selected).x*chamber.width-5
                            y:deckView.xy(deckView.selected).y*chamber.height-5
                            width:10;height:10;radius:5;color:deckView.ink;border.width:2;border.color:deckView.tint
                            Rectangle { anchors.centerIn:parent;width:22;height:22;radius:11;color:"transparent";border.color:deckView.tint;opacity:.35 }
                        }
                        MouseArea {
                            anchors.fill:parent
                            hoverEnabled:true
                            property int nearest:-1
                            function find(x,y){var best=-1,d=64;for(var i=0;i<deckView.points.length;i++){var p=deckView.points[i];if(!p.valid)continue;var q=deckView.xy(p);var dx=q.x*width-x,dy=q.y*height-y,dd=dx*dx+dy*dy;if(dd<=d){d=dd;best=i}}return best}
                            onPositionChanged:mouse=>nearest=find(mouse.x,mouse.y)
                            onExited:nearest=-1
                            onClicked:mouse=>{var i=find(mouse.x,mouse.y);if(i>=0)monitor.inspect(i)}
                            ToolTip.visible:containsMouse && nearest>=0
                            ToolTip.text:nearest>=0 ? "Sample "+(nearest+1)+" / "+(s.sampleLabels||[])[nearest]+" · click to inspect" : ""
                        }
                        Micro { x:4;y:0;text:"Y / "+deckView.plane.yLabel.toUpperCase()+" %";font.pixelSize:11 }
                    }
                    Column {
                        x:18;anchors.bottom:parent.bottom;anchors.bottomMargin:14;width:parent.width-36;spacing:5
                        Micro { width:parent.width;text:"X / "+deckView.plane.xLabel.toUpperCase()+" "+deckView.plane.unit+"  ·  "+(deckView.detail ? "√ SCALE" : "LINEAR")+"  ·  "+(deckView.flat ? "FLAT 2D" : "DEPTH = AGE / SCHEMATIC");color:deckView.ink }
                        Micro { width:parent.width;text:deckView.channel===3 ? "GPU OCCUPANCY · NOT A PRESSURE MEASURE" : "Y ≈ 10 s AVERAGE / X INTERVAL · LOOPS CAN REFLECT AVERAGING LAG" }
                        Micro { width:parent.width;text:"GLINT DECORATIVE · POINTS MEASURED · "+deckView.portraitData.count+" SAMPLES" }
                    }
                }
                GridLayout {
                    objectName:"phaseScopeRail"
                    Layout.fillWidth:true;Layout.preferredWidth:250
                    columns:deckView.small ? 2 : 1;columnSpacing:8;rowSpacing:8
                    Repeater { id:scopeRepeater;model:4;Scope { required property int index;channelIndex:index;Layout.fillWidth:true;Layout.preferredHeight:deckView.small ? 105 : 126 } }
                }
            }
            Section {
                caption:"SELECTED SAMPLE / "+(s.time || "—")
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
                    ComboBox {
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
                id:timeline;caption:"HISTORY FILM / CPU · RAM · GPU / 0–100%";Layout.fillWidth:true
                HistoryPlot {
                    objectName:"overviewTrace"
                    Layout.fillWidth:true;Layout.preferredHeight:62
                    times:deckView.samples;labels:s.sampleLabels || []
                    traces:[{name:"CPU",values:s.cpuHistory||[],color:deckView.accent},{name:"RAM",values:s.memoryHistory||[],color:"#d3e6f2"},{name:"GPU",values:s.gpuHistory||[],color:deckView.secondary}]
                    selected:deckView.position
                    onInspected:index=>monitor.inspect(index)
                }
                RowLayout {
                    Layout.fillWidth:true
                    Slider { id:scrub;objectName:"timelineScrub";Layout.fillWidth:true;from:0;to:Math.max(0,deckView.samples.length-1);value:deckView.position;stepSize:1;enabled:deckView.samples.length>0;onMoved:monitor.inspect(Math.round(value));Accessible.name:"Inspect telemetry sample" }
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
                            Layout.fillWidth:true;implicitHeight:24
                            color:typeof reading==="number" ? Qt.rgba(deckView.accent.r,deckView.accent.g,deckView.accent.b,.09+reading/115) : "#172129"
                            Copy { anchors.centerIn:parent;text:typeof reading==="number" ? reading.toFixed(0) : "—";font.pixelSize:11;color:typeof reading==="number" && reading>65 ? "#06090c" : deckView.ink }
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
                    ComboBox {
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
                    ComboBox {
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
                    ComboBox {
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
            Micro { Layout.fillWidth:true;text:"DESIGNED IN DISCUSSION / CODEX × CLAUDE × OPENCODE" }
        }
    }
}
