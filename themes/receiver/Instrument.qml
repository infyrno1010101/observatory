import QtQuick

Rectangle {
    id:instrument
    property bool dense:false
    property bool motionEnabled:true
    property string heading:''
    property string value:''
    property string detail:''
    property real amount:0
    property color tint:'#d7a04c'
    property var tokens:({})
    property real displayedAmount:amount
    Behavior on displayedAmount { enabled:instrument.motionEnabled;NumberAnimation { duration:330;easing.type:Easing.OutCubic } }
    radius:5;color:'#242b27';border.color:'#6c766d';border.width:1
    gradient:Gradient { GradientStop { position:0;color:'#414b43' } GradientStop { position:.13;color:'#1b211d' } GradientStop { position:.93;color:'#252e27' } GradientStop { position:1;color:'#535d52' } }
    Rectangle { x:2;y:2;width:parent.width-4;height:1;color:'#899180';opacity:.5 }
    Text { x:11;y:8;width:parent.width-22;text:instrument.heading;color:'#d2d3ba';font.family:'sans-serif';font.weight:Font.Medium;font.pixelSize:9;font.letterSpacing:1.6;elide:Text.ElideRight }
    Rectangle {
        id:face
        x:8;y:25;width:parent.width-16;height:parent.height-52;radius:3;border.width:2;border.color:'#111713';clip:true
        gradient:Gradient { GradientStop { position:0;color:'#b8ad84' } GradientStop { position:.16;color:'#e5d8ac' } GradientStop { position:.6;color:'#f4e6bc' } GradientStop { position:1;color:'#d3c38d' } }
        Canvas {
            property bool hasReading:instrument.value!=='—'
            onHasReadingChanged:requestPaint()
            anchors.fill:parent
            onWidthChanged:requestPaint()
            onHeightChanged:requestPaint()
            onPaint:{
                var c=getContext('2d');c.reset();var cx=width/2,cy=height-12,rx=width*.4,ry=Math.max(20,height*.64)
                c.font='8px sans-serif';c.textAlign='center';c.fillStyle='#39392b'
                for(var i=0;i<=20;i++){
                    var a=(-60+i*6)/180*Math.PI,major=i%4===0,inner=major ? .87:.94
                    c.strokeStyle=i>=16 ? '#9e3827':'#474a36';c.lineWidth=major ? 1.2:.6
                    c.beginPath();c.moveTo(cx+Math.sin(a)*rx*inner,cy-Math.cos(a)*ry*inner);c.lineTo(cx+Math.sin(a)*rx,cy-Math.cos(a)*ry);c.stroke()
                    if(major)c.fillText(i*5,cx+Math.sin(a)*(rx+2),cy-Math.cos(a)*(ry+10)+2)
                }
                c.strokeStyle='#686440';c.lineWidth=.6;c.beginPath()
                for(var j=0;j<=40;j++){var b=(-60+j*3)/180*Math.PI;var x=cx+Math.sin(b)*rx*.8,y=cy-Math.cos(b)*ry*.8;if(j)c.lineTo(x,y);else c.moveTo(x,y)}c.stroke()
                c.font='8px sans-serif';c.fillStyle='#797345';if(hasReading)c.fillText('CAPACITY  %',cx,cy-ry*.4)
            }
        }
        Canvas {
            id:needle
            property int paintCount:0
            property real level:instrument.displayedAmount
            onLevelChanged:requestPaint()
            onWidthChanged:requestPaint()
            onHeightChanged:requestPaint()
            Connections { target:instrument;function onValueChanged(){needle.requestPaint()} }
            anchors.fill:parent
            onPaint:{
                paintCount+=1;var c=getContext('2d');c.reset()
                if(instrument.value==='—')return
                var cx=width/2,cy=height-12,a=(-60+Math.max(0,Math.min(100,level))*1.2)/180*Math.PI
                var x=cx+Math.sin(a)*width*.4*.91,y=cy-Math.cos(a)*Math.max(20,height*.64)*.91
                c.strokeStyle='rgba(49,35,17,0.2)';c.lineWidth=2;c.beginPath();c.moveTo(cx+2,cy+1);c.lineTo(x+2,y+1);c.stroke()
                c.fillStyle='#982f20';c.beginPath();c.moveTo(cx-1.3,cy);c.lineTo(x,y);c.lineTo(cx+1.3,cy);c.closePath();c.fill()
                c.strokeStyle='#d77b50';c.lineWidth=.4;c.beginPath();c.moveTo(cx,cy);c.lineTo(x,y);c.stroke()
                c.fillStyle='#292f28';c.beginPath();c.arc(cx,cy,4,0,Math.PI*2);c.fill()
                c.fillStyle='#8b8a68';c.beginPath();c.arc(cx-.7,cy-1,1.8,0,Math.PI*2);c.fill()
            }
        }
        Text { anchors.right:parent.right;anchors.rightMargin:7;anchors.bottom:parent.bottom;anchors.bottomMargin:3;text:instrument.value;color:'#343c2d';font.family:'monospace';font.pixelSize:10 }
        Text { anchors.centerIn:parent;visible:instrument.value==='—';text:'NO SIGNAL';color:'#696640';font.pixelSize:9;font.letterSpacing:1.4 }
        Rectangle { anchors.fill:parent;radius:2;color:'transparent';border.width:5;border.color:'#26332416' }
        Rectangle { x:2;y:2;width:parent.width-4;height:parent.height*.35;gradient:Gradient { GradientStop { position:0;color:'#45ffffff' } GradientStop { position:1;color:'#00ffffff' } } }
        Rectangle { x:3;y:3;width:parent.width-6;height:2;color:'#fff3c4';opacity:.45 }
        Rectangle { x:parent.width*.67;y:3;width:parent.width*.12;height:parent.height-6;rotation:18;color:'#ffffff';opacity:.035 }
        Rectangle { anchors.fill:parent;anchors.margins:2;color:'transparent';radius:2;border.color:'#635f3c';opacity:.4 }
    }
    Text { x:10;y:parent.height-20;width:parent.width-20;text:instrument.detail;color:'#b9c1ae';font.family:'sans-serif';font.pixelSize:9;elide:Text.ElideRight }
}
