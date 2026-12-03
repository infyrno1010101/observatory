import QtQuick
import QtQuick.Controls

Control {
    id:knob
    implicitWidth:120;implicitHeight:120
    property real from:0
    property real to:100
    property real value:0
    readonly property real position:to>from ? Math.max(0,Math.min(1,(value-from)/(to-from))):0
    property bool motionEnabled:true
    property int gripTeeth:48
    property real dragSensitivity:.3
    property real fineDragSensitivity:.06
    property string helpText:'Drag to tune · wheel / arrows: 1 sample · Shift: 5 · Ctrl-drag: fine'
    property real spindleAngle:-140+position*280
    Behavior on spindleAngle { enabled:knob.motionEnabled;NumberAnimation { duration:75;easing.type:Easing.OutCubic } }
    onSpindleAngleChanged:barrel.requestPaint()
    onPressedChanged:barrel.requestPaint()
    property bool pressed:false
    property real continuousValue:0
    property real lastSent:0
    property real wheelRemainder:0
    signal engaged()
    signal moved(real targetValue)
    focusPolicy:Qt.StrongFocus
    hoverEnabled:true
    Accessible.name:'Rotary timeline tuning dial'
    Accessible.description:'Value '+Math.round(value)+' of '+Math.round(to)+'. '+helpText
    function clamp(v){return Math.max(from,Math.min(to,v))}
    function request(v){
        var target=clamp(Math.round(v))
        if(target!==lastSent){lastSent=target;moved(target)}
    }
    function requestDetent(v){
        var target=lastSent
        while(v>=target+.62 && target<to)target++
        while(v<=target-.62 && target>from)target--
        request(target)
    }
    function nudge(delta){engaged();lastSent=value;request(value+delta)}
    Keys.onPressed:function(event){
        var step=(event.modifiers & Qt.ShiftModifier) ? 5:1
        if(event.key===Qt.Key_Left || event.key===Qt.Key_Down){nudge(-step);event.accepted=true}
        else if(event.key===Qt.Key_Right || event.key===Qt.Key_Up){nudge(step);event.accepted=true}
        else if(event.key===Qt.Key_PageUp){nudge(10);event.accepted=true}
        else if(event.key===Qt.Key_PageDown){nudge(-10);event.accepted=true}
        else if(event.key===Qt.Key_Home){engaged();lastSent=value;request(from);event.accepted=true}
        else if(event.key===Qt.Key_End){engaged();lastSent=value;request(to);event.accepted=true}
    }
    background:Item {
        anchors.fill:parent
        transform:Translate { y:knob.pressed ? .5:0;Behavior on y { enabled:knob.motionEnabled;NumberAnimation { duration:65 } } }
        Canvas {
            id:barrel;anchors.fill:parent
            onWidthChanged:requestPaint()
            onHeightChanged:requestPaint()
            onPaint:{
                var c=getContext('2d');c.reset();var cx=width/2,cy=height/2,r=Math.min(width,height)/2-8
                var shadow=c.createRadialGradient(cx+1,cy+4,r*.8,cx+1,cy+4,r+7)
                shadow.addColorStop(0,'rgba(15,19,16,0.38)');shadow.addColorStop(1,'rgba(15,19,16,0)')
                c.fillStyle=shadow;c.beginPath();c.arc(cx+1,cy+4,r+7,0,Math.PI*2);c.fill()
                // Fixed escutcheon marks surround the moving barrel.
                for(var stop=0;stop<=5;stop++){
                    var t=(-230+stop*56)*Math.PI/180
                    c.strokeStyle=stop===Math.round(knob.value) ? '#9b713d':'#5d6855';c.lineWidth=stop===Math.round(knob.value) ? 2:1
                    c.beginPath();c.moveTo(cx+Math.cos(t)*(r+3),cy-2+Math.sin(t)*(r+3));c.lineTo(cx+Math.cos(t)*(r+7),cy-2+Math.sin(t)*(r+7));c.stroke()
                }
                var collar=c.createLinearGradient(0,cy-r,0,cy+r)
                collar.addColorStop(0,'#d7ddcd');collar.addColorStop(.3,'#626e5b');collar.addColorStop(1,'#263324')
                c.strokeStyle=collar;c.lineWidth=2;c.beginPath();c.arc(cx,cy-2,r+2,0,Math.PI*2);c.stroke()
                c.fillStyle='#343b38';c.beginPath();c.arc(cx,cy+3,r+1,0,Math.PI*2);c.fill()
                var wall=c.createLinearGradient(0,cy,0,cy+r+5);wall.addColorStop(0,'#d3d5d2');wall.addColorStop(.7,'#858b89');wall.addColorStop(1,'#464c4a');c.fillStyle=wall;c.beginPath();c.arc(cx,cy+3,r,0,Math.PI*2);c.fill()
                cy-=2;r-=1
                var rim=c.createLinearGradient(0,0,width,height);rim.addColorStop(0,'#fafaf3');rim.addColorStop(.35,'#a1a8a0');rim.addColorStop(.55,'#ecefe5');rim.addColorStop(1,'#737d71')
                c.fillStyle=rim;c.beginPath();c.arc(cx,cy,r,0,Math.PI*2);c.fill()
                // Flutes rotate with the shaft; illumination stays fixed in the room.
                for(var i=0;i<knob.gripTeeth;i++){
                    var a=i/knob.gripTeeth*Math.PI*2+knob.spindleAngle*Math.PI/180;var light=(Math.cos(a+2.2)+1)/2;c.strokeStyle='rgba('+Math.round(65+light*170)+','+Math.round(73+light*168)+','+Math.round(66+light*162)+',1)';c.lineWidth=knob.width<80 ? .65:1
                    c.beginPath();c.moveTo(cx+Math.cos(a)*(r-6),cy+Math.sin(a)*(r-6));c.lineTo(cx+Math.cos(a)*(r-1),cy+Math.sin(a)*(r-1));c.stroke()
                }
                var face=c.createRadialGradient(cx-r*.3,cy-r*.35,0,cx,cy,r)
                face.addColorStop(0,knob.pressed ? '#e3e5d9':'#f5f5ee');face.addColorStop(.32,'#dedfda');face.addColorStop(.7,'#b9bfbb');face.addColorStop(.91,'#929b96');face.addColorStop(1,'#e4e7df')
                c.fillStyle=face;c.beginPath();c.arc(cx,cy,r-7,0,Math.PI*2);c.fill()
                for(var j=3;j<r-9;j+=1.3){c.strokeStyle=j%4 ? 'rgba(255,255,242,0.06)':'rgba(48,62,45,0.035)';c.lineWidth=.5;c.beginPath();c.arc(cx,cy,j,0,Math.PI*2);c.stroke()}
                c.strokeStyle='#f3f5e9';c.lineWidth=1;c.beginPath();c.arc(cx,cy,r-8,Math.PI,Math.PI*2);c.stroke()
                c.strokeStyle='#6d7772';c.beginPath();c.arc(cx,cy,r-8,0,Math.PI);c.stroke()
                // Concentric tool marks and the inner chamfer are static, not animated textures.
                c.strokeStyle='rgba(255,255,250,.48)';c.lineWidth=.7;c.beginPath();c.arc(cx,cy,r-10,0,Math.PI*2);c.stroke()
                c.strokeStyle='rgba(38,48,43,.2)';c.beginPath();c.arc(cx,cy,r-11,0,Math.PI*2);c.stroke()
            }
        }
        Rectangle { anchors.fill:parent;anchors.margins:2;color:'transparent';radius:width/2;border.width:knob.activeFocus ? 2:0;border.color:'#85552d' }
    }
    property Item handle:Item {
        parent:knob
        x:knob.width/2-width/2;y:knob.height/2-height/2-2+(knob.pressed ? .5:0);width:knob.width*(knob.width<80 ? .44:.62);height:width
        Behavior on y { enabled:knob.motionEnabled;NumberAnimation { duration:65 } }
        rotation:knob.spindleAngle
        Rectangle { anchors.top:parent.top;anchors.horizontalCenter:parent.horizontalCenter;width:4.5;height:Math.max(8,knob.height*.145);radius:1.5;color:'#243227';border.color:'#8b9b81';border.width:.7
            Rectangle { x:1.3;y:1;width:1.8;height:parent.height-3;radius:.6;color:'#eae5bf' }
            Rectangle { x:1;y:parent.height-2;width:2.5;height:1;color:'#111c12';opacity:.6 }
        }
    }
    MouseArea {
        id:grip;anchors.fill:parent;hoverEnabled:true;preventStealing:true
        cursorShape:pressed ? Qt.ClosedHandCursor:Qt.OpenHandCursor
        property real lastX:0
        property real lastY:0
        onPressed:function(mouse){
            knob.forceActiveFocus();knob.pressed=true;lastX=mouse.x;lastY=mouse.y
            knob.continuousValue=knob.value;knob.lastSent=knob.value;knob.engaged()
        }
        onPositionChanged:function(mouse){
            if(!pressed)return
            var sensitivity=(mouse.modifiers & Qt.ControlModifier) ? knob.fineDragSensitivity:knob.dragSensitivity
            var delta=(mouse.x-lastX)-(mouse.y-lastY)
            lastX=mouse.x;lastY=mouse.y
            knob.continuousValue=knob.clamp(knob.continuousValue+delta*sensitivity)
            knob.requestDetent(knob.continuousValue)
        }
        onDoubleClicked:{knob.lastSent=knob.value;knob.request(knob.from)}
        onReleased:knob.pressed=false
        onCanceled:knob.pressed=false
        onWheel:function(wheel){
            var ticks=wheel.angleDelta.y ? wheel.angleDelta.y/120:wheel.pixelDelta.y/40
            knob.wheelRemainder+=ticks
            var whole=knob.wheelRemainder>0 ? Math.floor(knob.wheelRemainder):Math.ceil(knob.wheelRemainder)
            if(whole){knob.nudge(whole*((wheel.modifiers & Qt.ShiftModifier) ? 5:1));knob.wheelRemainder-=whole}
            wheel.accepted=true
        }
    }
    ToolTip.visible:grip.containsMouse && !knob.pressed
    ToolTip.delay:700
    ToolTip.text:knob.helpText

}
