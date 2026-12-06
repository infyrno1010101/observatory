import QtQuick
import QtQuick.Controls
import "OrbitGeometry.js" as Orbit

Item {
    id:scene
    objectName:"horizonScene"
    required property var view
    property bool starsMode:false
    readonly property var flowData:starsMode ? processStars.state : workloadFlow.state
    property int page:0
    readonly property int count:view.small ? 6 : starsMode ? 10 : 12
    readonly property int pages:Math.max(1,Math.ceil(flowData.slotCount/count))
    readonly property int start:Math.min(page,pages-1)*count
    readonly property real ledgerWidth:view.small ? 220 : 275
    readonly property real plotTop:starsMode ? 78 : 50
    readonly property real plotHeight:height-plotTop
    property int hovered:-1
    property int focusedLane:-1
    property int ledgerLane:-1
    readonly property int focusedSlot:focusedLane>=0 && focusedLane<count ? slotAt(focusedLane) : -1
    readonly property int ledgerHover:ledgerLane>=0 && ledgerLane<count ? slotAt(ledgerLane) : -1
    function slotAt(index) { return starsMode ? (flowData.displaySlots[start+index]===undefined ? -1 : flowData.displaySlots[start+index]) : start+index }
    function valueText(row) { return !row || !row.known ? "—" : (row.partial ? "≥" : "")+row.value.toFixed(flowData.metric===0 ? 1 : 0)+flowData.unit }
    function ramText(row) { return !row || !row.ramKnown ? "—" : row.memory>=1024 ? (row.memory/1024).toFixed(1)+"G" : Math.round(row.memory)+"M" }
    function choose(row) { if(row && row.occupied)view.selectCurrent(row) }
    function tooltip(row) { return !row || !row.occupied ? "" : row.name+" · "+row.kind+" PID "+row.pid+"\n"+flowData.title+": "+valueText(row)+"\nCPU "+view.percent(row.cpu)+" · RSS "+view.number(row.memory," MiB")+" · GPU "+view.number(row.gpuMemory," MiB")+(scene.starsMode && row.ramKnown ? "\n"+(100*row.ramShare).toFixed(2)+"% of known directory RSS"+(row.sizeClamped ? " · glyph size capped" : "") : "")+"\nClick or Enter to inspect this exact workload" }
    function rehover() { hovered=pointer.containsMouse ? Orbit.pick(pointer.mouseX,pointer.mouseY,flowData.slots,start,count,field.width,field.height) : -1 }
    onFlowDataChanged:Qt.callLater(rehover)
    onStartChanged:Qt.callLater(rehover)
    onPagesChanged:if(page>=pages)page=pages-1
    Image { id:texture;source:"image://workloadflow/"+workloadFlow.state.revision;cache:false;smooth:false;visible:false }
    component SystemReading:Column {
        property string heading
        property string reading
        spacing:2;width:(scene.width-52)/3
        Text { text:parent.heading;color:view.muted;font.pixelSize:11;font.family:"monospace" }
        Text { width:parent.width;text:parent.reading;color:view.ink;font.pixelSize:view.small ? 19 : 24;font.family:"sans-serif";font.weight:Font.Light;elide:Text.ElideRight }
    }
    Row {
        width:parent.width;height:46;spacing:26
        layer.enabled:view.gpuField
        SystemReading { heading:"CPU";reading:view.percent(view.s.cpu) }
        SystemReading { heading:"RAM";reading:view.percent(view.s.memory) }
        SystemReading { heading:"GPU";reading:view.percent(view.s.gpu ? view.s.gpu.util : null) }
    }
    Item {
        id:field;objectName:"horizonField"
        y:scene.plotTop;width:Math.max(1,scene.width-scene.ledgerWidth-12);height:scene.plotHeight
        Rectangle {
            anchors.centerIn:parent;width:Math.min(parent.width,parent.height)*.48;height:width
            radius:width/2;color:view.background;antialiasing:true;visible:view.gpuField
        }
        Loader { anchors.fill:parent;sourceComponent:view.gpuField ? gpu : software }
        Component {
            id:gpu
            HorizonGpu {
                tracks:!scene.starsMode
                source:texture;phase:view.phase%(100/12)
                layoutSpec:Qt.vector4d(scene.start,scene.starsMode ? 0 : scene.count,scene.ledgerHover>=0 ? scene.ledgerHover : scene.focusedSlot>=0 ? scene.focusedSlot : scene.hovered,scene.flowData.selectedSlot)
                activity:Qt.vector4d(view.normal(view.s.cpu),view.normal(view.s.gpu ? view.s.gpu.util : null),(view.has(view.s.cpu) || (view.s.gpu && view.has(view.s.gpu.util))) ? 1 : 0,0)
                onStatusChanged:if(status===ShaderEffect.Error)view.shaderFailed=true
            }
        }
        Component {
            id:software
            Canvas {
                property var readings:scene.flowData
                property real energy:Math.max(view.normal(view.s.cpu),view.normal(view.s.gpu ? view.s.gpu.util : null))
                property bool inputsKnown:view.has(view.s.cpu) || !!(view.s.gpu && view.has(view.s.gpu.util))
                property int linked:scene.ledgerHover>=0 ? scene.ledgerHover : scene.focusedSlot>=0 ? scene.focusedSlot : scene.hovered
                onLinkedChanged:requestPaint()
                onInputsKnownChanged:requestPaint()
                property int offset:scene.start
                onReadingsChanged:requestPaint()
                onEnergyChanged:requestPaint()
                onOffsetChanged:requestPaint()
                onWidthChanged:requestPaint()
                onHeightChanged:requestPaint()
                onPaint:{
                    var c=getContext("2d");c.reset();var r=Orbit.radius(width,height),outer=Math.min(width*.47,height*.91)
                    for(var k=0;k<24;k++){
                        var radius=outer*(.44+.56*k/23);c.strokeStyle=inputsKnown ? "#b56b2b" : "#6f7b8b";c.lineWidth=2+2.8*energy;c.globalAlpha=.22+.18*energy;c.beginPath()
                        for(var j=0;j<=96;j++){
                            var a=j/96*Math.PI*2,x=Math.cos(a)*radius,y=Math.sin(a)*radius*.32
                            if(Math.sin(a)<0)y-=Math.pow(Math.max(0,1-Math.pow(Math.cos(a)/.73,2)),2)*r*.85
                            if(j===0 || (!inputsKnown && j%4<2))c.moveTo(width/2+x,height/2+y);else c.lineTo(width/2+x,height/2+y)
                        }c.stroke()
                    }
                    if(!scene.starsMode){c.globalAlpha=1;c.strokeStyle=view.background;c.lineWidth=2*Math.min(12,r*.13);c.beginPath();c.arc(width/2,height/2,r*1.30,0,Math.PI*2);c.stroke()}
                    c.globalAlpha=1;c.fillStyle=view.background;c.beginPath();c.arc(width/2,height/2,r,0,Math.PI*2);c.fill()
                    c.strokeStyle="#ffe1a5";c.lineWidth=2;c.stroke()
                    for(var i=0;i<(scene.starsMode ? 0 : scene.count);i++){
                        var row=readings.slots[scene.start+i];if(!row || !row.occupied)continue
                        c.strokeStyle=row.color;c.globalAlpha=readings.selectedSlot<0 || row.selected ? .9 : .45;c.lineWidth=3+8*row.heat;c.beginPath()
                        for(var n=0;n<=48;n++){
                            var t=n/48,angle=Orbit.angle(i,scene.count)+(t-.5)*2*Math.PI/scene.count*.68
                            var px=width/2+Math.cos(angle)*r*1.30,py=height/2+Math.sin(angle)*r*1.30
                            if(n===0 || (!row.known && n%4<2) || (row.partial && n%16<2))c.moveTo(px,py);else c.lineTo(px,py)
                        }c.stroke()
                        if(row.selected || scene.start+i===linked){c.strokeStyle=row.selected ? view.ink : "#cbd4df";c.lineWidth=row.selected ? 1.8 : .8;c.stroke()}
                    }c.globalAlpha=1
                }
            }
        }
        Loader {
            anchors.fill:parent;active:scene.starsMode
            sourceComponent:Component {
                ProcessStarsLayer { view:scene.view;readings:scene.flowData;linkedSlot:scene.ledgerHover>=0 ? scene.ledgerHover : scene.focusedSlot }
            }
        }
        Column {
            anchors.centerIn:parent;spacing:4
            layer.enabled:view.gpuField
            Text { anchors.horizontalCenter:parent.horizontalCenter;text:view.percent(view.s.cpu);font.pixelSize:view.small ? 22 : 34;font.weight:Font.Light;color:view.ink }
            Text { anchors.horizontalCenter:parent.horizontalCenter;text:"CPU · MACHINE";font.family:"monospace";font.pixelSize:11;color:view.muted }
        }
        Item {
            anchors.fill:parent;layer.enabled:view.gpuField;visible:!scene.starsMode
        Repeater {
            model:scene.count
            Item {
                id:tag;required property int index
                readonly property var row:scene.flowData.slots[scene.slotAt(index)] || ({occupied:false})
                readonly property var p:Orbit.tag(index,scene.count,field.width,field.height)
                x:p.x-12;y:p.y-12;width:24;height:24;visible:row.occupied
                Rectangle { anchors.fill:parent;radius:12;color:tag.row.selected ? "#29303a" : "#dd040609";border.width:tag.row.selected ? 1 : 0;border.color:view.ink }
                Text { anchors.centerIn:parent;text:(scene.start+tag.index+1).toString().padStart(2,"0");font.pixelSize:11;font.family:"monospace";color:view.ink }
            }
        }
        }
        MouseArea {
            id:pointer;anchors.fill:parent;hoverEnabled:true;enabled:!scene.starsMode
            cursorShape:scene.hovered>=0 ? Qt.PointingHandCursor : Qt.ArrowCursor
            onPositionChanged:scene.rehover()
            onExited:scene.hovered=-1
            onClicked:mouse=>{var slot=Orbit.pick(mouse.x,mouse.y,scene.flowData.slots,scene.start,scene.count,width,height);if(slot>=0)scene.choose(scene.flowData.slots[slot])}
            ToolTip.visible:containsMouse && scene.hovered>=0
            ToolTip.text:scene.tooltip(scene.flowData.slots[scene.hovered])
        }
    }
    Item {
        id:ledger;layer.enabled:view.gpuField;x:scene.width-scene.ledgerWidth;y:scene.plotTop;width:scene.ledgerWidth;height:scene.plotHeight-(scene.pages>1 ? 36 : 0)
        Repeater {
            model:scene.count
            Button {
                id:rowButton;required property int index
                readonly property var row:scene.flowData.slots[scene.slotAt(index)] || ({occupied:false})
                objectName:"horizonWorkload"+scene.slotAt(index)
                x:0;y:(index+.5)/scene.count*ledger.height-16;width:ledger.width;height:32;padding:3;visible:row.occupied
                contentItem:Item {
                    Rectangle { x:0;y:3;width:3;height:22;radius:1;color:rowButton.row.color || view.muted }
                    Text { x:9;y:0;width:23;text:(scene.starsMode ? scene.start+rowButton.index+1 : scene.slotAt(rowButton.index)+1).toString().padStart(2,"0");color:view.muted;font.family:"monospace";font.pixelSize:11 }
                    Text { x:34;y:0;width:parent.width-34;text:rowButton.row.name || "";font.pixelSize:12;color:view.ink;elide:Text.ElideRight;textFormat:Text.PlainText }
                    Text { x:34;y:15;width:parent.width-34;text:(scene.starsMode ? scene.valueText(rowButton.row)+" · "+scene.ramText(rowButton.row)+" RAM · PID "+rowButton.row.pid : "PID "+rowButton.row.pid+" · "+scene.valueText(rowButton.row))+(rowButton.row.pinned ? " · pinned" : "");color:view.muted;font.family:"monospace";font.pixelSize:11;elide:Text.ElideRight }
                }
                background:Rectangle { radius:7;color:rowButton.row.selected ? "#192532" : rowButton.hovered ? "#111923" : "transparent";border.width:rowButton.activeFocus ? 1 : 0;border.color:view.accent }
                onActiveFocusChanged:{if(activeFocus)scene.focusedLane=index;else if(scene.focusedLane===index)scene.focusedLane=-1}
                onHoveredChanged:{if(hovered)scene.ledgerLane=index;else if(scene.ledgerLane===index)scene.ledgerLane=-1}
                Keys.onReturnPressed:scene.choose(rowButton.row)
                Keys.onEnterPressed:scene.choose(rowButton.row)
                onClicked:scene.choose(rowButton.row)
                ToolTip.visible:hovered;ToolTip.text:scene.tooltip(rowButton.row)
                Accessible.name:scene.tooltip(rowButton.row)
            }
        }
    }
    Text {
        x:0;y:scene.height-12;width:field.width;visible:!scene.starsMode
        text:"Disk glow · max known CPU/GPU · schematic lensing";color:view.muted;font.pixelSize:11;font.family:"monospace";elide:Text.ElideRight
    }
    Row {
        x:0;y:50;height:24;spacing:12;visible:scene.starsMode
        Text { anchors.verticalCenter:parent.verticalCenter;text:"Known RSS share:";color:view.muted;font.pixelSize:11;font.family:"monospace" }
        Repeater {
            model:[{d:7.6,label:"1%"},{d:17,label:"5%"},{d:24,label:"≥10% cap"}]
            Row {
                required property var modelData
                spacing:5;height:24
                Rectangle { anchors.verticalCenter:parent.verticalCenter;width:modelData.d;height:width;radius:width/2;color:"#93aaba" }
                Text { anchors.verticalCenter:parent.verticalCenter;text:modelData.label;color:view.muted;font.pixelSize:11;font.family:"monospace" }
            }
        }
        Row {
            height:24;spacing:5
            Rectangle { anchors.verticalCenter:parent.verticalCenter;width:12;height:12;radius:6;color:"transparent";border.color:view.muted }
            Text { anchors.verticalCenter:parent.verticalCenter;text:"? reading";color:view.muted;font.pixelSize:11;font.family:"monospace" }
        }
        Text { anchors.verticalCenter:parent.verticalCenter;text:"· schematic orbit";color:view.muted;font.pixelSize:11 }
    }
    Text {
        anchors.right:parent.right;y:height>0 ? scene.height/2 : 0;width:scene.ledgerWidth
        visible:scene.flowData.visibleCount===0
        text:scene.flowData.filter ? "No matching workloads" : "Waiting for retained workloads";wrapMode:Text.WordWrap;color:view.muted;font.pixelSize:13
    }
    Row {
        anchors.right:parent.right;anchors.bottom:parent.bottom;spacing:10;visible:scene.pages>1;anchors.bottomMargin:0
        Button { objectName:"horizonPrevious";text:"‹";implicitWidth:32;implicitHeight:32;enabled:scene.page>0;onClicked:scene.page--;Accessible.name:"Previous workload tracks" }
        Text { anchors.verticalCenter:parent.verticalCenter;text:(scene.page+1)+" / "+scene.pages;color:view.muted;font.pixelSize:11 }
        Button { objectName:"horizonNext";text:"›";implicitWidth:32;implicitHeight:32;enabled:scene.page<scene.pages-1;onClicked:scene.page++;Accessible.name:"Next workload tracks" }
    }
}
