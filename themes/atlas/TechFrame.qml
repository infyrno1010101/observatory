import QtQuick

Canvas {
    id:frame
    property color tint:'#63eadb'
    property color line:'#243746'
    property bool prominent:false
    property color topColor:'#0b1520'
    property color bottomColor:'#09121c'
    onTopColorChanged:requestPaint()
    onBottomColorChanged:requestPaint()
    onWidthChanged:requestPaint()
    onHeightChanged:requestPaint()
    onTintChanged:requestPaint()
    onLineChanged:requestPaint()
    onProminentChanged:requestPaint()
    onPaint:{
        var c=getContext('2d');c.reset()
        c.fillStyle=topColor;c.fillRect(0,0,width,height)
        c.fillStyle=bottomColor;c.fillRect(1,1,width-2,Math.max(0,height-2))
        c.strokeStyle=line;c.lineWidth=1;c.strokeRect(.5,.5,width-1,height-1)
        c.globalAlpha=.7;c.strokeStyle=tint;c.lineWidth=1;c.beginPath();c.moveTo(10,.5);c.lineTo(prominent ? 64:34,.5);c.stroke();c.globalAlpha=1
    }
}
