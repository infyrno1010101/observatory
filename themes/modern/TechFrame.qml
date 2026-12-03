import QtQuick

Canvas {
    id:frame
    property color tint:'#66f4d5'
    property color line:'#243650'
    property bool prominent:false
    property color topColor:'#17263b'
    property color bottomColor:'#0d1726'
    onTopColorChanged:requestPaint()
    onBottomColorChanged:requestPaint()
    onWidthChanged:requestPaint()
    onHeightChanged:requestPaint()
    onTintChanged:requestPaint()
    onLineChanged:requestPaint()
    onProminentChanged:requestPaint()
    onPaint:{
        var c=getContext('2d');c.reset();var w=width-1,h=height-1,cut=12
        c.strokeStyle=line;c.lineWidth=1;c.beginPath();c.moveTo(cut,.5);c.lineTo(w-cut,.5);c.lineTo(w,h>20 ? cut:h);c.lineTo(w,h-cut);c.lineTo(w-cut,h);c.lineTo(cut,h);c.lineTo(.5,h-cut);c.lineTo(.5,cut);c.closePath();var surface=c.createLinearGradient(0,0,0,height);surface.addColorStop(0,topColor);surface.addColorStop(1,bottomColor);c.fillStyle=surface;c.fill();c.stroke()
        c.strokeStyle=tint;c.lineWidth=prominent ? 2:1;c.beginPath();c.moveTo(.5,26);c.lineTo(.5,12);c.lineTo(12,.5);c.lineTo(42,.5);c.moveTo(w-26,h);c.lineTo(w-12,h);c.lineTo(w,h-12);c.lineTo(w,h-26);c.stroke()
        c.globalAlpha=.4;c.lineWidth=1
        for(var i=0;i<4;i++){c.beginPath();c.moveTo(w-58+i*6,1);c.lineTo(w-62+i*6,5);c.stroke()}
        c.globalAlpha=1
    }
}
