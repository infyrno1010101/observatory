import QtQuick

Rectangle {
    id:metal
    radius:5;color:'#c8c9c6';border.color:'#626461'
    gradient:Gradient {
        GradientStop { position:0;color:'#eeeeea' }
        GradientStop { position:.006;color:'#9ea59b' }
        GradientStop { position:.025;color:'#e0e2dc' }
        GradientStop { position:.16;color:'#d4d8d0' }
        GradientStop { position:.62;color:'#c5cbc0' }
        GradientStop { position:.96;color:'#d7dbd0' }
        GradientStop { position:.994;color:'#9da797' }
        GradientStop { position:1;color:'#d5dbcc' }
    }
    Canvas {
        anchors.fill:parent
        onWidthChanged:requestPaint()
        onHeightChanged:requestPaint()
        onPaint:{
            var c=getContext('2d');c.reset()
            for(var y=3;y<height-3;y+=2){
                var n=(Math.sin(y*73.17)*43758.54)%1
                c.strokeStyle=n>.1 ? 'rgba(255,255,246,0.08)':'rgba(35,38,30,0.045)'
                c.lineWidth=.6;c.beginPath();c.moveTo(4,y);c.lineTo(width-4,y);c.stroke()
            }
        }
    }
    Rectangle { anchors.fill:parent;anchors.margins:1;color:'transparent';radius:4;border.color:'#e7e8e1';opacity:.7 }
    Repeater {
        model:4
        Rectangle {
            required property int index
            width:7;height:7;radius:3.5;x:index%2 ? metal.width-12:5;y:index<2 ? 5:metal.height-12
            gradient:Gradient { GradientStop { position:0;color:'#e4e7df' } GradientStop { position:.5;color:'#89938b' } GradientStop { position:1;color:'#d2d7ce' } }
            border.color:'#6a746c'
            Rectangle { anchors.centerIn:parent;width:4;height:1;color:'#434b44';rotation:index%2 ? 24:-17 }
        }
    }
}
