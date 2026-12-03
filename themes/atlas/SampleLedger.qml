import QtQuick

Item {
    id:ledger
    required property var trace
    required property var secondary
    required property var tokens
    property string primaryLabel:'READ'
    property string secondaryLabel:'WRITE'
    property int fontSize:7
    property int readingDecimals:-1
    readonly property int rowCount:Math.min(5,trace.values.length)
    function revealValue(series,index){var value=series[index];if(index===trace.values.length-1 && index>0 && typeof value==='number' && typeof series[index-1]==='number' && value!==series[index-1])return series[index-1]+(value-series[index-1])*(trace.motionController ? trace.motionController.progress:1);return value}
    function reading(value){if(typeof value!=='number')return '—';var result=value.toFixed(readingDecimals>=0 ? readingDecimals:Math.abs(value)<10 ? 1:0);return readingDecimals>=0 ? result.replace(/(\.\d*?)0+$/,'$1').replace(/\.$/,''):result}
    Rectangle { x:0;y:0;width:1;height:parent.height;color:ledger.tokens.line }
    Row {
        x:5;y:0;width:parent.width-7
        Text { width:parent.width*.32;text:'T−s';color:ledger.tokens.muted;font.family:'monospace';font.pixelSize:Math.max(6,ledger.fontSize-1) }
        Text { width:parent.width*.34;text:ledger.primaryLabel;color:ledger.trace.tint;font.family:'monospace';font.pixelSize:Math.max(6,ledger.fontSize-1);horizontalAlignment:Text.AlignRight }
        Text { width:parent.width*.34;text:ledger.secondaryLabel;color:ledger.tokens.secondary;font.family:'monospace';font.pixelSize:Math.max(6,ledger.fontSize-1);horizontalAlignment:Text.AlignRight }
    }
    Repeater {
        model:ledger.rowCount
        Item {
            id:row;required property int index
            readonly property int sample:ledger.trace.values.length-ledger.rowCount+index
            readonly property var first:ledger.trace.values[sample]
            readonly property var second:ledger.secondary[sample]
            readonly property real rowHeight:Math.max(6,(ledger.height-12)/Math.max(1,ledger.rowCount))
            x:5;y:12+index*rowHeight;width:ledger.width-7;height:rowHeight
            Rectangle { anchors.fill:parent;color:ledger.tokens.accent;opacity:ledger.trace.trackingCursor===row.sample ? .13:0 }
            Rectangle { anchors.right:parent.right;y:parent.height*.16;height:Math.max(1,parent.height*.3);width:typeof row.first==='number' ? parent.width*.65*ledger.trace.fraction(ledger.revealValue(ledger.trace.values,row.sample)):0;color:ledger.trace.tint;opacity:.13 }
            Rectangle { anchors.right:parent.right;y:parent.height*.54;height:Math.max(1,parent.height*.3);width:typeof row.second==='number' ? parent.width*.65*ledger.trace.fraction(ledger.revealValue(ledger.secondary,row.sample)):0;color:ledger.tokens.secondary;opacity:.13 }
            Row {
                anchors.fill:parent
                Text { width:parent.width*.32;height:parent.height;text:ledger.trace.times.length>row.sample ? (ledger.trace.times[ledger.trace.times.length-1]-ledger.trace.times[row.sample]).toFixed(0):'—';color:ledger.tokens.muted;font.family:'monospace';font.pixelSize:ledger.fontSize;verticalAlignment:Text.AlignVCenter }
                Text { width:parent.width*.34;height:parent.height;text:ledger.reading(row.first);color:ledger.trace.tint;font.family:'monospace';font.pixelSize:ledger.fontSize;horizontalAlignment:Text.AlignRight;verticalAlignment:Text.AlignVCenter }
                Text { width:parent.width*.34;height:parent.height;text:ledger.reading(row.second);color:ledger.tokens.secondary;font.family:'monospace';font.pixelSize:ledger.fontSize;horizontalAlignment:Text.AlignRight;verticalAlignment:Text.AlignVCenter }
            }
            MouseArea { anchors.fill:parent;hoverEnabled:true;onEntered:ledger.trace.publishHover(ledger.trace.xAt(row.sample));onExited:ledger.trace.releaseHover();onClicked:monitor.inspect(row.sample) }
            Accessible.name:'Recent sample '+(ledger.trace.timeLabels[row.sample] || '')+', '+ledger.primaryLabel+' '+ledger.reading(row.first)+', '+ledger.secondaryLabel+' '+ledger.reading(row.second)
        }
    }
}
