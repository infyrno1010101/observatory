import QtQuick
import QtQuick.Layouts

FocusScope {
    id:selector
    property var model:[]
    property int currentIndex:0
    property string label:'SELECTOR'
    property bool motionEnabled:true
    signal activated(int index)
    implicitWidth:200;implicitHeight:60
    activeFocusOnTab:true
    onActiveFocusChanged:if(activeFocus && !dial.activeFocus)dial.forceActiveFocus()
    RowLayout {
        anchors.fill:parent;spacing:8
        TuningDial {
            id:dial;objectName:selector.objectName+'Dial'
            Layout.preferredWidth:58;Layout.preferredHeight:58
            from:0;to:Math.max(0,selector.model.length-1);value:selector.currentIndex
            enabled:selector.model.length>1;motionEnabled:selector.motionEnabled
            gripTeeth:32;activeFocusOnTab:false;dragSensitivity:.055;fineDragSensitivity:.025
            Accessible.name:selector.label+' rotary selector'
            Accessible.description:'Drag or wheel to select a discrete position; arrow keys also select.'
            helpText:'Drag or wheel to select '+selector.label.toLowerCase()+' · arrow keys supported'
            onMoved:function(targetValue){selector.activated(Math.round(targetValue))}
        }
        ColumnLayout {
            Layout.fillWidth:true;spacing:4
            Text { text:selector.label;color:'#59664e';font.pixelSize:9;font.letterSpacing:1.4 }
            Text { text:selector.model[selector.currentIndex] || '—';color:'#303e2a';font.family:'monospace';font.pixelSize:11;Layout.fillWidth:true;elide:Text.ElideRight }
            Row {
                spacing:4
                Repeater { model:selector.model.length
                    Rectangle { required property int index;width:3;height:3;radius:1.5;color:index===selector.currentIndex ? '#a17a3b':'#8b987e' }
                }
            }
        }
    }
}
