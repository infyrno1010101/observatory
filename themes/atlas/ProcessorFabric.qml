import QtQuick
import QtQuick.Controls

Item {
    id:fabric
    property var motionController:{var item=parent;while(item){if(typeof item.atlasMotion!=='undefined')return item.atlasMotion;item=item.parent}return null}
    property var values:[]
    property var identities:[]
    property var tokens:({})
    readonly property bool detailed:height>180
    readonly property int maxColumns:Math.max(1,Math.floor(width/(detailed ? 180:48)))
    readonly property int columns:Math.max(1,Math.ceil(values.length/Math.max(1,Math.ceil(values.length/maxColumns))))
    readonly property int rows:Math.max(1,Math.ceil(values.length/columns))
    Grid { anchors.fill:parent;columns:fabric.columns;spacing:2
        Repeater { model:fabric.values
            Rectangle {
                id:cell;required property real modelData;required property int index
                readonly property real heat:Math.max(0,Math.min(1,modelData/100))
                readonly property int logicalId:fabric.identities.length>index ? fabric.identities[index]:index
                width:Math.max(1,(fabric.width-(fabric.columns-1)*2)/fabric.columns);height:Math.max(1,(fabric.height-(fabric.rows-1)*2)/fabric.rows)
                clip:true;color:mouse.containsMouse ? '#244350':Qt.rgba(.08+cell.heat*.12,.19+cell.heat*.35,.27+cell.heat*.3,.45+cell.heat*.5);border.color:mouse.containsMouse ? fabric.tokens.accent:fabric.tokens.line
                Text { x:5;y:fabric.detailed && parent.height>80 ? 12:3;text:(fabric.detailed ? 'CPU ':'')+cell.logicalId;color:fabric.tokens.muted;font.family:'monospace';font.pixelSize:fabric.detailed && parent.height>80 ? 11:8;visible:parent.height>=18 }
                Text { anchors.right:parent.right;anchors.rightMargin:5;y:fabric.detailed ? (parent.height>80 ? 38:20):3;text:cell.modelData.toFixed(fabric.detailed ? 1:0)+'%';color:fabric.tokens.accent;font.family:'monospace';font.pixelSize:fabric.detailed ? (parent.height>80 ? 22:12):9;visible:parent.height>=18 }
                Rectangle { x:4;y:Math.max(1,parent.height-(fabric.detailed && parent.height>50 ? 18:6));width:parent.width-8;height:fabric.detailed && parent.height>50 ? 5:2;color:fabric.tokens.line
                    Rectangle { width:parent.width*Math.max(0,Math.min(100,cell.modelData))/100;height:parent.height;color:fabric.tokens.accent;opacity:.8;Behavior on width { enabled:fabric.motionController && fabric.motionController.enabled;NumberAnimation { duration:500;easing.type:Easing.OutCubic } } }
                }
                MouseArea { id:mouse;anchors.fill:parent;hoverEnabled:true }
                ToolTip.visible:mouse.containsMouse
                ToolTip.text:'Cell shade = measured load on a 0–100% scale\nLogical CPU '+cell.logicalId+' · '+cell.modelData.toFixed(1)+'% · instantaneous utilization'
                Accessible.name:'Logical CPU '+cell.logicalId+', '+cell.modelData.toFixed(1)+' percent'
            }
        }
    }
}
