import QtQuick

Canvas {
    id: trace
    readonly property real maxTimeGap: {
        var gaps=[]
        for(var i=1;i<times.length;i++) if(times[i]>times[i-1]) gaps.push(times[i]-times[i-1])
        gaps.sort((a,b)=>a-b)
        return gaps.length ? Math.min(5,Math.max(1,gaps[Math.floor((gaps.length-1)/2)]))*2.5 : 3.75
    }
    function timeGap(index) { return index>0 && times[index]-times[index-1]>maxTimeGap }

    property int paintCount: 0
    property var values: []
    property var times: []
    property var tokens: ({line:'#243650', muted:'#96acc9', accent:'#66f4d5'})
    property color tint: tokens.accent
    property real ceiling: 100
    readonly property real scaleCeiling:Math.max(0.000000001,ceiling)
    function axisLabel(value){
        var decimals=scaleCeiling<1 ? Math.min(8,Math.ceil(-Math.log(scaleCeiling)/Math.LN10)+1):scaleCeiling<100 ? 1:0
        var label=value.toFixed(decimals);return (decimals>0 ? label.replace(/\.?0+$/,''):label)+unit
    }
    readonly property var axisLabels:[axisLabel(scaleCeiling),axisLabel(scaleCeiling/2),'0'+unit]
    property int cursor: -1
    property int hoverCursor: -1
    onHoverCursorChanged: requestPaint()
    property bool showEndpoint: false
    property bool fillArea: false
    property bool drawGrid: true
    property bool showAxis: false
    property int axisWidth: 0
    property string unit: ''
    onValuesChanged: requestPaint()
    onTimesChanged: requestPaint()
    onTokensChanged: requestPaint()
    onTintChanged: requestPaint()
    onCeilingChanged: requestPaint()
    onCursorChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onShowEndpointChanged: requestPaint()
    onFillAreaChanged: requestPaint()
    onDrawGridChanged: requestPaint()
    onShowAxisChanged: requestPaint()
    onAxisWidthChanged: requestPaint()
    function xAt(index) {
        var left=Math.max(4,axisWidth)
        return times.length>1 ? (times[index]-times[0])/Math.max(.001,times[times.length-1]-times[0])*(width-left-4)+left : width-4
    }
    function nearestIndex(x) {
        if(!times.length)return -1
        var best=0,distance=Infinity
        for(var i=0;i<times.length;i++){var d=Math.abs(xAt(i)-x);if(d<distance){distance=d;best=i}}
        return best
    }
    onPaint: {
        paintCount += 1
        var c=getContext('2d');c.reset()
        var left=Math.max(4,axisWidth), bottom=height-8, top=8, span=Math.max(1,bottom-top)
        if(drawGrid){
            c.lineWidth=1;c.strokeStyle=tokens.line
            for(var j=0;j<=4;j++){var gy=top+span*j/4;c.beginPath();c.moveTo(left,gy);c.lineTo(width-4,gy);c.stroke()}
        }
        if(showAxis){
            c.fillStyle=tokens.muted;c.font='10px sans-serif';c.textAlign='right'
            for(var tick=0;tick<=2;tick++){
                var label=axisLabels[tick]
                c.fillText(label,left-7,top+span*tick/2+3)
            }
        }
        if(fillArea){
            c.strokeStyle=tokens.line;c.lineWidth=.5
            for(var column=1;column<8;column++){var gx=left+(width-left-4)*column/8;c.beginPath();c.moveTo(gx,top);c.lineTo(gx,bottom);c.stroke()}
            var wash=c.createLinearGradient(0,top,0,bottom)
            var col=Qt.color(tint);wash.addColorStop(0,Qt.rgba(col.r,col.g,col.b,.18).toString());wash.addColorStop(1,Qt.rgba(col.r,col.g,col.b,.015).toString())
            c.fillStyle=wash
            var first=-1
            for(var sample=0;sample<=values.length;sample++){
                if(timeGap(sample) && first>=0){c.lineTo(xAt(sample-1),bottom);c.closePath();c.fill();first=-1}
                if(sample<values.length && typeof values[sample]==='number'){
                    var px=xAt(sample),py=bottom-Math.max(0,Math.min(scaleCeiling,values[sample]))/scaleCeiling*span
                    if(first<0){first=sample;c.beginPath();c.moveTo(px,bottom)}
                    c.lineTo(px,py)
                }else if(first>=0){c.lineTo(xAt(sample-1),bottom);c.closePath();c.fill();first=-1}
            }
        }
        c.strokeStyle=tint;c.lineWidth=2;c.beginPath()
        var connected=false
        for(var i=0;i<values.length;i++){
            if(timeGap(i))connected=false
            if(typeof values[i] !== 'number'){connected=false;continue}
            var x=xAt(i),y=bottom-Math.max(0,Math.min(scaleCeiling,values[i]))/scaleCeiling*span
            if(connected)c.lineTo(x,y);else c.moveTo(x,y)
            connected=true
        }
        c.stroke();c.fillStyle=tint
        for(var k=0;k<values.length;k++){
            if(typeof values[k] !== 'number')continue
            var isolated=(k===0 || typeof values[k-1]!=='number') && (k===values.length-1 || typeof values[k+1]!=='number')
            if(values.length>=30 && !isolated)continue
            c.beginPath();c.arc(xAt(k),bottom-Math.max(0,Math.min(scaleCeiling,values[k]))/scaleCeiling*span,2,0,Math.PI*2);c.fill()
        }
        if(showEndpoint && values.length && typeof values[values.length-1]==='number'){
            var last=values.length-1,ex=xAt(last),ey=bottom-Math.max(0,Math.min(scaleCeiling,values[last]))/scaleCeiling*span
            c.fillStyle=tint;c.globalAlpha=.12;c.beginPath();c.arc(ex,ey,7,0,Math.PI*2);c.fill()
            c.globalAlpha=1;c.beginPath();c.arc(ex,ey,2.5,0,Math.PI*2);c.fill()
        }
        if(hoverCursor>=0 && hoverCursor<times.length){
            c.strokeStyle=tokens.accent;c.lineWidth=1;c.globalAlpha=.5;c.beginPath();c.moveTo(xAt(hoverCursor),top);c.lineTo(xAt(hoverCursor),bottom);c.stroke();c.globalAlpha=1
            if(typeof values[hoverCursor]==='number'){var hy=bottom-Math.max(0,Math.min(scaleCeiling,values[hoverCursor]))/scaleCeiling*span;c.strokeStyle=tokens.text || tokens.accent;c.beginPath();c.arc(xAt(hoverCursor),hy,4,0,Math.PI*2);c.stroke()}
        }
        if(cursor>=0 && cursor<times.length){
            c.strokeStyle=tokens.muted;c.lineWidth=1;c.setLineDash([3,4]);c.beginPath();c.moveTo(xAt(cursor),top);c.lineTo(xAt(cursor),bottom);c.stroke()
        }
    }
}
