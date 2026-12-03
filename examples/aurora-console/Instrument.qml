import QtQuick

Rectangle {
    id:instrument
    property bool dense:false
    property string heading:''
    property string value:''
    property string detail:''
    property real amount:0
    property color tint:'#66f4d5'
    property var tokens:({})
    property var history:[]
    property var sampleTimes:[]
    readonly property bool hasReading:value!=='—'
    color:'transparent';radius:3;border.width:0
    TechFrame { anchors.fill:parent;tint:instrument.tint;line:instrument.tokens.line || '#243650';prominent:true }
    Rectangle { x:1;y:12;width:1;height:parent.height-24;color:instrument.tint;opacity:.2 }
    Text { x:18;y:17;width:parent.width-36;text:instrument.heading;color:instrument.tokens.muted;font.pixelSize:10;font.letterSpacing:1.5;elide:Text.ElideRight }
    Text { x:18;y:instrument.dense ? 37:47;width:parent.width-115;height:42;text:instrument.value;color:instrument.tokens.text;font.family:'monospace';font.pixelSize:32;font.weight:Font.Medium;font.letterSpacing:-1.5;fontSizeMode:Text.Fit;minimumPixelSize:21 }
    Canvas {
        id:ring
        property int paintCount:0
        property real level:instrument.amount
        property bool available:instrument.hasReading
        anchors.right:parent.right;anchors.rightMargin:12;y:instrument.dense ? 32:40;width:86;height:86
        onLevelChanged:requestPaint()
        onAvailableChanged:requestPaint()
        Connections { target:instrument;function onTintChanged(){ring.requestPaint()} function onTokensChanged(){ring.requestPaint()} }
        onPaint:{
            paintCount++;var c=getContext('2d');c.reset()
            var start=Math.PI*.75,span=Math.PI*1.5,v=Math.max(0,Math.min(100,level))/100
            for(var i=0;i<=40;i++){
                var a=start+span*i/40,major=i%10===0
                c.strokeStyle=available && i/40<=v ? instrument.tint:instrument.tokens.line
                c.lineWidth=major ? 1.5:1;c.beginPath()
                c.moveTo(43+Math.cos(a)*(major ? 32:35),43+Math.sin(a)*(major ? 32:35))
                c.lineTo(43+Math.cos(a)*39,43+Math.sin(a)*39);c.stroke()
            }
            c.lineWidth=3;c.strokeStyle=instrument.tokens.line;c.beginPath();c.arc(43,43,27,start,start+span);c.stroke()
            if(available){
                c.strokeStyle=instrument.tint;c.beginPath();c.arc(43,43,27,start,start+span*v);c.stroke()
                var end=start+span*v;c.fillStyle=instrument.tokens.text;c.beginPath();c.arc(43+Math.cos(end)*27,43+Math.sin(end)*27,2.5,0,Math.PI*2);c.fill()
            }
            c.textAlign='center';c.fillStyle=instrument.tokens.text;c.font='13px monospace';c.fillText(available ? Math.round(level)+'%':'—',43,47)
            c.fillStyle=instrument.tokens.muted;c.font='7px sans-serif';c.fillText('CAPACITY',43,60)
        }
    }
    SignalTrace {
        x:18;y:instrument.dense ? 84:99;width:parent.width-126;height:22
        visible:instrument.history.length>0
        values:instrument.history;times:instrument.sampleTimes;tokens:instrument.tokens;tint:instrument.tint;drawGrid:false
    }
    Row {
        x:18;y:instrument.dense ? 114:140;spacing:3
        Repeater { model:30
            Rectangle { required property int index;width:Math.max(2,(instrument.width-36-100-87)/30);height:index%5===0 ? 6:4;color:instrument.hasReading && index/30*100<instrument.amount ? instrument.tint:instrument.tokens.line;opacity:instrument.hasReading && index/30*100<instrument.amount ? .85:.65 }
        }
    }
    Text { x:18;y:instrument.dense ? 136:162;width:parent.width-36;text:instrument.detail;color:instrument.tokens.muted;font.pixelSize:10;elide:Text.ElideRight }
}
