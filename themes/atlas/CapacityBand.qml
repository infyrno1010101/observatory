import QtQuick
import QtQuick.Controls

Item {
    id:band
    required property var tokens
    property string label:'RAM'
    property string availableLabel:'AVAIL'
    property color tint:tokens.accent
    property var usedPercent:null
    property var previousPercent:null
    property var usedGiB:null
    property var totalGiB:null
    property var availableGiB:null
    property var motionController:{var item=parent;while(item){if(typeof item.atlasMotion!=='undefined')return item.atlasMotion;item=item.parent}return null}
    readonly property bool known:typeof usedPercent==='number' && isFinite(usedPercent)
    readonly property bool availableKnown:typeof availableGiB==='number' && isFinite(availableGiB) && typeof totalGiB==='number' && totalGiB>0
    readonly property real progress:motionController && visible ? motionController.progress:1
    readonly property real usedFraction:known ? Math.max(0,Math.min(1,(typeof previousPercent==='number' && isFinite(previousPercent) ? previousPercent+(usedPercent-previousPercent)*progress:usedPercent)/100)):0
    readonly property real availableFraction:availableKnown ? Math.max(0,Math.min(1,typeof previousPercent==='number' && isFinite(previousPercent) ? (1-previousPercent/100)+(availableGiB/totalGiB-(1-previousPercent/100))*progress:availableGiB/totalGiB)):0
    function gib(v){return typeof v==='number' && isFinite(v) ? v.toFixed(1)+' GiB':'—'}
    readonly property string description:label+' used '+gib(usedGiB)+' / '+gib(totalGiB)+'. '+availableLabel+' '+gib(availableGiB)+'. Upper track is used capacity; lower track is available/free capacity. RAM available includes reclaimable memory. GPU free is reported total minus used. They describe different memory pools.'
    Text { x:0;y:-1;width:28;text:band.label+(band.known ? '':' —');color:band.tokens.muted;font.family:'monospace';font.pixelSize:7 }
    Item {
        x:32;width:Math.max(1,parent.width-32);height:parent.height
        Rectangle { x:0;y:0;width:parent.width;height:Math.max(3,parent.height-4);color:band.tokens.line
            Rectangle { width:band.known ? parent.width*band.usedFraction:0;height:parent.height
                gradient:Gradient { orientation:Gradient.Horizontal;GradientStop { position:0;color:'#20394d' } GradientStop { position:1;color:band.tint } }
            }
            Repeater { model:5
                Rectangle { required property int index;x:Math.min(parent.width-1,index*parent.width/4);y:0;width:1;height:parent.height;color:band.tokens.text;opacity:.16 }
            }
        }
        Rectangle { x:0;y:parent.height-2;width:parent.width;height:2;color:band.tokens.line;opacity:.8
            Rectangle { width:band.availableKnown ? parent.width*band.availableFraction:0;height:2;color:band.tint;opacity:.55 }
        }
        Text { anchors.right:parent.right;y:-2;text:band.availableLabel+' '+band.gib(band.availableGiB);color:band.tokens.text;font.family:'monospace';font.pixelSize:7 }
    }
    HoverHandler { id:hover;blocking:false }
    ToolTip { id:tip;visible:hover.hovered;delay:450;text:band.description
        contentItem:Text { text:tip.text;color:band.tokens.text;wrapMode:Text.WordWrap;font.pixelSize:11;width:300 }
        background:Rectangle { color:'#142331';border.color:band.tokens.line;radius:3 }
    }
    Accessible.name:label+' capacity'
    Accessible.description:description
}
