import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "TemperaturePlot.js" as Thermal

Popup {
    id:inspector
    objectName:'atlasTelemetryInspector'
    required property var overview
    property int resourceIndex:0
    readonly property var channel:overview.channels[resourceIndex]
    readonly property var snapshot:overview.snapshot
    readonly property var tokens:overview.tokens
    readonly property bool paired:resourceIndex===2 || resourceIndex>=4
    readonly property string primaryName:['CPU utilization','GPU utilization','RAM used','Sensor temperature','Disk read','Network receive'][resourceIndex]
    readonly property var currentPrimary:resourceIndex===0 ? snapshot.cpu:resourceIndex===1 ? (snapshot.gpu || {}).util:resourceIndex===2 ? snapshot.memory:resourceIndex===3 ? Thermal.display(Thermal.record(snapshot).temperature,snapshot.temperatureUnit):resourceIndex===4 ? overview.ioData.scaled(overview.ioData.disk.readRate,overview.ioData.diskDivisor):overview.ioData.scaled(overview.ioData.net.rxRate,overview.ioData.netDivisor)
    readonly property var currentSecondary:resourceIndex===2 ? snapshot.gpu && typeof snapshot.gpu.used==='number' && snapshot.gpu.total>0 ? snapshot.gpu.used/snapshot.gpu.total*100:null:resourceIndex===4 ? overview.ioData.scaled(overview.ioData.disk.writeRate,overview.ioData.diskDivisor):overview.ioData.scaled(overview.ioData.net.txRate,overview.ioData.netDivisor)
    readonly property string secondaryName:resourceIndex===2 ? 'VRAM used':resourceIndex===4 ? 'Disk write':'Network send'
    readonly property string unit:resourceIndex>=4 ? overview.ioData.rateUnit(resourceIndex===4 ? overview.ioData.diskDivisor:overview.ioData.netDivisor):channel.unit
    readonly property string source:resourceIndex===0 ? 'Whole machine · '+(snapshot.cores || []).length+' logical processors':resourceIndex===1 || resourceIndex===2 ? ((snapshot.gpu || {}).name || 'Selected GPU unavailable'):resourceIndex===3 ? (Thermal.record(snapshot).label || 'Selected sensor unavailable'):resourceIndex===4 ? (overview.ioData.disk.label || 'Selected disk unavailable'):(overview.ioData.net.label || 'Selected interface unavailable')
    readonly property string explanation:[
        'CPU utilization is the average busy time across the machine’s logical processors. A 100% reading means all measured processors are fully occupied.',
        'GPU utilization is device activity reported by the selected GPU. Its history follows the device identity; missing readings remain gaps.',
        'RAM and VRAM use separate percentage histories. Available RAM includes reclaimable memory. Free VRAM is derived from reported total minus used memory; it is not system RAM.',
        'Temperature belongs to the named sensor. HIGH and CRITICAL lines appear only when the hardware reports limits. These are hardware limits, separate from your configurable alert rules.',
        'Read and write rates measure bytes transferred per second. Device active time measures time servicing I/O; it is not disk space used. Rates do not imply the device’s maximum throughput.',
        'Receive and send measure bytes per second on the selected interface. LINK UP means the interface reports being up; it does not prove internet access. Link speed is reported in megabits per second.'
    ][resourceIndex]
    parent:Overlay.overlay
    width:Math.min(850,parent ? parent.width-24:850)
    height:Math.min(600,parent ? parent.height-24:600)
    x:parent ? (parent.width-width)/2:0;y:parent ? (parent.height-height)/2:0
    padding:18;modal:true;focus:true;closePolicy:Popup.CloseOnEscape | Popup.CloseOnPressOutside
    background:Rectangle { color:'#09131e';border.color:inspector.tokens.accent;radius:3 }
    palette.button:'#152632';palette.buttonText:tokens.text;palette.text:tokens.text;palette.highlight:tokens.accent;palette.highlightedText:'#09131e'
    contentItem:ColumnLayout {
        property var atlasMotion:inspector.overview.atlasMotion
        spacing:10
        RowLayout {
            Layout.fillWidth:true
            Label { text:'TELEMETRY / '+inspector.channel.title;color:inspector.tokens.accent;font.family:'monospace';font.pixelSize:14;Layout.fillWidth:true;elide:Text.ElideRight }
            Button { objectName:'atlasTelemetryClose';text:'Close';onClicked:inspector.close();Accessible.name:'Close telemetry inspector' }
        }
        RowLayout {
            Repeater { model:['CPU','GPU','MEM','THERMAL','DISK','NET']
                Button { required property int index;required property string modelData;text:modelData;Layout.fillWidth:true;checkable:true;checked:inspector.resourceIndex===index;onClicked:inspector.resourceIndex=index;Accessible.name:'Inspect '+modelData }
            }
        }
        Label { text:inspector.source;textFormat:Text.PlainText;color:inspector.tokens.text;font.family:'monospace';font.pixelSize:11;Layout.fillWidth:true;elide:Text.ElideMiddle }
        Label { text:(inspector.snapshot.replaying ? 'REPLAY':inspector.snapshot.held ? 'HOLD':'LIVE')+' / '+inspector.channel.value;color:inspector.channel.tint;font.family:'monospace';font.pixelSize:20 }
        Item {
            Layout.fillWidth:true;Layout.fillHeight:true;Layout.minimumHeight:90
            SignalTrace {
                id:primary;contextDepth:inspector.resourceIndex<4;comparisonValues:inspector.paired ? inspector.channel.extra:[];objectName:'atlasTelemetryPrimary';anchors.fill:parent;showAxis:true;showTimeAxis:true;axisWidth:48
                values:inspector.channel.values;times:inspector.snapshot.sampleTimes || [];timeLabels:inspector.snapshot.sampleLabels || []
                tokens:inspector.tokens;tint:inspector.channel.tint;unit:inspector.unit;readingLabel:inspector.primaryName
                minimum:inspector.resourceIndex===3 ? Thermal.minimum(inspector.snapshot):0
                ceiling:inspector.resourceIndex<4 ? inspector.channel.maximum:Math.max(inspector.overview.maximum(values,1),inspector.overview.maximum(inspector.channel.extra,1))
                referenceLines:inspector.resourceIndex===3 ? Thermal.references(inspector.snapshot):[]
                barTopTrace:inspector.resourceIndex>=4;strokeWidth:1.3;plotStyle:inspector.resourceIndex>=4 ? 'bars':inspector.resourceIndex===1 ? 'comb':inspector.resourceIndex===2 ? 'steps':inspector.resourceIndex===3 ? 'points':'line';barOffset:inspector.resourceIndex>=4 ? -.55:0
                linkedCursor:inspector.overview.linkedCursor;cursor:inspector.snapshot.held || inspector.snapshot.replaying ? inspector.snapshot.position:-1
                MouseArea { id:hover;anchors.fill:parent;hoverEnabled:true;onPositionChanged:function(mouse){primary.publishHover(mouse.x)};onExited:primary.releaseHover();onClicked:function(mouse){var i=primary.nearestIndex(mouse.x);if(i>=0)monitor.inspect(i)}
                    ChartTooltip { tokens:inspector.tokens;visible:hover.containsMouse && primary.trackingCursor>=0;text:primary.hoverReading()+(inspector.paired ? '\n'+inspector.secondaryName+': '+inspector.overview.number(inspector.channel.extra[primary.trackingCursor],inspector.unit):'') }
                }
            }
            SignalTrace { barTopTrace:inspector.resourceIndex>=4;anchors.fill:parent;visible:inspector.paired;enabled:false;values:inspector.channel.extra;times:primary.times;tokens:inspector.tokens;tint:inspector.tokens.secondary;minimum:primary.minimum;ceiling:primary.ceiling;showTimeAxis:primary.showTimeAxis;axisWidth:primary.axisWidth;profileWidth:primary.profileWidth;drawGrid:false;plotStyle:primary.plotStyle;barOffset:inspector.resourceIndex>=4 ? .55:0;linkedCursor:inspector.overview.linkedCursor }
        }
        RowLayout { Layout.fillWidth:true
            Label { text:inspector.primaryName+' / WINDOW';color:inspector.channel.tint;font.family:'monospace';font.pixelSize:9 }
            InstrumentRange { objectName:'atlasInspectorPrimaryRange';Layout.fillWidth:true;Layout.preferredHeight:12;compact:true;tokens:inspector.tokens;tint:inspector.channel.tint;reading:inspector.currentPrimary;statistics:primary.statistics;minimum:primary.minimum;maximum:primary.ceiling;references:primary.referenceLines;unit:inspector.unit;previous:inspector.channel.values.length>1 ? inspector.channel.values[inspector.channel.values.length-2]:null }
        }
        GraphSummary { Layout.fillWidth:true;stats:primary.statistics;tokens:inspector.tokens;unit:' '+inspector.unit;deltaUnit:inspector.unit==='%' ? ' pp':inspector.unit;tint:inspector.channel.tint }
        RowLayout { visible:inspector.paired;Layout.fillWidth:true
            Label { text:inspector.secondaryName+' / WINDOW';color:inspector.tokens.secondary;font.family:'monospace';font.pixelSize:9 }
            InstrumentRange { objectName:'atlasInspectorSecondaryRange';Layout.fillWidth:true;Layout.preferredHeight:12;compact:true;tokens:inspector.tokens;tint:inspector.tokens.secondary;reading:inspector.currentSecondary;statistics:secondary.statistics;minimum:primary.minimum;maximum:primary.ceiling;unit:inspector.unit;previous:inspector.channel.extra.length>1 ? inspector.channel.extra[inspector.channel.extra.length-2]:null }
        }
        GraphSummary { visible:inspector.paired;Layout.fillWidth:true;stats:secondary.statistics;tokens:inspector.tokens;unit:' '+inspector.unit;deltaUnit:inspector.unit==='%' ? ' pp':inspector.unit;tint:inspector.tokens.secondary }
        SignalTrace { id:secondary;visible:false;values:inspector.channel.extra }
        Label { text:inspector.explanation;color:inspector.tokens.muted;wrapMode:Text.WordWrap;Layout.fillWidth:true;font.pixelSize:11 }
        Label { text:'Hover for exact readings · Click a sample to hold · Esc to close · Gaps mean unavailable';color:inspector.tokens.muted;wrapMode:Text.WordWrap;Layout.fillWidth:true;font.pixelSize:9 }
    }
    onClosed:primary.releaseHover()
}
