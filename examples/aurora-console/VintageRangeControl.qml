import QtQuick
import QtQuick.Layouts

FocusScope {
    id:control
    property int currentIndex:0
    property bool motionEnabled:true
    signal activated(int index)
    readonly property var positions:['AUTO','1 MiB/s','10 MiB/s','100 MiB/s','1,000 MiB/s','10,000 MiB/s']
    implicitHeight:94;implicitWidth:340
    Rectangle { anchors.fill:parent;radius:3;border.color:control.activeFocus ? '#b18b4c':'#78846d';border.width:control.activeFocus ? 2:1
        gradient:Gradient { GradientStop { position:0;color:'#dce0cd' } GradientStop { position:.1;color:'#b8c1a6' } GradientStop { position:.8;color:'#a6b395' } GradientStop { position:1;color:'#7d8b70' } }
        Rectangle { x:1;y:1;width:parent.width-2;height:1;color:'#eef1dd' }
        Canvas { anchors.fill:parent;onWidthChanged:requestPaint();onHeightChanged:requestPaint()
            onPaint:{var c=getContext('2d');c.reset();for(var y=3;y<height-2;y+=2){c.strokeStyle=y%6===0 ? 'rgba(255,255,235,.11)':'rgba(50,63,39,.04)';c.lineWidth=.5;c.beginPath();c.moveTo(3,y);c.lineTo(width-3,y);c.stroke()}}
        }
    }
    RowLayout { anchors.fill:parent;anchors.margins:5;spacing:12
        VintageRangeDial {
            id:dial;objectName:control.objectName+'Dial'
            Layout.preferredWidth:84;Layout.maximumWidth:84;Layout.minimumWidth:84;Layout.preferredHeight:84;Layout.maximumHeight:84
            from:0;to:5;value:control.currentIndex;gripTeeth:32
            motionEnabled:control.motionEnabled;dragSensitivity:.055;fineDragSensitivity:.025
            helpText:'Meter range · drag, wheel or arrow keys · Home / double-click: automatic · fixed ranges do not change sampling'
            Accessible.name:'Throughput meter range'
            Accessible.description:control.positions[control.currentIndex]+' · 6 detents; Home selects automatic'
            onMoved:function(targetValue){control.activated(Math.round(targetValue))}
        }
        ColumnLayout { Layout.fillWidth:true;spacing:5
            Text { text:'METER RANGE';color:'#38452e';font.pixelSize:9;font.letterSpacing:1.4 }
            Text { text:control.positions[control.currentIndex];color:'#24341c';font.pixelSize:13;font.family:'monospace';font.bold:true }
            Row { spacing:5
                Repeater { model:6
                    Column { required property int index;width:33;spacing:2
                        Rectangle { width:4;height:4;radius:2;anchors.horizontalCenter:parent.horizontalCenter;color:parent.index===control.currentIndex ? '#8b5824':'#748267';border.color:'#637055' }
                        Text { anchors.horizontalCenter:parent.horizontalCenter;text:['A','1','10','100','1k','10k'][parent.index];font.pixelSize:9;color:'#394831' }
                    }
                }
            }
            Text { text:control.currentIndex===0 ? 'AUTOMATIC CALIBRATION':'FIXED FULL-SCALE · LINEAR';color:'#43513a';font.pixelSize:8;font.letterSpacing:.5 }
        }
    }
}
