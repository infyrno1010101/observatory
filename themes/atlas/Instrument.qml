import QtQuick

Rectangle {
    id:instrument
    property var linkedCursor:null
    property bool dense:false
    property string heading:''
    property string value:''
    property string detail:''
    property real amount:0
    property var motionController:{var item=parent;while(item){if(typeof item.atlasMotion!=='undefined')return item.atlasMotion;item=item.parent}return null}
    property real visualAmount:amount
    Behavior on visualAmount { enabled:instrument.motionController && instrument.motionController.enabled;NumberAnimation { duration:500;easing.type:Easing.OutCubic } }
    property color tint:'#63eadb'
    property var tokens:({})
    property var history:[]
    property var sampleTimes:[]
    property var timeLabels:[]
    property int inspectPosition:-1
    readonly property bool hasReading:value!=='—'
    color:'#09131e';border.color:tokens.line || '#243746';radius:1
    Text { x:10;y:9;width:parent.width-20;text:instrument.heading;color:instrument.tokens.muted;font.family:'monospace';font.pixelSize:9;elide:Text.ElideRight }
    Text { anchors.right:parent.right;anchors.rightMargin:10;y:28;text:instrument.value;color:instrument.tint;font.family:'monospace';font.pixelSize:25 }
    Text { x:10;y:34;text:instrument.history.length ? 'TRACE / %':'CAPACITY / %';color:instrument.tokens.muted;font.pixelSize:8;font.family:'monospace' }
    SignalTrace { timeLabels:instrument.timeLabels;cursor:instrument.inspectPosition;linkedCursor:instrument.linkedCursor; x:6;y:59;width:parent.width-12;height:Math.max(32,parent.height-88);visible:instrument.history.length>0;values:instrument.history;times:instrument.sampleTimes;tokens:instrument.tokens;tint:instrument.tint;fillArea:true;ceiling:100;profileWidth:0 }
    Column {
        x:10;y:72;width:parent.width-20;spacing:8;visible:!instrument.history.length
        Row { width:parent.width;spacing:2
            Repeater { model:40
                Rectangle { required property int index;width:Math.max(1,(parent.width-78)/40);height:14;color:instrument.hasReading && index/40*100<instrument.visualAmount ? instrument.tint:instrument.tokens.line;opacity:instrument.hasReading && index/40*100<instrument.visualAmount ? .7:1 }
            }
        }
        Row { width:parent.width
            Text { width:parent.width/3;text:'0';color:instrument.tokens.muted;font.pixelSize:8 }
            Text { width:parent.width/3;text:'50%';color:instrument.tokens.muted;font.pixelSize:8;horizontalAlignment:Text.AlignHCenter }
            Text { width:parent.width/3;text:'100%';color:instrument.tokens.muted;font.pixelSize:8;horizontalAlignment:Text.AlignRight }
        }
    }
    Text { x:10;anchors.bottom:parent.bottom;anchors.bottomMargin:8;width:parent.width-20;text:instrument.detail;color:instrument.tokens.muted;font.pixelSize:9;elide:Text.ElideRight }
}
