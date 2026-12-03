import QtQuick

Item {
    id:meter
    required property var tokens
    property var reading:null
    property var previous:null
    property real minimum:0
    property var references:[]
    property real maximum:100
    property color tint:tokens.accent
    property string unit:'%'
    property var motionController:{var item=parent;while(item){if(typeof item.atlasMotion!=='undefined')return item.atlasMotion;item=item.parent}return null}
    readonly property bool known:typeof reading==='number' && isFinite(reading)
    readonly property real progress:motionController ? motionController.progress:1
    readonly property var displayed:known ? (typeof previous==='number' && isFinite(previous) ? previous+(reading-previous)*progress:reading):null
    readonly property real fraction:known ? Math.max(0,Math.min(1,(displayed-minimum)/Math.max(.0001,maximum-minimum))):0
    Canvas {
        id:column;anchors.fill:parent;property int paintCount:0
        onWidthChanged:requestPaint();onHeightChanged:requestPaint()
        Connections { target:meter;function onFractionChanged(){if(meter.visible)column.requestPaint()} function onKnownChanged(){column.requestPaint()} function onMaximumChanged(){column.requestPaint()} function onMinimumChanged(){column.requestPaint()} function onReferencesChanged(){column.requestPaint()} function onTokensChanged(){column.requestPaint()} }
        onPaint:{
            paintCount++;var c=getContext('2d');c.reset();var top=9,bottom=Math.max(top+1,height-10),span=bottom-top,left=3,w=Math.max(3,width-16),steps=16
            c.fillStyle=meter.tokens.muted;c.font='6px monospace';c.textAlign='left';c.fillText(meter.maximum.toFixed(0)+meter.unit,left,6);c.fillText(meter.known ? meter.minimum.toFixed(0):'N/A',left,height-1)
            for(var i=0;i<steps;i++){
                var y=bottom-(i+1)*span/steps,h=Math.max(.5,span/steps-1)
                c.fillStyle=meter.tokens.line;c.globalAlpha=.55;c.fillRect(left,y,w,h)
                var fill=Math.max(0,Math.min(1,meter.fraction*steps-i));if(fill>0){c.fillStyle=meter.tint;c.globalAlpha=.3+.7*fill;c.fillRect(left,y,w,h)}
            }
            c.globalAlpha=1
            for(var r=0;r<meter.references.length;r++){var reference=meter.references[r];if(typeof reference.value!=='number' || reference.value<meter.minimum || reference.value>meter.maximum)continue;var ry=bottom-(reference.value-meter.minimum)/Math.max(.0001,meter.maximum-meter.minimum)*span;c.fillStyle=reference.color || meter.tokens.muted;c.fillRect(left,ry,w,1)}
            if(meter.known){var y=bottom-meter.fraction*span;c.fillStyle=meter.tokens.text || meter.tint;c.fillRect(left+w+2,y-1,4,2)}
        }
    }
    Accessible.name:'Calibrated '+unit+' level'
    Accessible.description:known ? reading.toFixed(1)+unit+' on a '+minimum+' to '+maximum+unit+' scale':'Reading unavailable'
}
