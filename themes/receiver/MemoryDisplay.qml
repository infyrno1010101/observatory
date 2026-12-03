import QtQuick

Rectangle {
    id:display
    property string label:''
    property string reading:'—'
    property string detail:''
    property real amount:0
    radius:3;color:'#111b16';border.width:2;border.color:'#667060'
    gradient:Gradient { GradientStop { position:0;color:'#0c1410' } GradientStop { position:.12;color:'#19251c' } GradientStop { position:1;color:'#182219' } }
    Text { x:10;y:8;text:display.label;color:'#87987b';font.pixelSize:9;font.letterSpacing:1.4 }
    Text { x:10;y:24;text:display.reading;color:'#d7deb3';font.family:'monospace';font.pixelSize:18 }
    Text { anchors.right:parent.right;anchors.rightMargin:9;y:28;text:display.detail;color:'#99a989';font.pixelSize:9 }
    Row { x:10;y:parent.height-16;spacing:2
        Repeater { model:24
            Rectangle { required property int index;width:Math.max(2,(display.width-20-46)/24);height:4;radius:.5;color:display.reading==='—' || index/24*100>=display.amount ? '#293b28':index>19 ? '#c9945e':'#a2ba7b' }
        }
    }
    Rectangle { x:2;y:2;width:parent.width-4;height:parent.height*.27;gradient:Gradient { GradientStop { position:0;color:'#10ffffff' } GradientStop { position:1;color:'#00ffffff' } } }
}
