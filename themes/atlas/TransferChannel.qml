import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id:channel
    required property var tokens
    required property var snapshot
    required property string title
    required property string traceName
    required property var values
    required property var reading
    required property string readout
    required property string unit
    required property real ceiling
    property color tint:tokens.accent
    property var linkedCursor:null
    property alias trace:plot
    color:'#0a1520';border.color:tokens.line
    implicitHeight:252
    Rectangle { x:0;y:0;width:26;height:1;color:channel.tint;opacity:.8 }
    ColumnLayout {
        anchors.fill:parent;anchors.margins:8;spacing:4
        RowLayout { Layout.fillWidth:true
            Text { text:channel.title;color:channel.tint;font.family:'monospace';font.pixelSize:9;Layout.fillWidth:true }
            Text { text:'RATE';color:channel.tokens.muted;font.family:'monospace';font.pixelSize:7 }
        }
        Text { objectName:channel.traceName+'Reading';text:channel.readout;color:channel.tokens.text;font.family:'monospace';font.pixelSize:channel.width>260 ? 22:18;Layout.fillWidth:true;elide:Text.ElideRight }
        InstrumentRange { objectName:channel.traceName+'Range';Layout.fillWidth:true;Layout.preferredHeight:26;tokens:channel.tokens;tint:channel.tint;reading:channel.reading;previous:channel.values.length>1 ? channel.values[channel.values.length-2]:null;maximum:channel.ceiling;statistics:plot.statistics;unit:channel.unit }
        SignalTrace {
            id:plot;objectName:channel.traceName
            Layout.fillWidth:true;Layout.fillHeight:true;Layout.minimumHeight:75
            values:channel.values;times:channel.snapshot.sampleTimes || [];timeLabels:channel.snapshot.sampleLabels || []
            tokens:channel.tokens;tint:channel.tint;ceiling:channel.ceiling;readingLabel:channel.title;hoverUnit:channel.unit
            plotStyle:'comb';contextDepth:true;strokeWidth:1.3;fillArea:true;showAxis:true;showTimeAxis:true;axisWidth:32;profileWidth:width>230 ? 28:0
            readingDecimals:channel.unit==='MiB/s' ? 6:channel.unit==='KiB/s' ? 3:2
            linkedCursor:channel.linkedCursor;cursor:channel.snapshot.held || channel.snapshot.replaying ? channel.snapshot.position:-1
            MouseArea {
                id:inspect;objectName:channel.traceName+'Inspect';anchors.fill:parent;hoverEnabled:true;cursorShape:Qt.PointingHandCursor
                onPositionChanged:function(mouse){plot.publishHover(mouse.x)}
                onExited:plot.releaseHover()
                onClicked:function(mouse){var i=plot.nearestIndex(mouse.x);if(i>=0)monitor.inspect(i)}
                ChartTooltip { tokens:channel.tokens;visible:inspect.containsMouse && plot.trackingCursor>=0;text:plot.hoverReading() }
            }
        }
        HistoryRail { objectName:channel.traceName+'Rail';Layout.fillWidth:true;Layout.preferredHeight:14;trace:plot;tokens:channel.tokens }
        GraphSummary { Layout.fillWidth:true;stats:plot.statistics;tokens:channel.tokens;tint:channel.tint;unit:'';deltaUnit:'' }
    }
}
