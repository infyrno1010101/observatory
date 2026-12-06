import QtQuick
import QtQuick.Controls
import "WorkloadGeometry.js" as Geometry

Item {
    id:scene
    objectName:"workloadScene"
    required property var view
    readonly property var flowData:workloadFlow.state
    property int page:0
    readonly property int pageSize:view.small ? 6 : 12
    readonly property int pages:Math.max(1,Math.ceil(flowData.slotCount/pageSize))
    readonly property int start:Math.min(page,pages-1)*pageSize
    readonly property int laneCount:Math.max(1,Math.min(pageSize,flowData.slotCount-start))
    readonly property real labelWidth:view.small ? 152 : 245
    readonly property real valueWidth:view.small ? 90 : 120
    property int hovered:-1
    readonly property real plotHeight:height-(pages>1 ? 36 : 0)
    function rehover() {
        hovered=pointer.containsMouse ? Geometry.nearest(pointer.mouseX,pointer.mouseY,flowData.slots,start,laneCount,pointer.width,pointer.height) : -1
    }
    onStartChanged:Qt.callLater(rehover)
    onFlowDataChanged:Qt.callLater(rehover)
    function valueText(row) {
        if(!row || !row.known)return "—"
        return (row.partial ? "≥" : "")+row.value.toFixed(flowData.metric===0 ? 1 : 0)+flowData.unit
    }
    function choose(row) { if(row && row.occupied)view.selectCurrent(row) }
    function tooltip(row) {
        if(!row || !row.occupied)return ""
        return row.name+" · "+(row.kind==="family" ? "family root PID " : "PID ")+row.pid+" · "+(row.kind==="family" ? row.count+" processes" : "process")+"\n"+flowData.title+": "+valueText(row)+(row.partial ? " (partial family report)" : "")+"\nCPU "+view.percent(row.cpu)+(flowData.logicalCpus && view.has(row.cpu) ? " (≈"+(row.cpu*flowData.logicalCpus/100).toFixed(2)+" logical-CPU capacity)" : "")+" · RSS "+view.number(row.memory," MiB")+" · GPU "+view.number(row.gpuMemory," MiB")+"\nEnter or click to inspect this workload"
    }
    onPagesChanged:if(page>=pages)page=pages-1
    Image { id:texture;source:"image://workloadflow/"+scene.flowData.revision;visible:false;cache:false;smooth:false }
    Item {
        id:field
        x:scene.labelWidth;y:0;width:Math.max(1,scene.width-scene.labelWidth-scene.valueWidth);height:scene.plotHeight
        objectName:"workloadField"
        Loader { anchors.fill:parent;sourceComponent:view.gpuField ? gpu : software }
        Component {
            id:gpu
            WorkloadGpu {
                source:texture;phase:view.phase%(100/12)
                layoutSpec:Qt.vector4d(scene.start,scene.laneCount,0,scene.flowData.selectedSlot)
                onStatusChanged:if(status===ShaderEffect.Error)view.shaderFailed=true
            }
        }
        Component {
            id:software
            Canvas {
                property var current:scene.flowData
                property int start:scene.start
                property int count:scene.laneCount
                onCurrentChanged:requestPaint()
                onStartChanged:requestPaint()
                onCountChanged:requestPaint()
                onWidthChanged:requestPaint()
                onHeightChanged:requestPaint()
                onPaint:{
                    var c=getContext("2d");c.reset()
                    for(var i=0;i<count;i++){
                        var r=current.slots[start+i];if(!r || !r.occupied)continue
                        var selected=current.selectedSlot<0 || r.selected
                        c.strokeStyle=r.color;c.lineWidth=2*Geometry.halfWidth(r.heat);c.globalAlpha=selected ? .80 : .40;c.beginPath()
                        for(var j=0;j<=96;j++){
                            var t=j/96,q=Geometry.point(t,i,count,r.seed,width,height)
                            if(!j || (!r.known && j%4<2) || (r.partial && j%16<2))c.moveTo(q.x,q.y);else c.lineTo(q.x,q.y)
                        }c.stroke()
                        if(r.selected){c.globalAlpha=.9;c.strokeStyle=view.ink;c.lineWidth=1;c.stroke()}
                    }c.globalAlpha=1
                }
            }
        }
        MouseArea {
            id:pointer;anchors.fill:parent;hoverEnabled:true
            cursorShape:scene.hovered>=0 ? Qt.PointingHandCursor : Qt.ArrowCursor
            onPositionChanged:mouse=>scene.hovered=Geometry.nearest(mouse.x,mouse.y,scene.flowData.slots,scene.start,scene.laneCount,width,height)
            onExited:scene.hovered=-1
            onClicked:mouse=>{var slot=Geometry.nearest(mouse.x,mouse.y,scene.flowData.slots,scene.start,scene.laneCount,width,height);if(slot>=0)scene.choose(scene.flowData.slots[slot])}
            ToolTip.visible:containsMouse && scene.hovered>=0
            ToolTip.text:scene.tooltip(scene.flowData.slots[scene.hovered])
        }
    }
    Repeater {
        id:labels
        model:scene.laneCount
        Item {
            id:lane
            required property int index
            readonly property var row:scene.flowData.slots[scene.start+index] || ({occupied:false})
            readonly property real center:scene.plotHeight*(.08+.84*(index+.5)/scene.laneCount)
            x:0;y:center-17;width:scene.width;height:34;visible:row.occupied
            Button {
                id:nameButton
                objectName:"currentLabel"+(scene.start+lane.index)
                x:0;width:scene.labelWidth-8;height:34;padding:0
                contentItem:Column {
                    spacing:2
                    Text { width:parent.width;text:lane.row.name || "";font.family:"sans-serif";font.pixelSize:12;color:lane.row.selected ? view.ink : "#d2deea";elide:Text.ElideRight;textFormat:Text.PlainText }
                    Text { width:parent.width;text:"PID "+lane.row.pid+" · #"+lane.row.rank+(lane.row.kind==="family" ? " · "+lane.row.count+" members" : "")+(lane.row.pinned ? " · pinned" : lane.row.newToView ? " · new to view" : "");font.family:"monospace";font.pixelSize:11;color:view.muted;elide:Text.ElideRight;textFormat:Text.PlainText }
                }
                background:Rectangle { radius:7;color:nameButton.hovered ? "#111c29" : "transparent";border.width:nameButton.activeFocus ? 1 : 0;border.color:view.accent }
                Keys.onReturnPressed:scene.choose(lane.row)
                Keys.onEnterPressed:scene.choose(lane.row)
                onClicked:scene.choose(lane.row)
                Accessible.name:scene.tooltip(lane.row)
                ToolTip.visible:hovered;ToolTip.text:scene.tooltip(lane.row)
            }
            Text {
                x:scene.width-scene.valueWidth+8;width:scene.valueWidth-8;height:34
                verticalAlignment:Text.AlignVCenter;horizontalAlignment:Text.AlignRight
                text:scene.valueText(lane.row);color:lane.row.known ? "#dfebf4" : view.muted
                font.family:"monospace";font.pixelSize:view.small ? 12 : 15;elide:Text.ElideRight
            }
        }
    }
    Column {
        anchors.centerIn:parent;spacing:10;visible:scene.flowData.visibleCount===0
        Text { anchors.horizontalCenter:parent.horizontalCenter;text:scene.flowData.filter ? "No matching workloads" : "Waiting for retained workloads";color:view.ink;font.pixelSize:17 }
        Text { anchors.horizontalCenter:parent.horizontalCenter;text:"No ribbons are invented when there is no measured data.";color:view.muted;font.pixelSize:12 }
    }
    Row {
        anchors.right:parent.right;anchors.bottom:parent.bottom;spacing:10;visible:scene.pages>1
        Button { objectName:"currentsPrevious";text:"‹";implicitWidth:32;implicitHeight:32;enabled:scene.page>0;onClicked:scene.page--;Accessible.name:"Previous workloads" }
        Text { anchors.verticalCenter:parent.verticalCenter;text:(scene.page+1)+" / "+scene.pages;color:view.muted;font.pixelSize:11 }
        Button { objectName:"currentsNext";text:"›";implicitWidth:32;implicitHeight:32;enabled:scene.page<scene.pages-1;onClicked:scene.page++;Accessible.name:"Next workloads" }
    }
}
