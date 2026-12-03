import QtQuick

Item {
    id:scale
    property var times:[]
    property int samplePosition:0
    property real leftInset:44
    property real fraction:times.length>1 ? (times[Math.min(samplePosition,times.length-1)]-times[0])/Math.max(.001,times[times.length-1]-times[0]):0
    Canvas {
        anchors.fill:parent
        onWidthChanged:requestPaint()
        onHeightChanged:requestPaint()
        onPaint:{
            var c=getContext('2d');c.reset();var left=scale.leftInset,right=width-8,span=right-left
            c.font='9px sans-serif';c.textAlign='center';c.fillStyle='#cbd5b2';c.strokeStyle='#a2af89';c.lineWidth=1
            for(var i=0;i<=50;i++){
                var x=left+span*i/50,major=i%5===0
                c.beginPath();c.moveTo(x,major ? 17:23);c.lineTo(x,32);c.stroke()
                if(major){c.textAlign=i===50 ? 'right':i===0 ? 'left':'center';c.fillText(i*2,x,11)}
            }
            c.font='8px sans-serif';c.textAlign='left';c.fillStyle='#8d9f7c';c.fillText('TIME',6,12);c.fillText('%',6,27)
            c.strokeStyle='#35472f';c.beginPath();c.moveTo(left,35);c.lineTo(right,35);c.stroke()
        }
    }
    Rectangle { x:scale.leftInset+Math.max(0,Math.min(1,scale.fraction))*(parent.width-scale.leftInset-8)-.5;y:1;width:1;height:parent.height-2;color:'#dd9470';opacity:.9 }
}
