import QtQuick

Item {
    id:meter
    property string label:''
    property string unit:'MiB/s'
    property real maximum:100
    property var reading:null
    property string display:'—'
    property bool motionEnabled:true
    readonly property bool known:typeof reading==='number' && isFinite(reading)
    readonly property bool overRange:known && reading>maximum
    readonly property real targetPosition:known ? Math.max(0,Math.min(1,reading/Math.max(.000001,maximum))):0
    property bool movementReady:false
    property real position:0
    function settle(){
        if(!movementReady)return
        response.stop()
        if(!motionEnabled || !known){position=targetPosition;return}
        response.from=position;response.to=targetPosition
        response.duration=targetPosition>position ? 160:420
        response.start()
    }
    NumberAnimation { id:response;target:meter;property:'position';easing.type:Easing.OutCubic }
    onTargetPositionChanged:settle()
    onMotionEnabledChanged:settle()
    Component.onCompleted:{movementReady=true;settle()}
    implicitHeight:178;implicitWidth:220
    Accessible.role:Accessible.Indicator
    Accessible.name:label+' '+display+(overRange ? ' · over range':'')+(known ? ' · scale 0 to '+maximum.toFixed(1)+' '+unit:' · unavailable')
    onPositionChanged:face.requestPaint()
    onMaximumChanged:face.requestPaint()
    onUnitChanged:face.requestPaint()
    onKnownChanged:{settle();face.requestPaint()}
    Rectangle { anchors.fill:parent;radius:5;border.color:'#535a4c';border.width:1
        gradient:Gradient { GradientStop { position:0;color:'#e2e2cf' } GradientStop { position:.06;color:'#8e9680' } GradientStop { position:.48;color:'#b7bfaa' } GradientStop { position:.95;color:'#64705c' } GradientStop { position:1;color:'#d9ddc8' } }
    }
    Canvas {
        anchors.fill:parent
        onWidthChanged:requestPaint();onHeightChanged:requestPaint()
        onPaint:{var c=getContext('2d');c.reset();for(var y=2;y<height;y+=2){c.strokeStyle=y%6===0 ? 'rgba(255,255,234,.13)':'rgba(39,45,29,.08)';c.lineWidth=.5;c.beginPath();c.moveTo(2,y);c.lineTo(width-2,y);c.stroke()}}
    }
    Rectangle { anchors.fill:parent;anchors.margins:5;color:'#0b120d';radius:3;border.color:'#3b4435';border.width:2 }
    Repeater { model:4
        Rectangle { required property int index;width:4;height:4;radius:2;x:index%2 ? meter.width-6:2;y:index<2 ? 2:meter.height-6;color:'#c1c6ad';border.color:'#58604e'
            Rectangle { anchors.centerIn:parent;width:3;height:1;color:'#444c3b';rotation:index%2 ? 24:-18 }
        }
    }
    Rectangle { x:9;y:9;width:parent.width-18;height:parent.height-38;radius:3;border.color:'#332f20';border.width:2
        gradient:Gradient { GradientStop { position:0;color:'#887b52' } GradientStop { position:.22;color:'#fff1ba' } GradientStop { position:1;color:'#c6b982' } }
        Canvas {
            id:face;anchors.fill:parent;antialiasing:true
            onWidthChanged:requestPaint();onHeightChanged:requestPaint()
            onPaint:{
                var c=getContext('2d');c.reset()
                var cx=width*.5,cy=height*.87,r=Math.min(width*.48,height*.58)
                function point(a,rad){return {x:cx+Math.cos(a)*rad,y:cy+Math.sin(a)*rad}}
                var start=Math.PI*1.16,sweep=Math.PI*.68
                var glow=c.createRadialGradient(width*.17,9,0,width*.17,9,width*.55)
                glow.addColorStop(0,'rgba(255,236,160,.22)');glow.addColorStop(1,'rgba(255,236,160,0)');c.fillStyle=glow;c.fillRect(0,0,width,height)
                c.strokeStyle='rgba(38,27,12,.35)';c.lineWidth=5;c.beginPath();c.moveTo(2,2);c.lineTo(width-2,2);c.stroke()
                c.lineWidth=1
                c.strokeStyle='#786d43';c.beginPath();c.arc(cx,cy,r*.89,start,start+sweep);c.stroke()
                for(var i=0;i<=25;i++){
                    var a=start+sweep*i/25,p=point(a,r),q=point(a,r*(i%5===0 ?.82:.9))
                    c.strokeStyle='#514a31';c.lineWidth=i%5===0 ? 1.4:.7;c.beginPath();c.moveTo(p.x,p.y);c.lineTo(q.x,q.y);c.stroke()
                    if(i%5===0){var t=point(a,r*1.13),v=maximum*i/25;c.fillStyle='#514a31';c.font='9px sans-serif';c.textAlign='center';c.fillText(v===0 ? '0':v.toFixed(maximum>=5 ? 0:maximum>=1 ? 1:2),t.x,t.y+3)}
                }
                c.strokeStyle='rgba(255,249,201,.35)';c.lineWidth=1;c.beginPath();c.arc(cx,cy,6,0,Math.PI*2);c.stroke()
                c.fillStyle='#756942';c.font='9px sans-serif';c.textAlign='center';c.fillText(unit,cx,cy-r*.37)
                if(known){
                    var tip=point(start+sweep*position,r*.93)
                    c.strokeStyle='rgba(30,24,10,.2)';c.lineWidth=2.5;c.beginPath();c.moveTo(cx+2,cy+2);c.lineTo(tip.x+2,tip.y+2);c.stroke()
                    var angle=start+sweep*position,dx=Math.cos(angle),dy=Math.sin(angle),nx=-dy,ny=dx
                    // A tapered metal pointer and short counterweight share one pivot.
                    c.fillStyle='#873c26';c.beginPath();c.moveTo(tip.x,tip.y);c.lineTo(cx+nx*1.9,cy+ny*1.9);c.lineTo(cx-dx*10+nx*2,cy-dy*10+ny*2);c.lineTo(cx-dx*10-nx*2,cy-dy*10-ny*2);c.lineTo(cx-nx*1.9,cy-ny*1.9);c.closePath();c.fill()
                    c.strokeStyle='rgba(244,176,114,.8)';c.lineWidth=.6;c.beginPath();c.moveTo(cx+nx*.6,cy+ny*.6);c.lineTo(tip.x,tip.y);c.stroke()
                }
                var hub=c.createLinearGradient(cx-4,cy-4,cx+4,cy+4);hub.addColorStop(0,'#8e9378');hub.addColorStop(.45,'#383d2e');hub.addColorStop(1,'#121b12');c.fillStyle=hub;c.beginPath();c.arc(cx,cy,4.5,0,Math.PI*2);c.fill();c.fillStyle='#a39c75';c.beginPath();c.arc(cx,cy,1.6,0,Math.PI*2);c.fill()
            }
        }
        Rectangle { anchors.fill:parent;opacity:.18;gradient:Gradient { GradientStop { position:0;color:'white' } GradientStop { position:.3;color:'transparent' } GradientStop { position:1;color:'#000000' } } }
        Rectangle { x:1;y:1;width:parent.width-2;height:2;color:'#fff6d2';opacity:.35 }
        Rectangle { x:1;y:3;width:2;height:parent.height-6;color:'#352e1d';opacity:.27 }
        Rectangle { x:parent.width-3;y:3;width:1;height:parent.height-6;color:'#fff4ce';opacity:.3 }
        Canvas {
            anchors.fill:parent
            onWidthChanged:requestPaint();onHeightChanged:requestPaint()
            onPaint:{var c=getContext('2d');c.reset();var g=c.createLinearGradient(0,0,width,height);g.addColorStop(0,'rgba(255,255,239,.12)');g.addColorStop(.35,'rgba(255,255,239,.025)');g.addColorStop(1,'rgba(255,255,239,0)');c.fillStyle=g;c.beginPath();c.moveTo(0,0);c.lineTo(width*.62,0);c.lineTo(width*.18,height);c.lineTo(0,height);c.closePath();c.fill()}
        }
        Text { anchors.horizontalCenter:parent.horizontalCenter;y:5;text:meter.label;color:'#423e2a';font.pixelSize:9;font.letterSpacing:1.3;font.bold:true }
        Text { anchors.right:parent.right;anchors.rightMargin:6;anchors.bottom:parent.bottom;anchors.bottomMargin:3;text:meter.display;color:'#423e2a';font.pixelSize:10;font.family:'monospace';textFormat:Text.PlainText }
        Text { visible:meter.overRange;anchors.left:parent.left;anchors.leftMargin:7;anchors.bottom:parent.bottom;anchors.bottomMargin:4;text:'OVER RANGE';color:'#8c321e';font.pixelSize:8;font.bold:true }
        Text { visible:!meter.known;anchors.centerIn:parent;text:'NO SIGNAL';color:'#685e3a';font.pixelSize:11;font.letterSpacing:2 }
    }
    Rectangle { x:9;y:parent.height-27;width:parent.width-18;height:18;border.color:'#717b64';border.width:1
        gradient:Gradient { GradientStop { position:0;color:'#c9cfb7' } GradientStop { position:.25;color:'#a8b295' } GradientStop { position:1;color:'#8a9779' } }
    }
    Text { x:14;anchors.bottom:parent.bottom;anchors.bottomMargin:10;text:'MOVING COIL  /  LINEAR';font.pixelSize:7;font.letterSpacing:.7;color:'#384330';style:Text.Raised;styleColor:'#d1d6c0' }
    Rectangle { width:11;height:11;radius:5.5;anchors.horizontalCenter:parent.horizontalCenter;anchors.bottom:parent.bottom;anchors.bottomMargin:7;border.color:'#4d5743'
        gradient:Gradient { GradientStop { position:0;color:'#d6d9c2' } GradientStop { position:.5;color:'#79856c' } GradientStop { position:1;color:'#b5bda1' } }
        Rectangle { anchors.centerIn:parent;width:7;height:1.5;rotation:-15;color:'#35402d' }
    }
    Text { anchors.right:parent.right;anchors.rightMargin:13;anchors.bottom:parent.bottom;anchors.bottomMargin:10;text:'ZERO ADJ.';font.pixelSize:7;font.letterSpacing:.7;color:'#384330';style:Text.Raised;styleColor:'#d1d6c0' }
}
