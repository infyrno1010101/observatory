import QtQuick

Item {
    id:gauge
    required property var tokens
    property var reading:null
    property real maximum:100
    property string identityKey:''
    property string label:'CPU'
    property color tint:tokens.accent
    property var motionController:{var item=parent;while(item){if(typeof item.atlasMotion!=='undefined')return item.atlasMotion;item=item.parent}return null}
    property var lastReading:null
    property var previousReading:null
    readonly property bool known:typeof reading==='number' && isFinite(reading) && isFinite(maximum) && maximum>0
    readonly property real progress:motionController && motionController.enabled && visible ? motionController.progress:1
    readonly property var displayed:known ? (typeof previousReading==='number' && isFinite(previousReading) ? previousReading+(reading-previousReading)*progress:reading):null
    readonly property real fraction:known && maximum>0 ? Math.max(0,Math.min(1,displayed/maximum)):0
    onIdentityKeyChanged:{previousReading=null;lastReading=null}
    onVisibleChanged:{previousReading=reading;lastReading=reading}
    onReadingChanged:{previousReading=motionController && motionController.enabled && visible ? lastReading:reading;lastReading=reading}
    onProgressChanged:if(progress>=1){previousReading=reading;lastReading=reading}
    Rectangle { anchors.fill:parent;color:gauge.tokens.line;opacity:.75 }
    Rectangle { width:parent.width*gauge.fraction;height:parent.height;color:gauge.tint }
    Rectangle { visible:!gauge.known;width:4;height:parent.height;color:gauge.tokens.muted;opacity:.5 }
    Accessible.name:label+' proportional indicator'
    Accessible.description:known ? 'Measured '+reading.toFixed(2)+' on a zero to '+maximum.toFixed(1)+' scale.':'Value or capacity scale unavailable'
}
