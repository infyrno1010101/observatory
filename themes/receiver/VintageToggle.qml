import QtQuick

VintageButton {
    id:toggle
    checkable:true
    leftPadding:0;rightPadding:0;topPadding:0;bottomPadding:0
    contentItem:Item {
        implicitWidth:126;implicitHeight:32
        Text { x:37;y:3;text:toggle.text;color:'#34402f';font.pixelSize:9;font.weight:Font.Medium;font.letterSpacing:1.1 }
        Text { x:37;y:17;text:toggle.checked ? 'SMOOTH':'DIRECT';color:'#68745e';font.pixelSize:8;font.letterSpacing:.9 }
    }
    background:Item {
        Canvas {
            x:3;y:3;width:28;height:28
            onPaint:{
                var c=getContext('2d');c.reset();var cx=14,cy=14
                c.fillStyle='rgba(29,39,24,0.27)';c.beginPath();c.arc(cx+1,cy+1,12,0,Math.PI*2);c.fill()
                var nut=c.createLinearGradient(0,0,28,28);nut.addColorStop(0,'#f4f4e9');nut.addColorStop(.45,'#9aa68f');nut.addColorStop(.7,'#e4e9d9');nut.addColorStop(1,'#6c7c60')
                c.fillStyle=nut;c.strokeStyle='#829373';c.lineWidth=1;c.beginPath()
                for(var i=0;i<6;i++){var a=(i*60-30)/180*Math.PI,x=cx+Math.cos(a)*11,y=cy+Math.sin(a)*11;if(i)c.lineTo(x,y);else c.moveTo(x,y)}c.closePath();c.fill();c.stroke()
                c.fillStyle='#4c5c3e';c.beginPath();c.arc(cx,cy,6,0,Math.PI*2);c.fill()
                c.strokeStyle='#dce4cf';c.beginPath();c.arc(cx,cy,7,Math.PI,Math.PI*2);c.stroke()
            }
        }
        Canvas {
            x:3;y:0;width:28;height:34
            property real throwPosition:toggle.checked ? -1:1
            Behavior on throwPosition { enabled:toggle.motionEnabled;NumberAnimation { duration:90;easing.type:Easing.OutCubic } }
            onThrowPositionChanged:requestPaint()
            onPaint:{
                var c=getContext('2d');c.reset();var cx=14,cy=17,tipY=cy+throwPosition*9,tipX=cx-throwPosition*1.5
                c.lineCap='round';c.strokeStyle='rgba(22,34,14,0.4)';c.lineWidth=7;c.beginPath();c.moveTo(cx+2,cy+1);c.lineTo(tipX+2,tipY+1);c.stroke()
                c.strokeStyle='#7d8b70';c.lineWidth=7;c.beginPath();c.moveTo(cx,cy);c.lineTo(tipX,tipY);c.stroke()
                c.strokeStyle='#dce5cf';c.lineWidth=5;c.beginPath();c.moveTo(cx,cy);c.lineTo(tipX,tipY);c.stroke()
                c.strokeStyle='#fbfcee';c.lineWidth=1.5;c.beginPath();c.moveTo(cx-1,cy);c.lineTo(tipX-1,tipY);c.stroke()
                c.fillStyle='#e3ebd6';c.beginPath();c.ellipse(tipX-3.5,tipY-2.2,7,4.4);c.fill()
            }
        }
        Rectangle { anchors.fill:parent;color:'transparent';radius:3;border.width:toggle.activeFocus ? 1:0;border.color:'#a77940' }
    }
}
