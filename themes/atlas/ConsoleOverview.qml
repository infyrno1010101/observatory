import QtQuick
import QtQuick.Window
import QtQuick.Controls
import QtQuick.Layouts
import "TemperaturePlot.js" as Thermal

Item {
    id:atlasConsole
    objectName:'atlasConsoleOverview'
    required property var host
    required property var snapshot
    required property var tokens
    required property var ioData
    property var linkedCursor:null
    property var atlasMotion:null
    property int quality:1
    property bool blocked:false
    property alias fieldItem:field
    readonly property bool keyboardBusy:(atlasConsole.visible && thermalShortcut.activeFocus) || telemetryInspector.visible || rangeKeyboardBusy() || coreFlow.keyboardBusy || qualityPicker.activeFocus || qualityPicker.popup.visible || themePicker.activeFocus || themePicker.popup.visible
    signal navigate(int section)
    signal showThermal()
    signal legend()
    signal expandProcessors()
    signal explain(string title,string body)
    signal setQuality(int index)
    function number(value,unit){return typeof value==='number' ? value.toFixed(1)+unit:'—'}
    function temperatureValues(){return Thermal.values(snapshot)}
    function rangeKeyboardBusy(){for(var i=0;i<topTiles.count;i++){var tile=topTiles.itemAt(i);if(tile && tile.rangeFocus)return true}return false}
    function maximum(values,floor){var high=floor;for(var i=0;i<values.length;i++)if(typeof values[i]==='number')high=Math.max(high,values[i]*1.1);return high}
    readonly property var channels:[
        {title:'HOST / CPU',value:number(snapshot.cpu,'%'),values:snapshot.cpuHistory || [],extra:[],unit:'%',maximum:100,tint:tokens.accent},
        {title:'DEVICE / GPU',value:number(snapshot.gpu ? snapshot.gpu.util:null,'%'),values:snapshot.gpuHistory || [],extra:[],unit:'%',maximum:100,tint:tokens.secondary},
        {title:'MEMORY / RAM + VRAM',value:number(snapshot.memoryUsed,' GiB'),values:snapshot.memoryHistory || [],extra:snapshot.gpuMemoryPercentHistory || [],unit:'%',maximum:100,tint:'#9ebcdd'},
        {title:'TEMPERATURE / SENSOR',value:Thermal.format(Thermal.record(snapshot).temperature,snapshot.temperatureUnit),values:temperatureValues(),extra:[],unit:snapshot.temperatureUnit==='F' ? '°F':'°C',maximum:Thermal.maximum(snapshot),tint:'#d799cf'},
        {title:'DISK / READ + WRITE',value:ioData.rateUnit(ioData.diskDivisor)+' · ACTIVE '+number(ioData.disk.busy,'%'),values:ioData.series(ioData.diskId,'readRate',ioData.diskDivisor),extra:ioData.series(ioData.diskId,'writeRate',ioData.diskDivisor),unit:'',maximum:1,tint:tokens.accent},
        {title:'NET / RECEIVE + SEND',value:ioData.rateUnit(ioData.netDivisor)+' · LINK '+(ioData.net.isUp===true ? 'UP':ioData.net.isUp===false ? 'DOWN':'—'),values:ioData.series(ioData.netId,'rxRate',ioData.netDivisor),extra:ioData.series(ioData.netId,'txRate',ioData.netDivisor),unit:'',maximum:1,tint:tokens.accent}
    ]
    component ConsoleButton:Button {
        id:button;padding:5
        contentItem:Text { text:button.text;color:atlasConsole.tokens.accent;font.family:'monospace';font.pixelSize:9 }
        background:Rectangle { color:button.hovered ? '#192b38':'#0b1722';border.color:button.activeFocus ? atlasConsole.tokens.accent:atlasConsole.tokens.line }
    }
    component ConsolePicker:ComboBox {
        id:picker;implicitWidth:104;implicitHeight:26;font.pixelSize:9;font.family:'monospace';padding:5;rightPadding:15
        palette.text:atlasConsole.tokens.text;palette.buttonText:atlasConsole.tokens.text;palette.base:'#0b1722';palette.window:'#0b1722';palette.highlight:'#24434c';palette.highlightedText:atlasConsole.tokens.accent
        background:Rectangle { color:'#0b1722';border.color:picker.activeFocus ? atlasConsole.tokens.accent:atlasConsole.tokens.line }
        contentItem:Text { text:picker.displayText;color:atlasConsole.tokens.text;font:picker.font;elide:Text.ElideRight;verticalAlignment:Text.AlignVCenter }
        indicator:Text { x:parent.width-12;anchors.verticalCenter:parent.verticalCenter;text:'⌄';color:atlasConsole.tokens.accent;font.pixelSize:10 }
    }
    TelemetryInspector { id:telemetryInspector;overview:atlasConsole }
    ColumnLayout {
        anchors.fill:parent;anchors.margins:6;spacing:5
        RowLayout {
            Layout.fillWidth:true;Layout.minimumHeight:28;Layout.maximumHeight:28;spacing:6
            Text { text:'SIGNAL ATLAS';color:atlasConsole.tokens.text;font.family:'monospace';font.pixelSize:atlasConsole.width<950 ? 13:18;font.letterSpacing:2 }
            Text { visible:atlasConsole.width>1000;text:(snapshot.replaying ? 'REPLAY':snapshot.held ? 'HOLD':'LIVE')+' / '+(snapshot.samples || 0)+' SAMPLES';color:atlasConsole.tokens.muted;font.family:'monospace';font.pixelSize:8 }
            Item { Layout.fillWidth:true }
            ConsoleButton { visible:!!snapshot.collectionError;text:'Sensor error';onClicked:atlasConsole.explain('Collection error',snapshot.collectionError) }
            ConsoleButton { id:thermalShortcut;objectName:'atlasOpenThermal';visible:atlasConsole.width>950;text:'Thermal';onClicked:atlasConsole.showThermal() }
            ConsoleButton { text:'Signals';onClicked:atlasConsole.navigate(1) }
            ConsolePicker { id:qualityPicker;objectName:'atlasConsoleQuality';model:['Motion Off','Efficient','Smooth'];currentIndex:atlasConsole.quality;onActivated:function(index){atlasConsole.setQuality(index)};Accessible.name:'Animation quality' }
            ConsolePicker { id:themePicker;objectName:'atlasConsoleTheme';model:monitor.themeChoices;textRole:'name';valueRole:'id';currentIndex:monitor.themeIndex;onActivated:monitor.setTheme(currentValue);Accessible.name:'Theme' }
            ConsoleButton { text:snapshot.held ? 'Resume':'Hold';onClicked:monitor.toggleHold() }
        }
        GridLayout {
            id:topBand;objectName:'atlasConsoleTopBand'
            Layout.fillWidth:true;Layout.minimumHeight:Math.max(118,(atlasConsole.height-76)*.32);Layout.maximumHeight:Layout.minimumHeight
            columns:3;rows:2;columnSpacing:5;rowSpacing:5
            Repeater {
                id:topTiles;model:6
                Rectangle {
                    id:tile;required property int index
                    property bool autoRange:true
                    readonly property bool showLedger:tile.index>=4 && tile.width>390 && tile.height>110
                    readonly property bool spacious:tile.height>125
                    readonly property bool showThermometer:tile.index===3 && tile.width>360 && tile.spacious
                    readonly property int plotTop:tile.spacious ? (tile.index===2 ? 48:54):(tile.index<2 && tile.height>100 ? 46:33)
                    readonly property bool rangeFocus:inspectToggle.activeFocus || scaleToggle.activeFocus || sourcePicker.activeFocus || sourcePicker.popup.visible
                    readonly property var channel:atlasConsole.channels[tile.index]

                    Layout.fillWidth:true;Layout.fillHeight:true;Layout.minimumWidth:0
                    color:'#09131e';border.color:atlasConsole.tokens.line;clip:true
                    Rectangle { x:0;y:0;width:18;height:1;color:tile.channel.tint;opacity:.7 }
                    Rectangle { x:0;y:0;width:1;height:10;color:tile.channel.tint;opacity:.7 }
                    Text { visible:tile.index<4;x:8;y:5;width:parent.width-(tile.index<2 ? 90:27);text:tile.channel.title;color:atlasConsole.tokens.muted;font.family:'monospace';font.pixelSize:atlasConsole.width>950 ? 9:7;elide:Text.ElideRight }
                    Text { anchors.right:parent.right;anchors.rightMargin:9;y:tile.spacious ? 22:16;text:tile.channel.value;color:tile.channel.tint;font.family:'monospace';font.pixelSize:tile.spacious ? (tile.index<2 ? 28:tile.index<4 ? 20:9):tile.index<2 && tile.height>100 ? 24:tile.index<4 ? 15:7;width:parent.width*(tile.index>=4 ? .43:.45);horizontalAlignment:Text.AlignRight;elide:Text.ElideRight }
                    ConsoleButton { id:scaleToggle;objectName:'atlasScale'+tile.index;visible:tile.index<2;anchors.right:parent.right;anchors.rightMargin:46;y:0;padding:2;text:tile.autoRange ? 'AUTO':'100%';onClicked:tile.autoRange=!tile.autoRange;Accessible.name:'Toggle utilization auto range or fixed 0–100 percent' }
                    ConsoleButton { objectName:tile.index<2 ? 'atlasGraphLegend'+tile.index:'';anchors.right:parent.right;y:0;text:'?';padding:2;onClicked:atlasConsole.legend();Accessible.name:tile.channel.title+' graph legend' }
                    ConsoleButton { id:inspectToggle;objectName:'atlasInspect'+tile.index;anchors.right:parent.right;anchors.rightMargin:17;y:0;text:'↗';padding:2;onClicked:{telemetryInspector.resourceIndex=tile.index;telemetryInspector.open()} Accessible.name:'Expand '+tile.channel.title+' telemetry' }
                    ConsolePicker {
                        id:sourcePicker;objectName:tile.index===1 ? 'atlasGpuPicker':tile.index===3 ? 'atlasTemperaturePicker':tile.index===4 ? 'atlasDiskPicker':tile.index===5 ? 'atlasNetworkPicker':''
                        visible:tile.index===1 || (tile.index===3 && !!atlasConsole.snapshot.thermalChoices) || tile.index>=4;x:8;y:tile.index>=4 ? 2:(tile.spacious ? 27:18);width:tile.index>=4 ? parent.width-51:parent.width*.55;height:tile.spacious ? 19:16;padding:2;rightPadding:12;font.pixelSize:tile.spacious ? 9:7
                        model:tile.index===1 ? monitor.gpuChoices:tile.index===3 ? (atlasConsole.snapshot.thermalChoices || []):tile.index===4 ? atlasConsole.ioData.disks:tile.index===5 ? atlasConsole.ioData.interfaces:[]
                        textRole:tile.index>=4 ? 'label':'name';valueRole:'id'
                        currentIndex:tile.index===1 ? monitor.gpuIndex:tile.index===3 ? (typeof monitor.thermalIndex==='number' ? monitor.thermalIndex:0):tile.index===4 ? atlasConsole.ioData.diskIndex:tile.index===5 ? atlasConsole.ioData.netIndex:-1
                        displayText:(tile.index===4 ? 'DISK · ':tile.index===5 ? 'NET · ':'')+(currentIndex<0 ? 'Selected device unavailable':currentText)
                        onActivated:{if(tile.index===1)monitor.selectGPU(currentValue);else if(tile.index===3 && typeof monitor.selectTemperatureSensor==='function')monitor.selectTemperatureSensor(currentValue);else if(tile.index===4)atlasConsole.ioData.diskId=currentValue;else if(tile.index===5)atlasConsole.ioData.netId=currentValue}
                        Accessible.name:tile.index===1 ? 'Displayed GPU':tile.index===3 ? 'Temperature sensor':tile.index===4 ? 'Overview disk':'Overview interface'
                        ToolTip.visible:hovered;ToolTip.text:currentText
                    }
                    Text { x:8;y:tile.spacious ? 31:21;visible:tile.index===0;text:((atlasConsole.snapshot.cores || []).length || '—')+' THREADS · '+((atlasConsole.snapshot.cpus || []).length || '—')+' PACKAGES';color:atlasConsole.tokens.muted;font.family:'monospace';font.pixelSize:tile.spacious ? 9:7 }
                    Text { visible:tile.index===2;x:8;y:tile.spacious ? 31:21;text:'HISTORY / %';color:atlasConsole.tokens.muted;font.family:'monospace';font.pixelSize:tile.spacious ? 9:7 }
                    Row { x:8;y:tile.spacious ? 27:19;spacing:6;visible:tile.index>=4
                        Text { text:(tile.index===4 ? 'R ':'RX ')+atlasConsole.number(tile.index===4 ? (typeof atlasConsole.ioData.disk.readRate==='number' ? atlasConsole.ioData.disk.readRate/atlasConsole.ioData.diskDivisor:null):(typeof atlasConsole.ioData.net.rxRate==='number' ? atlasConsole.ioData.net.rxRate/atlasConsole.ioData.netDivisor:null),'');color:atlasConsole.tokens.accent;font.pixelSize:tile.spacious ? 11:7;font.family:'monospace' }
                        Text { text:(tile.index===4 ? 'W ':'TX ')+atlasConsole.number(tile.index===4 ? (typeof atlasConsole.ioData.disk.writeRate==='number' ? atlasConsole.ioData.disk.writeRate/atlasConsole.ioData.diskDivisor:null):(typeof atlasConsole.ioData.net.txRate==='number' ? atlasConsole.ioData.net.txRate/atlasConsole.ioData.netDivisor:null),'');color:atlasConsole.tokens.secondary;font.pixelSize:tile.spacious ? 11:7;font.family:'monospace' }
                    }
                    Column { x:12;y:parent.height-(tile.spacious ? 49:38);width:parent.width-24;spacing:4;visible:tile.index===2 && tile.height>100
                        CapacityBand { objectName:tile.index===2 ? 'atlasRamCapacity':'';width:parent.width;height:tile.spacious ? 11:8;tokens:atlasConsole.tokens;tint:'#9ebcdd';label:'RAM';availableLabel:'AVAIL';usedPercent:atlasConsole.snapshot.memory;previousPercent:tile.channel.values.length>1 ? tile.channel.values[tile.channel.values.length-2]:null;usedGiB:atlasConsole.snapshot.memoryUsed;totalGiB:atlasConsole.snapshot.memoryTotal;availableGiB:atlasConsole.snapshot.memoryAvailable }
                        CapacityBand { objectName:tile.index===2 ? 'atlasVramCapacity':'';width:parent.width;height:tile.spacious ? 11:8;tokens:atlasConsole.tokens;tint:atlasConsole.tokens.secondary;label:'VRAM';availableLabel:'FREE';usedPercent:atlasConsole.snapshot.gpu && typeof atlasConsole.snapshot.gpu.used==='number' && atlasConsole.snapshot.gpu.total>0 ? atlasConsole.snapshot.gpu.used/atlasConsole.snapshot.gpu.total*100:null;previousPercent:tile.channel.extra.length>1 ? tile.channel.extra[tile.channel.extra.length-2]:null;usedGiB:(atlasConsole.snapshot.gpu || {}).used;totalGiB:(atlasConsole.snapshot.gpu || {}).total;availableGiB:atlasConsole.snapshot.gpu && typeof atlasConsole.snapshot.gpu.used==='number' && typeof atlasConsole.snapshot.gpu.total==='number' ? Math.max(0,atlasConsole.snapshot.gpu.total-atlasConsole.snapshot.gpu.used):null }
                    }
                    SignalTrace {
                        id:trace;barTopTrace:tile.index>=4;contextDepth:tile.index===2 || tile.index===3;comparisonValues:tile.channel.extra;objectName:tile.index<2 ? 'atlasTrend'+tile.index:'atlasConsoleTrace'+tile.index
                        x:4;y:tile.plotTop;width:parent.width-8-(tile.showLedger ? 98:tile.showThermometer ? 44:0);height:Math.max(15,parent.height-tile.plotTop-(tile.height>100 ? (tile.index===2 ? (tile.spacious ? 54:46):tile.showThermometer ? 36:18):4))
                        values:tile.channel.values;times:atlasConsole.snapshot.sampleTimes || [];timeLabels:atlasConsole.snapshot.sampleLabels || []
                        tokens:atlasConsole.tokens;tint:tile.channel.tint;unit:tile.channel.unit;readingLabel:tile.channel.title
                        minimum:tile.index===3 ? Thermal.minimum(atlasConsole.snapshot):0;referenceLines:tile.index===3 ? Thermal.references(atlasConsole.snapshot):[]
                        plotStyle:tile.index>=4 ? 'bars':tile.index===1 ? 'comb':tile.index===2 ? 'steps':tile.index===3 ? 'points':'line';barOffset:tile.index>=4 ? -.55:0
                        ceiling:tile.index<2 && tile.autoRange ? Math.min(100,Math.max(10,Math.ceil(atlasConsole.maximum(tile.channel.values,0)/10)*10)):tile.index<4 ? tile.channel.maximum:Math.max(atlasConsole.maximum(tile.channel.values,1),atlasConsole.maximum(tile.channel.extra,1))
                        showAxis:height>=(tile.index===2 ? 34:42);axisWidth:showAxis ? (atlasConsole.width<950 ? 32:40):4;fillArea:tile.index<4
                        profileWidth:showAxis && width>280 ? 38:0
                        linkedCursor:atlasConsole.linkedCursor;cursor:atlasConsole.snapshot.held || atlasConsole.snapshot.replaying ? atlasConsole.snapshot.position:-1
                        MouseArea { id:plotHover;anchors.fill:parent;hoverEnabled:true;onPositionChanged:function(mouse){trace.publishHover(mouse.x)};onExited:trace.releaseHover();onClicked:function(mouse){var i=trace.nearestIndex(mouse.x);if(i>=0)monitor.inspect(i)}
                            ChartTooltip { tokens:atlasConsole.tokens;visible:plotHover.containsMouse && trace.trackingCursor>=0;text:trace.hoverReading()+(tile.index===2 ? '\nVRAM '+(typeof tile.channel.extra[trace.trackingCursor]==='number' ? tile.channel.extra[trace.trackingCursor].toFixed(2)+'%':'unavailable'):'')+(tile.index>=4 ? (tile.index===4 ? '\nWrite: ':'\nSend: ')+(typeof tile.channel.extra[trace.trackingCursor]==='number' ? tile.channel.extra[trace.trackingCursor].toFixed(2)+' '+atlasConsole.ioData.rateUnit(tile.index===4 ? atlasConsole.ioData.diskDivisor:atlasConsole.ioData.netDivisor):'unavailable'):'') }
                        }
                    }
                    LevelColumn { objectName:tile.index===3 ? 'atlasTemperatureLevel':'';visible:tile.showThermometer;x:parent.width-42;y:tile.plotTop;width:36;height:trace.height;tokens:atlasConsole.tokens;tint:tile.channel.tint;reading:tile.index===3 ? Thermal.display(Thermal.record(atlasConsole.snapshot).temperature,atlasConsole.snapshot.temperatureUnit):null;previous:tile.channel.values.length>1 ? tile.channel.values[tile.channel.values.length-2]:null;minimum:trace.minimum;maximum:trace.ceiling;references:trace.referenceLines;unit:tile.channel.unit }
                    InstrumentRange { objectName:tile.index===3 ? 'atlasTemperatureRange':'';visible:tile.showThermometer;x:8;y:parent.height-34;width:parent.width-16;height:13;compact:true;tokens:atlasConsole.tokens;tint:tile.channel.tint;reading:tile.index===3 ? Thermal.display(Thermal.record(atlasConsole.snapshot).temperature,atlasConsole.snapshot.temperatureUnit):null;previous:tile.channel.values.length>1 ? tile.channel.values[tile.channel.values.length-2]:null;minimum:trace.minimum;maximum:trace.ceiling;references:trace.referenceLines;unit:tile.channel.unit;statistics:trace.statistics }
                    SampleLedger { objectName:'atlasLedger'+tile.index;visible:tile.showLedger;x:parent.width-98;y:tile.plotTop;width:92;height:trace.height;trace:trace;secondary:tile.channel.extra;tokens:atlasConsole.tokens;primaryLabel:tile.index===4 ? 'READ':'RX';secondaryLabel:tile.index===4 ? 'WRITE':'TX' }
                    HistoryRail { objectName:'atlasSampleRail'+tile.index;x:8;y:parent.height-17;width:parent.width-16;height:14;visible:tile.height>100;trace:trace;tokens:atlasConsole.tokens;secondary:tile.channel.extra }
                    SignalTrace { x:trace.x;y:trace.y;width:trace.width;height:trace.height;visible:tile.index===2 || tile.index>=4;barTopTrace:tile.index>=4;plotStyle:tile.index===2 ? 'steps':'bars';barOffset:tile.index===2 ? 0:.55;values:tile.channel.extra;times:trace.times;tokens:atlasConsole.tokens;tint:atlasConsole.tokens.secondary;ceiling:trace.ceiling;axisWidth:trace.axisWidth;contextDepth:tile.index===2;fillArea:tile.index===2;profileWidth:trace.profileWidth;drawGrid:false;linkedCursor:atlasConsole.linkedCursor;enabled:false }
                }
            }
        }
        SignalField {
            id:field;objectName:'atlasSignalField';Layout.fillWidth:true;Layout.fillHeight:true;Layout.minimumHeight:185
            snapshot:atlasConsole.snapshot;tokens:atlasConsole.tokens;linkedCursor:atlasConsole.linkedCursor;atlasMotion:atlasConsole.atlasMotion;quality:atlasConsole.quality
            motionEnabled:atlasConsole.host.motionEnabled && !snapshot.held
            active:atlasConsole.visible && atlasConsole.host.visible && atlasConsole.host.visibility!==Window.Minimized && !atlasConsole.blocked && !inspectorOpen && !telemetryInspector.visible
            onInspectHistory:atlasConsole.navigate(1)
        }
        RowLayout {
            objectName:'atlasConsoleBottomBand';Layout.fillWidth:true;Layout.minimumHeight:Math.max(76,(atlasConsole.height-76)*.21);Layout.maximumHeight:Layout.minimumHeight;spacing:5
            Rectangle {
                Layout.fillWidth:true;Layout.fillHeight:true;Layout.preferredWidth:1;color:'#09131e';border.color:atlasConsole.tokens.line
                Text { x:8;y:6;text:'HOST / CORE HISTORY RASTER';color:atlasConsole.tokens.muted;font.family:'monospace';font.pixelSize:8 }
                ConsoleButton { objectName:'atlasConsoleExpandProcessors';anchors.right:parent.right;text:'Expand';onClicked:atlasConsole.expandProcessors() }
                CoreRaster { objectName:'atlasCoreRaster';x:6;y:29;width:parent.width-12;height:parent.height-35;snapshot:atlasConsole.snapshot;tokens:atlasConsole.tokens;linkedCursor:atlasConsole.linkedCursor }
            }
            CoreFlow { id:coreFlow;Layout.fillWidth:true;Layout.fillHeight:true;Layout.preferredWidth:2;snapshot:atlasConsole.snapshot;tokens:atlasConsole.tokens;linkedCursor:atlasConsole.linkedCursor }
            ColumnLayout {
                Layout.fillWidth:true;Layout.fillHeight:true;Layout.preferredWidth:1;spacing:4
                Repeater {
                    model:2
                    Rectangle {
                        id:lower;required property int index
                        readonly property var reading:atlasConsole.snapshot.gpu ? (index===0 ? atlasConsole.snapshot.gpu.power:atlasConsole.snapshot.gpu.fan):null
                        readonly property var history:index===0 ? atlasConsole.snapshot.gpuPowerHistory || []:atlasConsole.snapshot.gpuFanHistory || []
                        readonly property var limit:atlasConsole.snapshot.gpu ? atlasConsole.snapshot.gpu.powerLimit:null
                        Layout.fillWidth:true;Layout.fillHeight:true;color:'#09131e';border.color:atlasConsole.tokens.line
                        Text { x:6;y:4;text:lower.index===0 ? 'GPU / BOARD POWER':'GPU / FAN DUTY';color:atlasConsole.tokens.muted;font.family:'monospace';font.pixelSize:7 }
                        Text { anchors.right:parent.right;anchors.rightMargin:23;y:4;text:atlasConsole.number(lower.reading,lower.index===0 ? ' W':'%');color:lower.index===0 ? atlasConsole.tokens.accent:'#bcbd81';font.family:'monospace';font.pixelSize:9 }
                        ConsoleButton { anchors.right:parent.right;y:0;text:'?';padding:2;Accessible.name:lower.index===0 ? 'Explain GPU board power':'Explain GPU fan duty';onClicked:atlasConsole.explain(lower.index===0 ? 'GPU board power':'GPU fan duty',lower.index===0 ? 'Power used by the selected graphics card, reported by NVML in watts. This is not motherboard or whole-system power. LIMIT is the device-reported configured power limit when available; otherwise SCALE identifies the chart range. The column and horizontal strip use the history scale. The strip marks the measured retained range and mean; its bright marker follows the current reading.':'Fan duty for the selected graphics card, reported by NVML as a percentage of maximum. This is not RPM or motherboard/case cooling. A known zero remains zero; N/A means unavailable. The column and horizontal strip use a fixed 0–100% scale. The strip marks the measured retained range and mean; its bright marker follows the current reading.') }
                        Text { x:6;y:16;text:lower.index===0 ? (typeof lower.limit==='number' && lower.limit>0 ? 'LIMIT '+lower.limit.toFixed(0)+' W':'SCALE '+lowerTrace.ceiling.toFixed(0)+' W'):'FAN DUTY / 0–100%';color:atlasConsole.tokens.muted;font.family:'monospace';font.pixelSize:6 }
                        InstrumentRange { objectName:lower.index===0 ? 'atlasPowerRange':'atlasFanRange';visible:parent.width>260 && parent.height>60;x:120;y:16;width:parent.width-130;height:12;compact:true;tokens:atlasConsole.tokens;reading:lower.reading;previous:lower.history.length>1 ? lower.history[lower.history.length-2]:null;maximum:lowerTrace.ceiling;references:lowerTrace.referenceLines;statistics:lowerTrace.statistics;unit:lower.index===0 ? 'W':'%';tint:lowerTrace.tint }
                        LevelColumn { objectName:lower.index===0 ? 'atlasPowerLevel':'atlasFanLevel';visible:parent.height>60;x:parent.width-39;y:25;width:34;height:Math.max(10,parent.height-29);tokens:atlasConsole.tokens;reading:lower.reading;previous:lower.history.length>1 ? lower.history[lower.history.length-2]:null;maximum:lowerTrace.ceiling;unit:lower.index===0 ? 'W':'%';tint:lower.index===0 ? atlasConsole.tokens.accent:'#bcbd81' }
                        SignalTrace {
                            id:lowerTrace;contextDepth:true;plotStyle:lower.index===0 ? 'comb':'steps';referenceLines:lower.index===0 && typeof lower.limit==='number' && lower.limit>0 ? [{value:lower.limit,label:'GPU LIMIT',color:'#d6bf87'}]:[];objectName:lower.index===0 ? 'atlasConsolePower':'atlasConsoleFan'
                            x:4;y:28;width:Math.max(30,parent.width-(parent.height>60 ? 49:8));height:Math.max(6,parent.height-32)
                            values:lower.index===0 ? atlasConsole.snapshot.gpuPowerHistory || []:atlasConsole.snapshot.gpuFanHistory || [];times:atlasConsole.snapshot.sampleTimes || [];timeLabels:atlasConsole.snapshot.sampleLabels || []
                            tokens:atlasConsole.tokens;tint:lower.index===0 ? atlasConsole.tokens.accent:'#bcbd81';unit:lower.index===0 ? 'W':'%';readingLabel:lower.index===0 ? 'GPU board power':'GPU fan duty'
                            ceiling:lower.index===0 ? atlasConsole.maximum(values,atlasConsole.snapshot.gpu && atlasConsole.snapshot.gpu.powerLimit ? atlasConsole.snapshot.gpu.powerLimit:100):100
                            showAxis:height>42;axisWidth:showAxis ? 33:4;profileWidth:0;fillArea:true;linkedCursor:atlasConsole.linkedCursor;cursor:atlasConsole.snapshot.held || atlasConsole.snapshot.replaying ? atlasConsole.snapshot.position:-1
                            MouseArea { id:lowerHover;anchors.fill:parent;hoverEnabled:true;onPositionChanged:function(mouse){lowerTrace.publishHover(mouse.x)};onExited:lowerTrace.releaseHover();onClicked:function(mouse){var i=lowerTrace.nearestIndex(mouse.x);if(i>=0)monitor.inspect(i)}
                                ChartTooltip { tokens:atlasConsole.tokens;visible:lowerHover.containsMouse && lowerTrace.trackingCursor>=0;text:lowerTrace.hoverReading() }
                            }
                        }
                    }
                }
            }
        }

        RowLayout {
            objectName:'atlasConsoleRibbon';Layout.fillWidth:true;Layout.minimumHeight:28;Layout.maximumHeight:28;spacing:4
            Repeater { model:[['MODE',snapshot.replaying ? 'REPLAY':snapshot.held ? 'HOLD':'LIVE'],['SAMPLES',String(snapshot.samples || 0)],['WINDOW',snapshot.sampleTimes && snapshot.sampleTimes.length>1 ? (snapshot.sampleTimes[snapshot.sampleTimes.length-1]-snapshot.sampleTimes[0]).toFixed(0)+' s':'—'],['ROOT',atlasConsole.number(snapshot.disk,'%')],['GPUs UP',String((snapshot.gpus || (snapshot.gpu ? [snapshot.gpu]:[])).filter(function(g){return g.available===true}).length)],['THREADS',String((snapshot.cores || []).length)]]
                Rectangle { required property var modelData;Layout.fillWidth:true;Layout.fillHeight:true;color:'#09131e';border.color:atlasConsole.tokens.line
                    Text { anchors.centerIn:parent;text:modelData[0]+' / '+modelData[1];color:atlasConsole.tokens.muted;font.family:'monospace';font.pixelSize:atlasConsole.width<950 ? 7:9 }
                }
            }
        }
    }
}
