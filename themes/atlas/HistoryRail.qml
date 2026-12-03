import QtQuick

// Each cell is one retained reading, not a decorative waveform.
Item {
    id:rail
    required property var trace
    required property var tokens
    property var secondary:[]
    property color secondaryTint:tokens.secondary || '#d799cf'
    readonly property bool paired:secondary.length>0
    readonly property int selected:trace.trackingCursor>=0 ? trace.trackingCursor:trace.cursor
    readonly property var stats:trace.statistics
    readonly property real scrollScale:trace.scrolling && trace.motionController.previousCount>0 ? 1+(trace.values.length/trace.motionController.previousCount-1)*(1-trace.scrollPhase):1
    readonly property real scrollOffset:trace.scrolling && trace.motionController.previousCount>0 ? (trace.motionController.previousCount-1-trace.motionController.previousLastIndex)*cells.width/trace.motionController.previousCount*(1-trace.scrollPhase):0
    function sampleAt(x){var n=trace.values.length;return n ? Math.max(0,Math.min(n-1,Math.floor((x-scrollOffset)/scrollScale/Math.max(1,cells.width)*n))):-1}
    function summary(value){return typeof value==='number' ? value.toFixed(Math.abs(value)<1 ? 2:1):'—'}
    Text { id:caption;width:Math.min(110,rail.width*.34);height:parent.height;text:'μ '+rail.summary(rail.stats.mean)+' / ↑ '+rail.summary(rail.stats.maximum);color:rail.tokens.muted;font.family:'monospace';font.pixelSize:7;verticalAlignment:Text.AlignVCenter;elide:Text.ElideRight }
    Canvas {
        id:cells;property int paintCount:0;objectName:rail.objectName+'Cells';anchors.left:caption.right;anchors.right:parent.right;anchors.top:parent.top;anchors.bottom:parent.bottom
        onWidthChanged:requestPaint();onHeightChanged:requestPaint()
        Connections { target:rail.trace;function onValuesChanged(){cells.requestPaint()} function onCeilingChanged(){cells.requestPaint()} function onMinimumChanged(){cells.requestPaint()} function onArrivalChanged(){if(rail.visible)cells.requestPaint()} function onScrollPhaseChanged(){if(rail.visible)cells.requestPaint()} function onTrackingCursorChanged(){cells.requestPaint()} function onCursorChanged(){cells.requestPaint()} }
        Connections { target:rail;function onSecondaryChanged(){cells.requestPaint()} function onTokensChanged(){cells.requestPaint()} }
        onPaint:{
            paintCount++;var c=getContext('2d');c.reset();var values=rail.trace.values,n=values.length;if(!n)return
            var step=width/n,rowHeight=rail.paired ? height/2:height
            for(var row=0;row<(rail.paired ? 2:1);row++){
                var data=row ? rail.secondary:values;c.fillStyle=row ? rail.secondaryTint:rail.trace.tint
                for(var i=0;i<n;i++){
                    if(typeof data[i]!=='number')continue
                    var fraction=rail.trace.fraction(data[i]);c.globalAlpha=.16+.68*fraction
                    if(i===n-1)c.globalAlpha*=.4+.6*rail.trace.arrival
                    var left=i*step*rail.scrollScale+rail.scrollOffset,right=Math.min(width,left+step*rail.scrollScale-1);left=Math.max(0,left);if(right>left)c.fillRect(left,row*rowHeight+2,right-left,Math.max(1,rowHeight-3))
                }
            }
            c.globalAlpha=1
            if(rail.selected>=0 && rail.selected<n){c.strokeStyle=rail.tokens.text || rail.tokens.accent;c.lineWidth=1;c.strokeRect(rail.selected*step*rail.scrollScale+rail.scrollOffset,1,Math.max(1,step*rail.scrollScale-1),height-2)}
        }
        MouseArea { anchors.fill:parent;hoverEnabled:true
            onPositionChanged:function(mouse){var n=rail.trace.values.length,i=rail.sampleAt(mouse.x);if(n)rail.trace.publishHover(rail.trace.xAt(i))}
            onExited:rail.trace.releaseHover()
            onClicked:function(mouse){var n=rail.trace.values.length;if(n)monitor.inspect(rail.sampleAt(mouse.x))}
        }
    }
    Accessible.name:'Retained sample intensity rail'
    Accessible.description:'One cell per retained reading; brightness is relative to the chart scale. Empty cells mean unavailable. Mean and high use known samples.'
}
