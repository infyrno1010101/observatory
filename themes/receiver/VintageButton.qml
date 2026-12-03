import QtQuick
import QtQuick.Controls

Button {
    id:key
    property bool receiverButton:true
    property bool motionEnabled:true
    readonly property real capTravel:down ? 3.5:checked ? 2.5:0
    leftPadding:checkable ? 18:12;rightPadding:12;topPadding:8;bottomPadding:10
    focusPolicy:Qt.StrongFocus
    hoverEnabled:true
    contentItem:Text {
        text:key.text;textFormat:Text.PlainText;color:key.enabled ? '#333b30':'#858b7f'
        font.family:'sans-serif';font.weight:Font.Medium;font.pixelSize:10;font.letterSpacing:.8
        horizontalAlignment:Text.AlignHCenter;verticalAlignment:Text.AlignVCenter
        transform:Translate { y:key.capTravel-1;Behavior on y { enabled:key.motionEnabled;NumberAnimation { duration:65;easing.type:Easing.OutCubic } } }
    }
    background:Item {
        Rectangle { anchors.fill:parent;radius:3;color:'#68715f';border.color:key.activeFocus ? '#9d6d36':'#858f78';border.width:key.activeFocus ? 2:1 }
        Rectangle { x:2;y:2;width:parent.width-4;height:parent.height-3;radius:2;color:'#394333' }
        Rectangle {
            id:cap
            x:2;y:1+key.capTravel;width:parent.width-4;height:parent.height-6;radius:2
            Behavior on y { enabled:key.motionEnabled;NumberAnimation { duration:65;easing.type:Easing.OutCubic } }
            gradient:Gradient { GradientStop { position:0;color:key.down ? '#c6cdbb':key.checked ? '#d5ddc8':'#f0f1e5' } GradientStop { position:.16;color:'#d6dccb' } GradientStop { position:.78;color:'#c4cdb8' } GradientStop { position:1;color:'#9aa88d' } }
            Rectangle { x:1;y:1;width:parent.width-2;height:1;color:'#fcfdf2';opacity:key.checked ? .45:.85 }
            Rectangle { x:1;y:parent.height-2;width:parent.width-2;height:1;color:'#87977b' }
            Rectangle {
                visible:key.checkable;x:5;anchors.verticalCenter:parent.verticalCenter;width:5;height:5;radius:1
                color:key.checked ? '#c49a4f':'#6e795f';border.color:'#627153'
                Rectangle { x:1;y:1;width:2;height:1;color:key.checked ? '#f3dba2':'#a1ac90' }
            }
        }
    }
}
