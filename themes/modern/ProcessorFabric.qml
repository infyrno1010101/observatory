import QtQuick
import QtQuick.Controls

Item {
    id:fabric
    property var values:[]
    property var identities:[]
    property var tokens:({})
    readonly property bool detailed:height>180
    readonly property int maxColumns:Math.max(1,Math.floor(width/(detailed ? 240:42)))
    readonly property int columns:Math.max(1,Math.ceil(values.length/Math.max(1,Math.ceil(values.length/maxColumns))))
    readonly property int rows:Math.max(1,Math.ceil(values.length/columns))
    Grid {
        anchors.fill:parent;columns:fabric.columns;spacing:4
        Repeater {
            model:fabric.values
            Rectangle {
                id:cell
                required property real modelData
                required property int index
                readonly property int logicalId:fabric.identities.length>index ? fabric.identities[index]:index
                width:Math.max(1,(fabric.width-(fabric.columns-1)*4)/fabric.columns)
                height:Math.max(1,(fabric.height-(fabric.rows-1)*4)/fabric.rows)
                color:mouse.containsMouse ? '#233c4c':'#0a1523';radius:2;border.color:mouse.containsMouse ? fabric.tokens.accent:fabric.tokens.line
                Rectangle { x:1;y:1;width:Math.max(0,(parent.width-2)*Math.min(100,Math.max(0,cell.modelData))/100);height:parent.height-2;color:fabric.tokens.accent;opacity:.15 }
                Text { anchors.left:parent.left;anchors.leftMargin:5;anchors.verticalCenter:fabric.detailed ? undefined:parent.verticalCenter;anchors.top:fabric.detailed ? parent.top:undefined;anchors.topMargin:12;text:(fabric.detailed ? 'CPU ':'')+(cell.logicalId<10 ? '0':'')+cell.logicalId;color:fabric.tokens.muted;font.family:'monospace';font.pixelSize:fabric.detailed ? 14:9;visible:parent.height>=18 }
                Rectangle { anchors.right:parent.right;anchors.rightMargin:5;anchors.verticalCenter:parent.verticalCenter;width:3;height:Math.max(3,parent.height-12);color:fabric.tokens.accent;opacity:.25+.75*cell.modelData/100 }
                Text { anchors.centerIn:parent;visible:fabric.detailed;text:cell.modelData.toFixed(1)+'%';color:fabric.tokens.text;font.family:'monospace';font.pixelSize:28 }
                Text { anchors.bottom:parent.bottom;anchors.bottomMargin:12;anchors.horizontalCenter:parent.horizontalCenter;visible:fabric.detailed && parent.height>80;text:'UTILIZATION';color:fabric.tokens.muted;font.pixelSize:8;font.letterSpacing:1.5 }
                MouseArea { id:mouse;anchors.fill:parent;hoverEnabled:true }
                ToolTip.visible:mouse.containsMouse
                ToolTip.text:'Logical CPU '+cell.logicalId+' · '+modelData.toFixed(1)+'%'
                Accessible.name:'Logical CPU '+cell.logicalId+', '+modelData.toFixed(1)+' percent'
            }
        }
    }
}
