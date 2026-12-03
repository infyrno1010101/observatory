import QtQuick
import QtQuick.Layouts

Rectangle {
    id:channel
    required property var tokens
    required property var snapshot
    required property var values
    required property var hostValues
    required property var reading
    required property string readout
    required property string title
    required property string traceName
    property string readingLabel:title
    property var linkedCursor:null
    property color tint:tokens.accent
    property real ceiling:100
    property string plotStyle:'comb'
    property alias trace:plot
    color:'#09131e';border.color:tokens.line
    ColumnLayout {
        anchors.fill:parent;anchors.margins:6;spacing:3
        RowLayout { Layout.fillWidth:true
            Text { text:channel.title;color:channel.tint;font.family:'monospace';font.pixelSize:8;Layout.fillWidth:true;elide:Text.ElideRight }
            Text { objectName:channel.traceName+'Reading';text:channel.readout;color:channel.tokens.text;font.family:'monospace';font.pixelSize:11 }
        }
        InstrumentRange { objectName:channel.traceName+'Range';Layout.fillWidth:true;Layout.preferredHeight:12;compact:true;tokens:channel.tokens;tint:channel.tint;reading:channel.reading;previous:channel.values.length>1 ? channel.values[channel.values.length-2]:null;maximum:channel.ceiling;statistics:plot.statistics;unit:'%' }
        Item { Layout.fillWidth:true;Layout.fillHeight:true;Layout.minimumHeight:35
            SignalTrace { id:plot;objectName:channel.traceName;anchors.fill:parent;contextDepth:true;comparisonValues:channel.hostValues;comparisonTint:'#536b7c';plotStyle:channel.plotStyle;strokeWidth:1.3;fillArea:true;showAxis:true;showTimeAxis:true;axisWidth:32;profileWidth:width>260 ? 30:0;unit:'%';ceiling:channel.ceiling;values:channel.values;times:channel.snapshot.sampleTimes || [];timeLabels:channel.snapshot.sampleLabels || [];tokens:channel.tokens;tint:channel.tint;readingLabel:channel.readingLabel;linkedCursor:channel.linkedCursor;cursor:channel.snapshot.held || channel.snapshot.replaying ? channel.snapshot.position:-1 }
            SignalTrace { objectName:channel.traceName+'Host';anchors.fill:parent;values:channel.hostValues;times:plot.times;timeLabels:plot.timeLabels;tokens:channel.tokens;tint:'#536b7c';comparisonTint:channel.tint;drawGrid:false;showTimeAxis:plot.showTimeAxis;axisWidth:plot.axisWidth;profileWidth:plot.profileWidth;ceiling:plot.ceiling;plotStyle:'line';linkedCursor:channel.linkedCursor;enabled:false }
            MouseArea { id:hover;objectName:channel.traceName+'Inspect';anchors.fill:parent;hoverEnabled:true;cursorShape:Qt.PointingHandCursor
                onPositionChanged:function(mouse){plot.publishHover(mouse.x)};onExited:plot.releaseHover();onClicked:function(mouse){var i=plot.nearestIndex(mouse.x);if(i>=0)monitor.inspect(i)}
                ChartTooltip { tokens:channel.tokens;visible:hover.containsMouse && plot.trackingCursor>=0;text:plot.hoverReading()+'\nHost '+(typeof channel.hostValues[plot.trackingCursor]==='number' ? channel.hostValues[plot.trackingCursor].toFixed(2)+'%':'unavailable') }
            }
        }
        HistoryRail { objectName:channel.traceName+'Rail';Layout.fillWidth:true;Layout.preferredHeight:12;trace:plot;tokens:channel.tokens }
    }
}
