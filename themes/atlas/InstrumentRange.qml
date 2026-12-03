import QtQuick
import QtQuick.Controls

// Scene items animate only the measured current marker; ticks remain cached.
Item {
    id:range
    required property var tokens
    property var reading:null
    property var previous:null
    property var statistics:({minimum:null,maximum:null,mean:null})
    property real minimum:0
    property real maximum:100
    property var references:[]
    property color tint:tokens.accent
    property string unit:''
    property bool compact:false
    property var motionController:{var item=parent;while(item){if(typeof item.atlasMotion!=='undefined')return item.atlasMotion;item=item.parent}return null}
    readonly property bool known:typeof reading==='number' && isFinite(reading)
    readonly property real progress:motionController && visible ? motionController.progress:1
    readonly property var displayed:known ? (typeof previous==='number' && isFinite(previous) ? previous+(reading-previous)*progress:reading):null
    function fraction(value){return typeof value==='number' && isFinite(value) ? Math.max(0,Math.min(1,(value-minimum)/Math.max(.000001,maximum-minimum))):0}
    function scaleText(value){var span=Math.max(.00000001,maximum-minimum),places=span<1 ? Math.min(8,Math.ceil(-Math.log(span)/Math.LN10)+1):span<10 ? 2:span<100 ? 1:0;return value.toFixed(places).replace(/(\.\d*?)0+$/,'$1').replace(/\.$/,'')}
    function readingText(value){var absolute=Math.abs(value),places=absolute>0 && absolute<1 ? Math.min(8,Math.ceil(-Math.log(absolute)/Math.LN10)+2):1;return value.toFixed(places).replace(/(\.\d*?)0+$/,'$1').replace(/\.$/,'')}
    readonly property real currentFraction:fraction(displayed)
    readonly property real lowFraction:fraction(statistics.minimum)
    readonly property real highFraction:fraction(statistics.maximum)
    readonly property string description:(known ? readingText(reading)+unit:'Reading unavailable')+'; scale '+scaleText(minimum)+' to '+scaleText(maximum)+unit+'. Thin band: retained measured range. Diamond: retained mean. Bright marker: current reading. Limit marks are hardware reported, not alert thresholds.'
    implicitHeight:compact ? 12:26
    clip:true
    Text { visible:!range.compact;x:0;y:0;text:range.scaleText(range.minimum)+range.unit;color:range.tokens.muted;font.family:'monospace';font.pixelSize:7 }
    Text { visible:!range.compact;anchors.right:parent.right;y:0;text:range.scaleText(range.maximum)+range.unit+' / SCALE';color:range.tokens.muted;font.family:'monospace';font.pixelSize:7 }
    Item {
        id:track;x:3;y:range.compact ? 2:13;width:Math.max(1,parent.width-6);height:8
        Rectangle { anchors.fill:parent;color:'#142432';border.color:range.tokens.line }
        Rectangle { x:0;y:1;height:6;width:range.known ? parent.width*range.currentFraction:0;opacity:.38
            gradient:Gradient { orientation:Gradient.Horizontal;GradientStop { position:0;color:'#1c3545' } GradientStop { position:1;color:range.tint } }
        }
        Rectangle { visible:typeof range.statistics.minimum==='number' && typeof range.statistics.maximum==='number';x:track.width*range.lowFraction;y:0;width:Math.max(1,track.width*(range.highFraction-range.lowFraction));height:1;color:range.tint;opacity:.8 }
        Repeater { model:11
            Rectangle { required property int index;x:Math.min(track.width-1,index*track.width/10);y:0;width:1;height:index%5===0 ? 8:3;color:range.tokens.muted;opacity:.38 }
        }
        Repeater { model:range.references
            Rectangle { required property var modelData;visible:typeof modelData.value==='number' && modelData.value>=range.minimum && modelData.value<=range.maximum;x:Math.min(track.width-1,track.width*range.fraction(modelData.value));y:-1;width:1;height:10;color:modelData.color || range.tokens.text }
        }
        Rectangle { visible:typeof range.statistics.mean==='number';x:Math.max(0,Math.min(track.width-3,track.width*range.fraction(range.statistics.mean)-1));y:5;width:3;height:3;rotation:45;color:range.tokens.muted }
        Rectangle { visible:range.known;x:Math.max(0,Math.min(track.width-2,track.width*range.currentFraction-1));y:-1;width:2;height:10;color:range.tokens.text }
        Text { visible:!range.known;anchors.centerIn:parent;text:'N/A';color:range.tokens.muted;font.family:'monospace';font.pixelSize:7 }
    }
    HoverHandler { id:rangeHover;blocking:false }
    ToolTip { id:rangeTip;visible:rangeHover.hovered;delay:450;text:range.description
        contentItem:Text { text:rangeTip.text;color:range.tokens.text;font.pixelSize:11;wrapMode:Text.WordWrap;width:Math.min(340,range.width+100) }
        background:Rectangle { color:'#142331';border.color:range.tokens.line;radius:3 }
    }
    Accessible.name:'Measured '+unit+' range instrument'
    Accessible.description:description
}
