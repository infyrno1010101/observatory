import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: win
    required property var host
    readonly property string layoutIdentity:'observatory-grid'
    property var s: monitor.uiState
    property var paletteData: s.theme.colors
    property color ink: paletteData.text
    property color muted: paletteData.muted
    property color accent: paletteData.accent
    property bool compact: host.compact
    property bool narrow: width < 1180
    property int gap: compact ? 12 : 18
    property int navigationIndex:0
    readonly property int preset:host.layoutPreset
    property url instrumentSource:''
    property bool layoutReady:false
    Component.onCompleted:{instrumentSource=s.theme.instrumentUrl;layoutReady=true}
    onPresetChanged:{if(layoutReady){if(focusActive)focusDialog.close();Qt.callLater(function(){win.scrollToTop()})}}
    property var focusedContent:null
    property var focusOrigin:null
    property var returnFocus:null
    property real focusScrollY:0
    readonly property bool focusActive:focusedContent!==null
    function expandPanel(content,title){
        if(focusActive)return
        focusScrollY=page.contentItem.contentY
        returnFocus=host.activeFocusItem
        focusOrigin=content.parent
        focusedContent=content
        focusTitle.text=title
        content.parent=focusStage
        focusDialog.open()
    }
    function restorePanel(){
        if(!focusedContent)return
        focusedContent.parent=focusOrigin
        focusedContent=null;focusOrigin=null
        if(returnFocus)returnFocus.forceActiveFocus()
        returnFocus=null
        Qt.callLater(function(){page.contentItem.contentY=focusScrollY})
    }
    property var selected: s.selection || null
    property var selectedNow: s.selectedRecord || null
    property string query: ""
    property int sortMode: host.sortMode
    property int viewMode: host.viewMode
    onViewModeChanged: monitor.setView(viewMode)
    onSortModeChanged: monitor.setSort(sortMode)
    function networkRate(value){if(typeof value!=='number')return '—';if(value<1/1024)return (value*1048576).toFixed(0)+' B/s';if(value<1)return (value*1024).toFixed(1)+' KiB/s';return value.toFixed(2)+' MiB/s'}
    function numberOrDash(value, suffix) { return typeof value === 'number' ? value+suffix : '—' }
    function maxValue(values) { var m=1;for(var i=0;i<values.length;i++)if(typeof values[i]==='number')m=Math.max(m,values[i]);return m*1.15 }
    function choose(row) { monitor.select(row.pid,row.started,win.viewMode===1 ? 'family' : 'process') }
    function inspectorText() {
        if(!selectedNow)return selected ? 'Not retained at this moment; gaps stay unknown.' : 'Select a workload to trace its resource history.'
        var p=selectedNow
        return 'PID '+p.pid+' · '+p.user+'\nCPU '+p.cpu+'% · RSS '+p.memory+' MiB\nGPU memory '+numberOrDash(p.gpuMemory,' MiB')+(selected && selected.kind==='family' ? '\n'+p.count+' processes · ancestry heuristic\nRSS sum includes shared pages · '+p.gpuKnown+' GPU-reported members' : '\n'+'NVML process memory across all reported GPUs')
    }
    function revealPanel(panel) {
        var target=panel.mapToItem(dashboard,0,0).y
        page.contentItem.contentY=Math.max(0,Math.min(target,page.contentItem.contentHeight-page.contentItem.height))
    }
    function updateNavigation(){
        if(focusActive || !layoutReady)return
        var y=page.contentItem.contentY
        if(y<20){navigationIndex=0;return}
        var marker=y+page.contentItem.height*.5
        var entries=[{item:timelinePanel,index:1},{item:workloadPanel,index:2},{item:inspectorPanel,index:3},{item:ioPanels,index:4}]
        var best=-1,index=0
        for(var i=0;i<entries.length;i++){
            var position=entries[i].item.mapToItem(dashboard,0,0).y
            if(position<=marker && (position>best+1 || (Math.abs(position-best)<=1 && entries[i].index===navigationIndex))){best=position;index=entries[i].index}
        }
        navigationIndex=index
    }
    Connections { target:page.contentItem;function onContentYChanged(){win.updateNavigation()} }
    function scrollToWorkloads() { revealPanel(workloadPanel) }
    function scrollToInspector() { revealPanel(inspectorPanel) }
    function scrollToChart() { revealPanel(timelinePanel) }
    function scrollToIO() { revealPanel(ioPanels) }
    function scrollToTop() { page.contentItem.contentY=0 }
    Rectangle { anchors.fill:parent;color:win.paletteData.background
        Canvas {
            anchors.fill:parent
            onWidthChanged:requestPaint()
            onHeightChanged:requestPaint()
            onPaint:{var c=getContext('2d');c.reset();c.strokeStyle='#111e2d';c.lineWidth=.5;for(var x=0;x<width;x+=48){c.beginPath();c.moveTo(x,0);c.lineTo(x,height);c.stroke()}for(var y=0;y<height;y+=48){c.beginPath();c.moveTo(0,y);c.lineTo(width,y);c.stroke()}}
        }
    }
    Shortcut { context:Qt.ApplicationShortcut; sequence: 'Space'; enabled:!host.settingsOpen && !explanationDialog.visible &&  !filter.activeFocus && !themePicker.activeFocus && !viewPicker.activeFocus && !sortPicker.activeFocus && !ioPanels.keyboardBusy; onActivated: monitor.toggleHold() }
    Shortcut { context:Qt.ApplicationShortcut; sequence: 'Left'; enabled:!host.settingsOpen && !explanationDialog.visible &&  !filter.activeFocus && !themePicker.activeFocus && !viewPicker.activeFocus && !sortPicker.activeFocus && !ioPanels.keyboardBusy; onActivated: monitor.step(-1) }
    Shortcut { context:Qt.ApplicationShortcut; sequence: 'Right'; enabled:!host.settingsOpen && !explanationDialog.visible &&  !filter.activeFocus && !themePicker.activeFocus && !viewPicker.activeFocus && !sortPicker.activeFocus && !ioPanels.keyboardBusy; onActivated: monitor.step(1) }
    Shortcut { context:Qt.ApplicationShortcut; enabled:!host.settingsOpen && !explanationDialog.visible; sequence: 'Ctrl+S'; onActivated: monitor.saveWindow() }
    Shortcut { context:Qt.ApplicationShortcut; enabled:!host.settingsOpen && !explanationDialog.visible; sequence: 'Ctrl+F'; onActivated:{host.viewMode=0;if(focusActive && focusedContent!==workloadContent){focusDialog.close();Qt.callLater(function(){win.scrollToWorkloads();filter.forceActiveFocus()})}else{if(!focusActive)win.scrollToWorkloads();filter.forceActiveFocus()}} }
    Shortcut { context:Qt.ApplicationShortcut; enabled:!host.settingsOpen && !explanationDialog.visible; sequence: 'Ctrl+D'; onActivated: host.compact=!host.compact }

    component StatusBadge:Rectangle {
        id:badge
        property string text:''
        property color tint:win.accent
        implicitWidth:badgeText.implicitWidth+28;implicitHeight:26;radius:3
        color:Qt.rgba(tint.r,tint.g,tint.b,.07);border.color:Qt.rgba(tint.r,tint.g,tint.b,.35)
        Rectangle { x:8;anchors.verticalCenter:parent.verticalCenter;width:3;height:3;color:badge.tint }
        Text { id:badgeText;x:17;anchors.verticalCenter:parent.verticalCenter;text:badge.text;color:badge.tint;font.pixelSize:9;font.letterSpacing:.7 }
    }
    component ExplainedReading:ColumnLayout {
        id:reading
        property string title:''
        property string readingValue:''
        property string explanation:''
        Layout.fillWidth:true;spacing:6
        Caption { text:reading.title;font.pixelSize:9 }
        LabelText { text:reading.readingValue;font.pixelSize:24 }
        ToolButton {
            id:help;text:'ⓘ  What this measures';padding:0;focusPolicy:Qt.StrongFocus
            contentItem:Text { text:help.text;color:help.activeFocus || help.hovered ? win.accent:win.muted;font.pixelSize:10 }
            background:Rectangle { color:'transparent';border.width:help.activeFocus ? 1:0;border.color:win.accent }
            onClicked:explanationDialog.show(reading.title,reading.explanation)
            ToolTip.visible:hovered;ToolTip.text:reading.explanation
            Accessible.name:'Explain '+reading.title
        }
    }
    component Caption: Text { textFormat: Text.PlainText; color: win.muted; font.pixelSize: 11; font.letterSpacing: 1.4 }
    component LabelText: Text { textFormat: Text.PlainText; color: win.ink; font.pixelSize: 14 }
    component Action: Button {
        id: action
        contentItem: Text { text: action.text; color: action.enabled ? win.accent : win.muted; font.pixelSize: 12; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
        background:Rectangle {
            color:action.down ? '#25475a':action.hovered ? '#1c3545':win.paletteData.surface;radius:5;border.color:action.activeFocus || action.hovered ? win.accent:win.paletteData.line
            Rectangle { anchors.bottom:parent.bottom;anchors.horizontalCenter:parent.horizontalCenter;width:parent.width-18;height:1;color:win.accent;opacity:action.hovered ? .8:.15 }
        }
        padding: win.compact ? 9 : 12
    }
    component Picker: ComboBox {
        id: picker
        leftPadding: 12; rightPadding: 28; topPadding: win.compact ? 8 : 10; bottomPadding: topPadding
        font.pixelSize: 12
        background: Rectangle { color: picker.hovered ? win.paletteData.raised : win.paletteData.surface; radius: 8; border.color: picker.activeFocus ? win.accent : win.paletteData.line }
        contentItem: Text { text: picker.displayText; color: win.ink; font: picker.font; verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight }
        indicator: Text { x: picker.width-20; anchors.verticalCenter: parent.verticalCenter; text: '⌄'; color: win.muted; font.pixelSize: 14 }
        palette.button: win.paletteData.surface; palette.buttonText: win.ink; palette.text: win.ink; palette.base: win.paletteData.surface; palette.highlight: win.paletteData.raised; palette.highlightedText: win.accent
    }
    component Panel:Rectangle {
        color:'transparent';radius:3;border.width:0
        TechFrame { anchors.fill:parent;tint:win.accent;line:win.paletteData.line }
        Rectangle { x:parent.width-24;y:0;width:6;height:1;color:win.paletteData.secondary;opacity:.6 }
        Rectangle { x:16;y:parent.height-1;width:parent.width-32;height:1;color:'#1d3045' }
    }
    component Metric: Item {
        id: metric
        property string heading
        property string value
        property string detail
        property real amount: 0
        property color tint: win.accent
        property var history:[]
        Layout.fillWidth: true; Layout.preferredHeight: win.compact ? 160 : 186
        Loader { anchors.fill: parent; source: win.instrumentSource
            onLoaded: {
                item.heading=Qt.binding(function(){return metric.heading});item.value=Qt.binding(function(){return metric.value})
                item.detail=Qt.binding(function(){return metric.detail});item.amount=Qt.binding(function(){return metric.amount})
                item.tint=Qt.binding(function(){return metric.tint});item.tokens=Qt.binding(function(){return win.paletteData})
                item.dense=Qt.binding(function(){return win.compact});item.history=Qt.binding(function(){return metric.history});item.sampleTimes=Qt.binding(function(){return win.s.sampleTimes || []})
            }
        }
    }
    RowLayout { anchors.fill: parent; spacing: 0
        Rectangle { Layout.preferredWidth: win.narrow ? 60 : 82; Layout.fillHeight: true; color: win.paletteData.background; border.color: win.paletteData.line
            Column { anchors.top:parent.top;anchors.topMargin:22;width:parent.width;spacing:18
                Text { anchors.horizontalCenter:parent.horizontalCenter;text:'◈';color:win.accent;font.pixelSize:30 }
                Rectangle { width:24;height:1;anchors.horizontalCenter:parent.horizontalCenter;color:win.paletteData.line }
                Repeater { model:[{code:'01',name:'Overview'},{code:'02',name:'Signals'},{code:'03',name:'Workloads'},{code:'04',name:'Inspector'},{code:'05',name:'Storage & network'}]
                    Button {
                        id:nav;required property var modelData;required property int index
                        width:parent.width-12;height:54;anchors.horizontalCenter:parent.horizontalCenter
                        contentItem:Column { spacing:5
                            Text { anchors.horizontalCenter:parent.horizontalCenter;text:nav.modelData.code;color:nav.hovered || nav.activeFocus || win.navigationIndex===index ? win.accent:win.muted;font.family:'monospace';font.pixelSize:12 }
                            Text { anchors.horizontalCenter:parent.horizontalCenter;text:nav.modelData.name==='Overview' ? 'SYS':nav.modelData.name==='Signals' ? 'SIG':nav.modelData.name==='Workloads' ? 'TASK':index===4 ? 'I/O':'TRACE';color:win.muted;font.pixelSize:8;font.letterSpacing:.8 }
                        }
                        background:Rectangle { radius:6;color:nav.hovered || win.navigationIndex===index ? win.paletteData.raised:'transparent';border.width:nav.activeFocus ? 1:0;border.color:win.accent }
                        onClicked:{win.navigationIndex=index;if(index===0)win.scrollToTop();else if(index===1)win.scrollToChart();else if(index===2)win.scrollToWorkloads();else if(index===3)win.scrollToInspector();else win.scrollToIO()}
                        Accessible.name:modelData.name
                        ToolTip.visible:hovered;ToolTip.text:modelData.name
                    }
                }
            }
            Text { anchors.bottom:parent.bottom;anchors.bottomMargin:24;anchors.horizontalCenter:parent.horizontalCenter;text:'LOCAL';color:win.muted;font.pixelSize:8;font.letterSpacing:1 }
        }
        ScrollView {
            id: page; objectName: 'dashboardScroll'; Layout.fillWidth: true; Layout.fillHeight: true
            contentWidth: availableWidth; clip: true
            ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
            GridLayout {
                columns:1
                id: dashboard
                width: page.availableWidth
                rowSpacing:win.gap;columnSpacing:0
                Item { Layout.row:0;Layout.preferredHeight: win.compact ? 4 : 8 }
                GridLayout {
                    Layout.row:1;Layout.fillWidth: true; Layout.leftMargin: win.gap; Layout.rightMargin: win.gap; columns: win.narrow ? 1 : 2; columnSpacing: 20; rowSpacing: 12
                    ColumnLayout { Layout.fillWidth:true;spacing: 4
                        Caption { text: s.replaying ? 'RECORDED SESSION / OFFLINE DATA' : 'MACHINE INTELLIGENCE  /  LOCAL TELEMETRY' }
                        Text { text:'OBSERVATORY';color:win.ink;font.pixelSize:win.compact ? 28 : 36;font.weight:Font.Light;font.letterSpacing:4 }
                    }
                    RowLayout { Layout.alignment: Qt.AlignRight; Layout.fillWidth: true; spacing: 10
                        Rectangle { width:6;height:6;radius:3;color:s.replaying ? win.paletteData.secondary : s.held ? '#ffcd83' : win.accent }
                        Caption { text: s.replaying ? 'REPLAY' : s.held ? 'HOLD' : (monitor.freshness.stale ? 'STALE':'LIVE');font.letterSpacing:0 }
                        Caption { text:s.host || '';font.letterSpacing:0;visible:win.width>900 }
                        Item { Layout.fillWidth: true }
                        Action { objectName:'densityButton';text:win.compact ? 'Comfortable' : 'Compact';onClicked:host.compact=!host.compact; Accessible.name:'Toggle layout density' }
                        Picker { id:themePicker;objectName:'themePicker';model:monitor.themeChoices;textRole:'name';valueRole:'id';currentIndex:monitor.themeIndex;onActivated:monitor.setTheme(currentValue);Accessible.name:'Instrument theme' }
                        Action { text:s.replaying ? (s.playing ? 'Pause / Space':'Play / Space') : s.held ? 'Resume / Space':'Hold / Space';onClicked:monitor.toggleHold() }
                    }
                }
                Panel {
                    Layout.fillWidth:true;Layout.leftMargin:win.gap;Layout.rightMargin:win.gap;Layout.preferredHeight:42;Layout.row:2
                    RowLayout { anchors.fill:parent;anchors.leftMargin:16;anchors.rightMargin:16;spacing:16
                        Rectangle { width:5;height:5;color:s.replaying ? win.paletteData.secondary:s.held ? '#ffcd83':win.accent }
                        Caption { text:s.replaying ? 'ARCHIVE LINK':s.held ? 'SIGNAL PINNED':'LOCAL LINK';color:win.accent;font.pixelSize:9 }
                        Rectangle { width:1;height:14;color:win.paletteData.line }
                        Caption { text:(s.samples || 0)+' / 120 SAMPLES';font.pixelSize:9;font.letterSpacing:.5 }
                        StatusBadge { visible:!win.narrow;text:(s.cores || []).length+' CPU THREADS' }
                        StatusBadge { visible:!win.narrow;text:s.gpu && s.gpu.available ? 'NVML CONNECTED':'GPU UNAVAILABLE';tint:s.gpu && s.gpu.available ? win.paletteData.secondary:win.muted }
                        Item { Layout.fillWidth:true }
                        Caption { text:'ALL ADAPTERS ↓ '+win.networkRate(s.rx)+'  ↑ '+win.networkRate(s.tx);font.pixelSize:10;font.letterSpacing:.3 }
                        Rectangle { width:1;height:14;color:win.paletteData.line;visible:!win.narrow }
                        Caption { text:'ROOT USED '+(typeof s.disk==='number' ? s.disk.toFixed(1)+'%':'—');visible:!win.narrow;font.pixelSize:10;font.letterSpacing:.3 }
                    }
                }
                RowLayout {
                    Layout.row:3;Layout.fillWidth:true;Layout.leftMargin:win.gap;Layout.rightMargin:win.gap;spacing:8
                    Caption { text:'WORKSPACE';font.pixelSize:9 }
                    Repeater { model:['Overview','GPU Workstation','Investigation']
                        Action { id:presetButton;required property int index;required property string modelData
                            objectName:'preset'+index;text:modelData;checkable:true;checked:win.preset===index
                            onClicked:host.applyLayoutPreset(index)
                            Accessible.name:modelData+' layout preset'
                            background:Rectangle { radius:4;color:presetButton.checked ? '#203f4b':presetButton.hovered ? win.paletteData.raised:win.paletteData.surface;border.color:presetButton.checked || presetButton.activeFocus ? win.accent:win.paletteData.line }
                        }
                    }
                    Item { Layout.fillWidth:true }
                }
                GridLayout {
                    Layout.row:win.preset===2 ? 7:4
                    Layout.fillWidth:true;Layout.leftMargin:win.gap;Layout.rightMargin:win.gap;columns:win.preset===1 || win.narrow ? 2 : 4;columnSpacing:win.gap;rowSpacing:win.gap
                    Metric { visible:win.preset!==1;history:s.cpuHistory || [];heading:'CPU / ALL THREADS';value:win.numberOrDash(s.cpu,'%');amount:s.cpu || 0;detail:(s.cores || []).length+' logical processors · psutil' }
                    Metric { history:s.gpuHistory || [];heading:'GPU / DEVICE '+(s.gpu && typeof s.gpu.index==='number' ? s.gpu.index:0);value:win.numberOrDash(s.gpu ? s.gpu.util : null,'%');amount:s.gpu && s.gpu.util || 0;detail:s.gpu ? (s.gpu.available ? s.gpu.name:s.gpu.reason):'Initializing NVML';tint:win.paletteData.secondary }
                    Metric { visible:win.preset!==1;heading:'SYSTEM MEMORY';value:win.numberOrDash(s.memoryUsed,' GiB');amount:s.memory || 0;detail:'of '+(s.memoryTotal || '—')+' GiB · '+(s.memory || 0)+'%' }
                    Metric { heading:'GPU MEMORY';value:win.numberOrDash(s.gpu ? s.gpu.used:null,' GiB');amount:s.gpu && s.gpu.total ? s.gpu.used/s.gpu.total*100:0;detail:s.gpu && s.gpu.total ? 'of '+s.gpu.total+' GiB · NVML':'Unavailable';tint:win.paletteData.secondary }
                }
                Panel {
                    id:timelinePanel;Layout.row:5
                    Layout.fillWidth:true;Layout.leftMargin:win.gap;Layout.rightMargin:win.gap;Layout.preferredHeight:win.compact ? 210 : 230
                    ColumnLayout { id:timelineContent;objectName:'timelineContent';anchors.fill:parent;anchors.margins:16;spacing:8
                        RowLayout { Layout.fillWidth:true
                            Column { spacing:3;Caption { text:'01 / TEMPORAL ANALYSIS';font.pixelSize:9;color:win.accent } LabelText { text:'Resource signals';font.pixelSize:17 } }
                            Caption { text:'CPU '+win.numberOrDash(s.cpu,'%');color:win.accent;font.letterSpacing:0 }
                            Caption { text:'GPU '+win.numberOrDash(s.gpu ? s.gpu.util:null,'%');color:win.paletteData.secondary;font.letterSpacing:0 }
                            Item { Layout.fillWidth:true }
                            Action { objectName:'focusSignals';text:'Expand';visible:!win.focusActive;onClicked:win.expandPanel(timelineContent,'Resource signals') }
                            Action { text:'Save window';enabled:(s.samples || 0)>0;onClicked:monitor.saveWindow() }
                            Action { text:'Replay saved';onClicked:monitor.replayLatest() }
                            Action { text:'Return live';visible:s.replaying && s.liveAvailable;onClicked:monitor.goLive() }
                        }
                        Item { Layout.fillWidth:true;Layout.fillHeight:true
                            SignalTrace { id:overviewTrace;objectName:'overviewTrace';showEndpoint:true;fillArea:true;showAxis:true;axisWidth:40;unit:'%';anchors.fill:parent;values:s.cpuHistory || [];times:s.sampleTimes || [];tokens:win.paletteData;cursor:s.held || s.replaying ? s.position:-1;hoverCursor:chartMouse.containsMouse ? chartMouse.sampleIndex:-1 }
                            SignalTrace { showEndpoint:true;drawGrid:false;axisWidth:40;anchors.fill:parent;values:s.gpuHistory || [];times:s.sampleTimes || [];tokens:win.paletteData;tint:win.paletteData.secondary }
                            MouseArea {
                                id:chartMouse;anchors.fill:parent;hoverEnabled:true
                                property int sampleIndex:-1
                                onPositionChanged:function(mouse){sampleIndex=overviewTrace.nearestIndex(mouse.x);if(pressed && sampleIndex>=0)monitor.inspect(sampleIndex)}
                                onClicked:function(mouse){var index=overviewTrace.nearestIndex(mouse.x);if(index>=0)monitor.inspect(index)}
                                ToolTip.visible:containsMouse && sampleIndex>=0
                                ToolTip.text:'Sample '+(sampleIndex+1)+' · CPU '+win.numberOrDash((s.cpuHistory || [])[sampleIndex],'%')+' · GPU '+win.numberOrDash((s.gpuHistory || [])[sampleIndex],'%')+' · click to inspect'
                            }
                        }
                        RowLayout { Layout.fillWidth:true
                            Caption { text:s.historyStart || '';font.letterSpacing:0 }
                            Item { Layout.fillWidth:true }
                            Caption { text:(s.replaying ? 'Recorded':s.held ? 'Pinned':'Live')+' · '+(s.time || 'waiting')+' · '+(s.samples || 0)+' samples';font.letterSpacing:0 }
                            Item { Layout.fillWidth:true }
                            Caption { text:s.historyEnd || '';font.letterSpacing:0 }
                        }
                        Slider { id:scrub;Layout.fillWidth:true;from:0;to:Math.max(1,(s.samples || 1)-1);value:s.position || 0;stepSize:1;enabled:(s.samples || 0)>1;onMoved:monitor.inspect(Math.round(value));Accessible.name:'Inspect sample'
                            background:Rectangle { x:scrub.leftPadding;y:scrub.topPadding+scrub.availableHeight/2-height/2;width:scrub.availableWidth;height:3;radius:2;color:win.paletteData.raised;Rectangle { width:scrub.visualPosition*parent.width;height:parent.height;color:win.accent;radius:2 } }
                            handle:Rectangle { x:scrub.leftPadding+scrub.visualPosition*(scrub.availableWidth-width);y:scrub.topPadding+scrub.availableHeight/2-height/2;width:12;height:12;radius:6;color:win.accent;border.width:scrub.activeFocus ? 2:0;border.color:win.ink }
                        }
                    }
                }
                GridLayout {
                    Layout.row:6;Layout.fillWidth:true;Layout.leftMargin:win.gap;Layout.rightMargin:win.gap;columns:win.preset===1 || win.narrow ? 1:2;columnSpacing:win.gap;rowSpacing:win.gap
                    Panel { visible:win.preset!==1;Layout.fillWidth:true;Layout.preferredHeight:win.compact ? 146:160
                        ColumnLayout { id:processorContent;objectName:'processorContent';anchors.fill:parent;anchors.margins:16;spacing:10
                            RowLayout { Layout.fillWidth:true;Caption { text:'LOGICAL PROCESSOR FABRIC' } Item { Layout.fillWidth:true } Caption { text:(s.cores || []).length+' THREADS';font.letterSpacing:0 } Action { objectName:'focusProcessors';text:'Expand';visible:!win.focusActive;onClicked:win.expandPanel(processorContent,'Logical processor fabric') } }
                            ProcessorFabric { Layout.fillWidth:true;Layout.fillHeight:true;values:s.cores || [];identities:s.cpuIds || [];tokens:win.paletteData }
                        }
                    }
                    Panel { Layout.fillWidth:true;Layout.preferredHeight:win.compact ? 146:160
                        RowLayout { anchors.fill:parent;anchors.margins:16;spacing:16
                            ExplainedReading { title:'GPU TEMPERATURE';readingValue:monitor.formatTemperature(s.gpu ? s.gpu.temperature:null,s.temperatureUnit);explanation:'Temperature of the selected GPU, reported by NVIDIA NVML. This is the graphics processor sensor reading, shown in your preferred temperature unit.' }
                            Rectangle { width:1;Layout.fillHeight:true;color:win.paletteData.line }
                            ColumnLayout { Layout.fillWidth:true;Caption { text:'GPU POWER';font.pixelSize:9 } LabelText { text:win.numberOrDash(s.gpu ? s.gpu.power:null,' W');font.pixelSize:24 }
                                Rectangle { Layout.fillWidth:true;height:3;color:win.paletteData.line;Rectangle { height:3;width:parent.width*(s.gpu && s.gpu.powerLimit ? Math.min(1,s.gpu.power/s.gpu.powerLimit):0);color:win.paletteData.secondary } }
                                Caption { text:'GPU LIMIT '+win.numberOrDash(s.gpu ? s.gpu.powerLimit:null,' W');font.pixelSize:9;font.letterSpacing:0 }
                                Action { objectName:'explainGpuPower';text:'What this measures';padding:0;onClicked:explanationDialog.show('GPU power','Power draw reported by NVML for the selected GPU, in watts. On this NVIDIA GPU it refers to the graphics card, not the motherboard or whole computer. The bar compares this reading with the configured GPU power limit.') } }
                            Rectangle { width:1;Layout.fillHeight:true;color:win.paletteData.line }
                            ExplainedReading { title:'GPU FAN SPEED';readingValue:win.numberOrDash(s.gpu ? s.gpu.fan:null,'%');explanation:'GPU fan speed reported by NVML, as a percentage of its maximum speed. This is the graphics card fan reading, not a motherboard or case fan, and it is not RPM. A dash means the reading is unavailable.' }
                        }
                    }
                }
                GridLayout {
                    Layout.row:win.preset===2 ? 4:7;Layout.fillWidth:true;Layout.leftMargin:win.gap;Layout.rightMargin:win.gap;columns:win.narrow ? 1:2;columnSpacing:win.gap;rowSpacing:win.gap
                    Panel { id:workloadPanel;objectName:'workloadPanel';Layout.fillWidth:true;Layout.preferredHeight:win.preset===2 ? (win.compact ? 520:600):(win.compact ? 390:430)
                        ColumnLayout { id:workloadContent;objectName:'workloadContent';anchors.fill:parent;anchors.margins:16;spacing:12
                            RowLayout { Layout.fillWidth:true
                                Caption { text:'02 / WORKLOAD MATRIX';color:win.accent;font.pixelSize:9 }
                                Item { Layout.fillWidth:true }
                                Caption { text:win.viewMode===1 ? 'ANCESTRY VIEW':'PROCESS VIEW';font.pixelSize:9 }
                                Action { objectName:'searchAllProcesses';text:s.held || s.replaying ? 'Search retained':'Search all processes';onClicked:{host.viewMode=0;filter.forceActiveFocus()} }
                                Action { objectName:'focusWorkloads';text:'Expand';visible:!win.focusActive;onClicked:win.expandPanel(workloadContent,'Workload matrix') }
                            }
                            GridLayout { Layout.fillWidth:true;columns:win.narrow ? 2:4;columnSpacing:8;rowSpacing:8
                                Picker { id:viewPicker;objectName:'viewPicker';model:['Processes','Families','GPU processes','Family members'];currentIndex:win.viewMode;onActivated:{host.viewMode=currentIndex;monitor.clearSelection();filter.text=''}
                                Accessible.name:'Workload view' }
                                Caption { Layout.fillWidth:true;text:win.viewMode===1 ? (s.familyCount || 0)+' GROUPS':win.viewMode===2 ? 'NVML / ALL GPUs':win.viewMode===3 ? 'UP TO 32 MEMBERS':(s.processCount || 0)+' TOTAL';font.letterSpacing:0 }
                                Picker { id:sortPicker;objectName:'sortPicker';currentIndex:win.sortMode;model:['CPU ↓','Memory ↓','GPU memory ↓'];onActivated:host.sortMode=currentIndex;Accessible.name:'Process sort' }
                                TextField { id:filter;objectName:'processFilter';Layout.fillWidth:true;Layout.minimumWidth:150;placeholderText:win.viewMode===0 && !s.held && !s.replaying ? 'All live processes / Ctrl+F':'Retained name or PID / Ctrl+F';placeholderTextColor:win.muted;text:host.filterText;onTextChanged:{host.filterText=text;monitor.setFilter(text)}
                                color:win.ink;font.pixelSize:12;Accessible.name:'Filter workloads';background:Rectangle { color:win.paletteData.background;radius:6;border.color:filter.activeFocus ? win.accent:win.paletteData.line } }
                            }
                            RowLayout { Layout.fillWidth:true
                                Caption { text:win.viewMode===1 ? 'FAMILY / ROOT PID':'PROCESS / PID';Layout.fillWidth:true }
                                Caption { text:'CPU %';Layout.preferredWidth:60 }
                                Caption { text:'RSS MiB';Layout.preferredWidth:72 }
                                Caption { text:'GPU MiB';Layout.preferredWidth:72 }
                            }
                            ListView { id:processList;objectName:'processList';Layout.fillWidth:true;Layout.fillHeight:true;clip:true;spacing:3
                                model:monitor.rowsModel
                                ScrollBar.vertical:ScrollBar {}
                                delegate:ItemDelegate { id:processRow;required property var record;required property int index;objectName:'processRow'+index;width:ListView.view.width;height:win.compact ? 32:42
                                    onClicked:{win.choose(record);processList.currentIndex=index}
                                    Accessible.name:record.name+', CPU '+(typeof record.cpu==='number' ? record.cpu+' percent of machine capacity':'unavailable until a counter baseline exists')
                                    background:Rectangle { radius:4;color:win.selected && win.selected.pid===processRow.record.pid && win.selected.started===processRow.record.started ? win.paletteData.raised:processRow.hovered ? win.paletteData.background:processRow.index%2===0 ? '#0c1726':'transparent';border.width:processRow.activeFocus ? 1:0;border.color:win.accent
                                        Rectangle { width:2;anchors.top:parent.top;anchors.bottom:parent.bottom;anchors.margins:5;color:win.accent;visible:win.selected && win.selected.pid===processRow.record.pid && win.selected.started===processRow.record.started }
                                    }
                                    contentItem:RowLayout { spacing:8
                                        LabelText { text:processRow.record.name+(win.viewMode===1 ? ' · '+processRow.record.count:'');Layout.fillWidth:true;elide:Text.ElideRight;font.pixelSize:win.compact ? 12:14 }
                                        Text { text:processRow.record.pid;color:win.muted;font.pixelSize:11;Layout.preferredWidth:52 }
                                        Item { Layout.preferredWidth:60;Layout.fillHeight:true
                                            Text { anchors.verticalCenter:parent.verticalCenter;text:(typeof processRow.record.cpu==='number' ? processRow.record.cpu.toFixed(1)+'%':'—');color:win.accent;font.family:'monospace';font.pixelSize:12 }
                                            Rectangle { anchors.bottom:parent.bottom;anchors.bottomMargin:1;height:1;width:52;color:win.paletteData.line;Rectangle { height:1;width:parent.width*Math.max(0,Math.min(100,typeof processRow.record.cpu==='number' ? processRow.record.cpu:0))/100;color:win.accent } }
                                        }
                                        Text { text:processRow.record.memory.toFixed(1);color:win.ink;font.family:'monospace';font.pixelSize:12;Layout.preferredWidth:72 }
                                        Text { text:win.numberOrDash(processRow.record.gpuMemory,'');color:win.paletteData.secondary;font.family:'monospace';font.pixelSize:12;Layout.preferredWidth:72 }
                                    }
                                }
                                LabelText { anchors.centerIn:parent;visible:processList.count===0;text:win.viewMode===2 ? 'No reported GPU processes':'No matching rows';color:win.muted }
                            }
                            Caption { text:win.viewMode===0 && host.filterText.length>0 && !s.held && !s.replaying ? 'SEARCHING ALL '+(s.processCount || 0)+' ACCESSIBLE LIVE PROCESSES · SHOWING UP TO 500':win.viewMode===1 ? 'ANCESTRY HEURISTIC · RETAINED TOP 100 CPU FAMILIES':win.viewMode===3 ? 'UP TO 32 RETAINED MEMBERS':'RETAINED TOP 100 · MISSING VALUES STAY UNKNOWN';font.pixelSize:10;font.letterSpacing:.5 }
                        }
                    }
                    Panel { id:inspectorPanel;objectName:'inspectorPanel';Layout.fillWidth:true;Layout.preferredWidth:win.narrow ? -1:win.preset===2 ? 500:360;Layout.maximumWidth:win.narrow ? Infinity:win.preset===2 ? 560:400;Layout.preferredHeight:workloadPanel.height
                        ColumnLayout { id:inspectorContent;objectName:'inspectorContent';anchors.fill:parent;anchors.margins:16;spacing:10
                            RowLayout { Layout.fillWidth:true;Caption { text:win.selected && win.selected.kind==='family' ? '03 / FAMILY INSPECTOR':'03 / WORKLOAD INSPECTOR';color:win.paletteData.secondary;font.pixelSize:9 } Item { Layout.fillWidth:true } Action { objectName:'focusInspector';text:'Expand';visible:!win.focusActive;onClicked:win.expandPanel(inspectorContent,'Workload investigation') } Action { text:'Clear';visible:!!win.selected;onClicked:monitor.clearSelection() } }
                            LabelText { text:win.selected ? win.selected.name:'Select a workload';font.pixelSize:20;Layout.fillWidth:true;elide:Text.ElideRight }
                            LabelText { text:win.inspectorText();color:win.muted;wrapMode:Text.Wrap;Layout.fillWidth:true;font.pixelSize:11 }
                            RowLayout { Layout.fillWidth:true
                                Caption { text:'CPU / %';font.letterSpacing:0 }
                                Item { Layout.fillWidth:true }
                                Caption { text:(s.selectedHistory ? s.selectedHistory.retained:0)+' / '+(s.samples || 0)+' samples';font.letterSpacing:0 }
                            }
                            SignalTrace { showAxis:true;axisWidth:40;unit:'%';Layout.fillWidth:true;Layout.fillHeight:true;Layout.minimumHeight:45;values:s.selectedHistory ? s.selectedHistory.cpu:[];times:s.sampleTimes || [];tokens:win.paletteData;cursor:s.held || s.replaying ? s.position:-1 }
                            Caption { text:'RSS / MiB · scale 0–'+Math.round(win.maxValue(s.selectedHistory ? s.selectedHistory.memory:[]));font.letterSpacing:0 }
                            SignalTrace { showAxis:true;axisWidth:40;Layout.fillWidth:true;Layout.fillHeight:true;Layout.minimumHeight:45;values:s.selectedHistory ? s.selectedHistory.memory:[];times:s.sampleTimes || [];tokens:win.paletteData;tint:win.paletteData.secondary;ceiling:win.maxValue(values);cursor:s.held || s.replaying ? s.position:-1 }
                            RowLayout { Layout.fillWidth:true
                                Action { objectName:'processDetails';text:'Details';visible:win.selected && win.selected.kind==='process';onClicked:host.openProcessDetails() }
                                Action { text:monitor.investigationState.pinned ? 'Unpin':'Pin history';visible:win.selected && win.selected.kind==='process';onClicked:monitor.toggleProcessPin() }
                                Caption { text:'Gaps = unknown';font.letterSpacing:0 }
                                Item { Layout.fillWidth:true }
                                Action { objectName:'inspectMembers';text:'Inspect members →';visible:win.selected && win.selected.kind==='family' && !!win.selectedNow;onClicked:{var selectedRow=win.selectedNow;if(!selectedRow)return;if(win.focusActive)focusDialog.close();monitor.focusFamily(selectedRow.pid,selectedRow.started);host.viewMode=3;monitor.clearSelection();filter.text=''} }
                            }
                        }
                    }
                }
                IOPanels { id:ioPanels;objectName:'ioPanels';Layout.row:8;Layout.fillWidth:true;Layout.leftMargin:win.gap;Layout.rightMargin:win.gap;snapshot:win.s;tokens:win.paletteData;compact:win.compact;selectionState:win.host.ioSelection }
                Text { Layout.row:9;Layout.fillWidth:true;Layout.leftMargin:win.gap;Layout.rightMargin:win.gap;color:s.collectionError ? '#ffcd83':win.muted;font.pixelSize:11;textFormat:Text.PlainText;wrapMode:Text.Wrap;text:s.collectionError ? 'COLLECTION ERROR / '+s.collectionError:(s.notice ? s.notice+' / ':'')+s.theme.name.toUpperCase()+(s.observer && typeof s.observer.memory==='number' ? ' · OBSERVER (SAMPLED) '+s.observer.memory+' MiB RSS / '+s.observer.cpu+'% machine CPU':'')+' · ALL ACTIVE ADAPTERS ↓ '+win.networkRate(s.rx)+' ↑ '+win.networkRate(s.tx)+' · ROOT USED '+(typeof s.disk==='number' ? s.disk.toFixed(1)+'%':'—')+' · CPU normalized to machine capacity' }
                Item { Layout.row:10;Layout.preferredHeight:48 }
            }
        }
    }
    Popup {
        id:focusDialog;objectName:'focusDialog'
        parent:win;x:12;y:12;width:win.width-24;height:win.height-24
        modal:true;dim:true;focus:true;padding:12
        closePolicy:Popup.CloseOnEscape
        onClosed:win.restorePanel()
        background:Rectangle { color:win.paletteData.background;TechFrame { anchors.fill:parent;prominent:true;tint:win.accent;line:win.paletteData.line } }
        contentItem:ColumnLayout {
            spacing:12
            RowLayout {
                Layout.fillWidth:true
                ColumnLayout { Layout.fillWidth:true;spacing:4
                    Caption { text:'FOCUS MODE / '+(s.replaying ? 'RECORDED':s.held ? 'HELD':(monitor.freshness.stale ? 'STALE':'LIVE'));color:win.accent;font.pixelSize:9 }
                    LabelText { id:focusTitle;font.pixelSize:22 }
                }
                Action { objectName:'exitFocus';text:'Return / Esc';onClicked:focusDialog.close() }
            }
            Rectangle { Layout.fillWidth:true;height:1;color:win.paletteData.line }
            Item { id:focusStage;objectName:'focusStage';Layout.fillWidth:true;Layout.fillHeight:true;clip:true }
        }
    }

    Popup {
        id:explanationDialog;objectName:'readingExplanation'
        property string heading:''
        property string explanation:''
        function show(title,body){heading=title;explanation=body;open()}
        parent:win;x:(win.width-width)/2;y:(win.height-height)/2;width:Math.min(460,win.width-40)
        modal:true;focus:true;padding:24
        background:Rectangle { color:win.paletteData.surface;border.color:win.accent;radius:6 }
        contentItem:ColumnLayout { spacing:18
            LabelText { text:explanationDialog.heading;font.pixelSize:19;Layout.fillWidth:true }
            LabelText { text:explanationDialog.explanation;wrapMode:Text.WordWrap;Layout.fillWidth:true }
            Action { text:'Got it';Layout.alignment:Qt.AlignRight;onClicked:explanationDialog.close() }
        }
    }

}
