import QtQuick

// Static grids and value-axis labels are independent of arrival/scroll clocks.
Canvas {
    id:backdrop
    required property var trace
    objectName:trace.objectName+'Backdrop'
    property int paintCount:0
    readonly property var settings:[trace.tokens,trace.axisLabels,trace.minimum,trace.ceiling,trace.axisWidth,trace.profileWidth,trace.plotStyle,trace.showAxis,trace.showTimeAxis,trace.drawGrid,trace.fillArea]
    onSettingsChanged:requestPaint()
    onWidthChanged:requestPaint()
    onHeightChanged:requestPaint()
    onPaint:{
        paintCount++
        var c=getContext('2d');c.reset()
        var left=Math.max(4,trace.axisWidth)+trace.plotInset,bottom=height-(trace.showTimeAxis && height>=65 ? 22:8),top=8,span=Math.max(1,bottom-top)
        if(trace.drawGrid && height>=65){
            c.strokeStyle=trace.tokens.line;c.globalAlpha=.28;c.lineWidth=.5
            for(var minor=1;minor<16;minor++){var mx=left+(trace.plotRight-left)*minor/16;c.beginPath();c.moveTo(mx,top);c.lineTo(mx,bottom);c.stroke()}
            for(var minor=1;minor<8;minor++){var my=top+span*minor/8;c.beginPath();c.moveTo(left,my);c.lineTo(trace.plotRight,my);c.stroke()}
            c.globalAlpha=1
        }
        if(trace.drawGrid){
            c.lineWidth=1;c.strokeStyle=trace.tokens.line
            for(var j=0;j<=4;j++){var gy=top+span*j/4;c.beginPath();c.moveTo(left,gy);c.lineTo(trace.plotRight,gy);c.stroke()}
        }
        if(trace.showAxis){
            c.fillStyle=trace.tokens.muted;c.font='9px monospace';c.textAlign='right'
            for(var tick=0;tick<=2;tick++){
                var label=trace.axisLabels[tick]
                c.fillText(label,left-7,top+span*tick/2+3)
            }
        }
        if(trace.fillArea){
            c.strokeStyle=trace.tokens.line;c.lineWidth=.5
            for(var column=1;column<8;column++){var gx=left+(trace.plotRight-left)*column/8;c.beginPath();c.moveTo(gx,top);c.lineTo(gx,bottom);c.stroke()}
        }
    }
}
