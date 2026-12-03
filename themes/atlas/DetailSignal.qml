import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id:card
    required property var tokens
    required property var snapshot
    required property var values
    required property var reading
    required property string title
    required property string traceName
    required property string legendName
    property color tint:tokens.accent
    property string plotStyle:'line'
    property bool autoRange:true
    property var linkedCursor:null
    readonly property bool keyboardBusy:rangeButton.activeFocus || legendButton.activeFocus
    readonly property real ceiling:{var peak=0;for(var i=0;i<values.length;i++)if(typeof values[i]==='number')peak=Math.max(peak,values[i]);return autoRange ? Math.min(100,Math.max(10,Math.ceil(peak*1.15/10)*10)):100}
    signal explain()
    objectName:traceName+'Panel';color:'#09131e';border.color:tokens.line
    Rectangle { x:0;y:0;width:28;height:1;color:card.tint }
    component Control:Button {
        id:control;padding:4
        contentItem:Text { text:control.text;color:card.tint;font.family:'monospace';font.pixelSize:9 }
        background:Rectangle { color:control.hovered ? '#1b303d':'#0b1722';border.color:control.activeFocus ? card.tint:card.tokens.line }
    }
    ColumnLayout {
        anchors.fill:parent;anchors.margins:10;spacing:4
        RowLayout { Layout.fillWidth:true
            Text { text:card.title;color:card.tint;font.family:'monospace';font.pixelSize:9;Layout.fillWidth:true;elide:Text.ElideRight }
            Control { id:rangeButton;objectName:card.traceName+'Scale';text:card.autoRange ? 'AUTO':'100%';onClicked:card.autoRange=!card.autoRange;Accessible.name:'Toggle '+card.title+' auto range or fixed capacity' }
            Control { id:legendButton;objectName:card.legendName;text:'Guide';onClicked:card.explain() }
        }
        RowLayout { Layout.fillWidth:true
            Text { text:typeof card.reading==='number' ? card.reading.toFixed(1)+'%':'—';color:card.tokens.text;font.family:'monospace';font.pixelSize:24 }
            Item { Layout.fillWidth:true }
            Text { text:'0–'+card.ceiling.toFixed(0)+'% / SCALE';color:card.tokens.muted;font.family:'monospace';font.pixelSize:8 }
        }
        InstrumentRange { objectName:card.traceName+'Range';Layout.fillWidth:true;Layout.preferredHeight:12;compact:true;tokens:card.tokens;tint:card.tint;reading:card.reading;previous:card.values.length>1 ? card.values[card.values.length-2]:null;maximum:card.ceiling;statistics:plot.statistics;unit:'%' }
        SignalTrace { id:plot;objectName:card.traceName;Layout.fillWidth:true;Layout.fillHeight:true;Layout.minimumHeight:65;contextDepth:true;plotStyle:card.plotStyle;strokeWidth:1.3;values:card.values;times:card.snapshot.sampleTimes || [];timeLabels:card.snapshot.sampleLabels || [];tokens:card.tokens;tint:card.tint;readingLabel:card.title;linkedCursor:card.linkedCursor;cursor:card.snapshot.held || card.snapshot.replaying ? card.snapshot.position:-1;showAxis:true;showTimeAxis:true;axisWidth:36;ceiling:card.ceiling;unit:'%';fillArea:true
            MouseArea { id:hover;anchors.fill:parent;hoverEnabled:true;cursorShape:Qt.PointingHandCursor;onPositionChanged:function(mouse){plot.publishHover(mouse.x)};onExited:plot.releaseHover();onClicked:function(mouse){var i=plot.nearestIndex(mouse.x);if(i>=0)monitor.inspect(i)}
                ChartTooltip { tokens:card.tokens;visible:hover.containsMouse && plot.trackingCursor>=0;text:plot.hoverReading() }
            }
        }
        HistoryRail { objectName:card.traceName+'Rail';Layout.fillWidth:true;Layout.preferredHeight:14;trace:plot;tokens:card.tokens }
        GraphSummary { Layout.fillWidth:true;stats:plot.statistics;tokens:card.tokens;tint:card.tint;unit:'%';deltaUnit:' pp' }
    }
}
