import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "TemperaturePlot.js" as Thermal

Rectangle {
    id:deck
    required property var snapshot
    required property var tokens
    property var linkedCursor:null
    readonly property bool keyboardBusy:visible && detailsFocused()
    function detailsFocused(){for(var i=0;i<thermalChannels.count;i++){var item=thermalChannels.itemAt(i);if(item && item.keyboardBusy)return true}return false}
    function margin(index){
        var gpu=snapshot.gpu || {},record=Thermal.record(snapshot),unit=snapshot.temperatureUnit || 'C'
        if(index===0){var critical=typeof record.critical==='number',limit=critical ? record.critical:record.high;if(typeof limit!=='number')return 'NO HW LIMIT';if(typeof record.temperature!=='number')return 'TO LIMIT —';return (critical ? 'TO CRIT ':'TO HIGH ')+(Thermal.display(limit,unit)-Thermal.display(record.temperature,unit)).toFixed(1)+'°'+unit}
        if(index===1)return typeof gpu.powerLimit==='number' && gpu.powerLimit>0 && typeof gpu.power==='number' ? 'TO LIMIT '+(gpu.powerLimit-gpu.power).toFixed(1)+' W':'LIMIT N/A'
        return typeof gpu.fan==='number' ? 'TO 100% '+(100-gpu.fan).toFixed(0)+' pp':'DUTY N/A'
    }
    signal explain(string title,string body)
    color:'#09131e';border.color:tokens.line
    function temperatures(){return Thermal.values(snapshot)}
    function scale(values,floor){var peak=floor;for(var i=0;i<values.length;i++)if(typeof values[i]==='number')peak=Math.max(peak,values[i]*1.1);return peak}
    readonly property var channels:[
        {name:'SENSOR / THERMAL',key:'atlasThermalHistory',values:temperatures(),unit:snapshot.temperatureUnit==='F' ? '°F':'°C',reading:Thermal.format(Thermal.record(snapshot).temperature,snapshot.temperatureUnit),ceiling:Thermal.maximum(snapshot),tint:tokens.secondary,description:'Selected sensor: '+(Thermal.record(snapshot).label || 'GPU')+'. Traces use retained readings for this sensor identity. Dashed limits are high/critical values reported by hardware at the inspected sample, when provided; they are not user alert thresholds. GPU default uses NVML and shows no invented hardware limits.'},
        {name:'GPU / BOARD POWER',key:'atlasPowerHistory',values:snapshot.gpuPowerHistory || [],unit:'W',reading:snapshot.gpu && typeof snapshot.gpu.power==='number' ? snapshot.gpu.power.toFixed(1)+' W':'—',ceiling:scale(snapshot.gpuPowerHistory || [],snapshot.gpu && snapshot.gpu.powerLimit ? snapshot.gpu.powerLimit:100),tint:tokens.accent,description:'Graphics-card power reported by NVML, in watts. This is not motherboard or whole-computer power. The chart scale includes the configured GPU power limit when available.'},
        {name:'GPU / FAN DUTY',key:'atlasFanHistory',values:snapshot.gpuFanHistory || [],unit:'%',reading:snapshot.gpu && typeof snapshot.gpu.fan==='number' ? snapshot.gpu.fan.toFixed(0)+'%':'—',ceiling:100,tint:'#bcbd81',description:'GPU fan speed reported by NVML as a percentage of maximum, not RPM. A known zero remains zero; missing readings stay gaps. This does not measure case or motherboard fans.'}
    ]
    RowLayout {
        anchors.fill:parent;anchors.margins:8;spacing:6
        Repeater {
            id:thermalChannels;model:3
            Rectangle {
                id:instrument;required property int index
                readonly property var modelData:deck.channels[index]
                readonly property bool keyboardBusy:details.activeFocus
                Layout.fillWidth:true;Layout.fillHeight:true;color:'#0a1520';border.color:deck.tokens.line
                Rectangle { x:0;y:0;width:20;height:1;color:instrument.modelData.tint }
                ColumnLayout { anchors.fill:parent;anchors.margins:6;spacing:4
                Text { Layout.fillWidth:true;text:modelData.name+'\n'+(modelData.key==='atlasThermalHistory' ? (Thermal.record(deck.snapshot).label || 'Sensor unavailable'):((deck.snapshot.gpu || {}).name || 'GPU unavailable'));maximumLineCount:2;color:deck.tokens.muted;font.family:'monospace';font.pixelSize:8;elide:Text.ElideRight }
                RowLayout { Layout.fillWidth:true
                    Text { text:modelData.reading;color:modelData.tint;font.family:'monospace';font.pixelSize:instrument.width>230 ? 24:20;Layout.fillWidth:true;Layout.minimumWidth:0;elide:Text.ElideRight }
                    Item { Layout.fillWidth:true }
                    Text { objectName:modelData.key+'Margin';text:deck.margin(instrument.index);color:deck.tokens.muted;font.family:'monospace';font.pixelSize:7;Layout.maximumWidth:instrument.width*.46;elide:Text.ElideRight }
                }
                InstrumentRange { id:thermalRange;objectName:modelData.key+'Range';Layout.fillWidth:true;Layout.preferredHeight:26;tokens:deck.tokens;reading:modelData.key==='atlasThermalHistory' ? Thermal.display(Thermal.record(deck.snapshot).temperature,deck.snapshot.temperatureUnit):deck.snapshot.gpu ? (modelData.key==='atlasPowerHistory' ? deck.snapshot.gpu.power:deck.snapshot.gpu.fan):null;previous:thermalTrace.values.length>1 ? thermalTrace.values[thermalTrace.values.length-2]:null;statistics:thermalTrace.statistics;minimum:thermalTrace.minimum;maximum:thermalTrace.ceiling;references:thermalTrace.referenceLines;tint:modelData.tint;unit:modelData.unit }
                RowLayout { Layout.fillWidth:true;Layout.fillHeight:true;spacing:4
                SignalTrace {
                    id:thermalTrace;contextDepth:true;plotStyle:modelData.key==='atlasPowerHistory' ? 'comb':modelData.key==='atlasFanHistory' ? 'steps':'points';objectName:modelData.key
                    Layout.fillWidth:true;Layout.fillHeight:true;Layout.minimumHeight:65
                    values:modelData.values;times:deck.snapshot.sampleTimes || [];timeLabels:deck.snapshot.sampleLabels || []
                    tokens:deck.tokens;tint:modelData.tint;ceiling:modelData.key==='atlasThermalHistory' ? modelData.ceiling:deck.scale(modelData.values,modelData.ceiling)
                    minimum:modelData.key==='atlasThermalHistory' ? Thermal.minimum(deck.snapshot):0;referenceLines:modelData.key==='atlasThermalHistory' ? Thermal.references(deck.snapshot):modelData.key==='atlasPowerHistory' && deck.snapshot.gpu && typeof deck.snapshot.gpu.powerLimit==='number' && deck.snapshot.gpu.powerLimit>0 ? [{value:deck.snapshot.gpu.powerLimit,label:'GPU LIMIT',color:'#d6bf87'}]:[]
                    unit:modelData.unit;hoverUnit:modelData.unit;readingLabel:modelData.name
                    linkedCursor:deck.linkedCursor;cursor:deck.snapshot.held || deck.snapshot.replaying ? deck.snapshot.position:-1
                    showAxis:true;axisWidth:38;profileWidth:width>300 ? 34:0;fillArea:true;showTimeAxis:true
                    HoverHandler { id:readingHover }
                    ChartTooltip { tokens:deck.tokens;visible:readingHover.hovered && parent.trackingCursor>=0;text:parent.hoverReading() }
                    TapHandler { onTapped:function(eventPoint){var i=parent.nearestIndex(eventPoint.position.x);if(i>=0)monitor.inspect(i)} }
                }
                LevelColumn { objectName:modelData.key+'Level';Layout.preferredWidth:26;Layout.fillHeight:true;tokens:deck.tokens;tint:modelData.tint;reading:thermalRange.reading;previous:thermalRange.previous;minimum:thermalTrace.minimum;maximum:thermalTrace.ceiling;references:thermalTrace.referenceLines;unit:modelData.unit }
                }
                HistoryRail { objectName:modelData.key+'Rail';Layout.fillWidth:true;Layout.preferredHeight:15;trace:thermalTrace;tokens:deck.tokens }
                GraphSummary { Layout.fillWidth:true;stats:thermalTrace.statistics;tokens:deck.tokens;unit:' '+modelData.unit;deltaUnit:modelData.unit==='%' ? ' pp':' '+modelData.unit;tint:modelData.tint }
                Button {
                    id:details;objectName:modelData.key+'Guide';text:'Sensor details';flat:true;padding:3
                    contentItem:Text { text:parent.text;color:deck.tokens.muted;font.pixelSize:9;font.family:'monospace' }
                    background:Rectangle { color:parent.hovered ? '#172936':'transparent';border.color:parent.activeFocus ? deck.tokens.accent:'transparent' }
                    onClicked:deck.explain(modelData.name,modelData.description+' The horizontal strip uses the chart scale: a thin band marks the retained measured range, a diamond marks the retained mean, and a bright marker follows the current reading. Missing current readings show N/A; historical summaries remain available. Hardware limit marks are not alert thresholds. TO HIGH/CRIT and TO LIMIT are reported limit minus current reading; a negative result means that reading is above that limit. Temperature differences use the selected unit. TO 100% is remaining fan duty in percentage points, not cooling capacity.')
                }
                }
            }
        }
    }
}
