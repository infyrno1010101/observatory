import QtQuick
import QtQuick.Window
import QtQuick.Controls
import "StarGeometry.js" as Stars

Item {
    id:starsLayer
    objectName:"processStarsLayer"
    required property var view
    required property var readings
    property int linkedSlot:-1
    readonly property bool historic:!!(view.s.held || view.s.replaying)
    readonly property real stamp:(view.s.sampleTimes || [])[view.s.position || 0] || 0
    property bool anchored:false
    property real anchorTime:0
    property real anchorPhase:0
    readonly property bool canonical:!!readings.canonical
    property bool wasCanonical:false
    property bool resetPins:false
    readonly property real replayTime:canonical ? starTime : -1
    onReplayTimeChanged:if(reconcileTimer)reconcileTimer.restart()
    readonly property real starTime:canonical ? ((stamp%240)+240)%240 : ((anchorTime+view.phase-anchorPhase)%240+240)%240
    property bool hoverPending:false
    property int hoverSamples:0
    property bool pointerKnown:false
    property real lastPointerX:0
    property real lastPointerY:0
    property double lastPointerStamp:0
    // A high-rate mouse can deliver hundreds of moves per scene frame. Resolve
    // its latest position once with the existing clock, rather than recomputing
    // every star (and publishing pin changes) for each raw event.
    onStarTimeChanged:if(pointer && pointer.hovered)maybeSampleHover()
    onVisibleChanged:if(!visible){hoverPending=false;pointerKnown=false}
    Timer {
        interval:16;repeat:true
        running:starsLayer.visible && view.host.visible && view.host.visibility!==Window.Minimized && pointer && pointer.hovered && (!view.motion || !view.gpuField)
        onTriggered:starsLayer.maybeSampleHover()
    }
    property int picked:-1
    property int pickedCopy:0
    property int selectedCopy:0
    property int hoverCopy:0
    readonly property vector2d pinCopies:Qt.vector2d(selectedCopy,hoverCopy)
    property string selectedKey:""
    property int selectedPin:-1
    property real selectedTime:0
    property string hoverKey:""
    property int hoverPin:-1
    property real hoverTime:0
    property var labelPoint:null
    property var labelRow:null
    readonly property vector4d pinSpec:Qt.vector4d(canonical ? -1 : selectedPin,selectedTime,canonical ? -1 : hoverPin,hoverTime)
    function syncClock() {
        if(!anchored && !stamp)return
        if(!anchored || (wasCanonical && !canonical)) { anchorTime=stamp%240;anchorPhase=view.phase;anchored=true }
        wasCanonical=canonical
    }
    onStampChanged:{if(!anchored && stamp)syncClock();if(canonical && reconcileTimer)reconcileTimer.restart()}
    onCanonicalChanged:{syncClock();resetPins=true;if(reconcileTimer)reconcileTimer.restart()}
    Component.onCompleted:{syncClock();reconcileTimer.restart()}
    Timer { id:reconcileTimer;interval:0;onTriggered:starsLayer.reconcile() }
    function release(slot,key,time) { if(slot>=0 && key && !canonical)processStars.setOffset(slot,key,time-starTime) }
    function dominantCopy(row,time) { var age=((time/240+row.seed)%1+1)%1;return age<1/240 ? 1 : 0 }
    function setHover(slot,copy) {
        var row=readings.slots[slot],key=row && row.occupied ? row.key : ""
        if(key===hoverKey)return
        var old=hoverPin,oldKey=hoverKey,oldTime=hoverTime
        hoverPin=key ? slot : -1;hoverKey=key
        hoverTime=key && key===selectedKey ? selectedTime : key ? starTime+row.phaseOffset : 0
        hoverCopy=key===selectedKey ? selectedCopy : key ? (copy===undefined ? dominantCopy(row,hoverTime) : copy) : 0
        if(oldKey!==selectedKey)release(old,oldKey,oldTime)
        updateLabel()
    }
    function reconcile() {
        var row=readings.slots[readings.selectedSlot],key=row && row.occupied ? row.key : ""
        if(key!==selectedKey || (row && row.slot!==selectedPin) || resetPins) {
            var old=selectedPin,oldKey=selectedKey,oldTime=selectedTime
            selectedPin=key ? row.slot : -1;selectedKey=key
            selectedTime=key && !resetPins && key===hoverKey ? hoverTime : key ? starTime+row.phaseOffset : 0
            selectedCopy=key && key===hoverKey && !resetPins ? hoverCopy : key ? dominantCopy(row,selectedTime) : 0
            if(oldKey!==hoverKey && oldKey!==key && !resetPins)release(old,oldKey,oldTime)
        }
        if(hoverPin>=0 && (!readings.slots[hoverPin].occupied || readings.slots[hoverPin].key!==hoverKey)){hoverPin=-1;hoverKey="";picked=-1}
        if(resetPins && hoverPin>=0){var hoverRow=readings.slots[hoverPin];hoverTime=starTime+(hoverRow ? hoverRow.phaseOffset : 0);if(hoverRow)hoverCopy=dominantCopy(hoverRow,hoverTime)}
        resetPins=false
        if(canonical && pointer.hovered){var hit=Stars.pick(pointer.point.position.x,pointer.point.position.y,readings.slots,starTime,width,height,pinSpec,pinCopies);picked=hit ? hit.slot : -1;if(hit)pickedCopy=hit.copy}
        setHover(linkedSlot>=0 ? linkedSlot : picked,linkedSlot>=0 ? undefined : pickedCopy)
        updateLabel();if(fallback.visible)fallback.requestPaint()
    }
    function maybeSampleHover() {
        if(hoverPending || pointer.point.position.x!==lastPointerX || pointer.point.position.y!==lastPointerY)sampleHover()
    }
    function sampleHover() {
        if(!visible || !pointer.hovered){hoverPending=false;return}
        var now=Date.now(),x=pointer.point.position.x,y=pointer.point.position.y
        var moved=Math.hypot(x-lastPointerX,y-lastPointerY)
        var elapsed=Math.max(.001,Math.min(.05,(now-lastPointerStamp)/1000))
        var known=pointerKnown
        pointerKnown=true;lastPointerX=x;lastPointerY=y;lastPointerStamp=now
        // Avoid pin/unpin and texture churn as a fast sweep brushes many stars.
        // Recheck on the next frame; settling resolves the exact current star.
        if(view.motion && view.gpuField && (!known || moved>Math.max(6,1000*elapsed))) {
            hoverPending=true;picked=-1
            setHover(linkedSlot>=0 ? linkedSlot : -1)
            return
        }
        hoverPending=false
        hoverSamples++
        var hit=Stars.pick(x,y,readings.slots,starTime,width,height,pinSpec,pinCopies)
        picked=hit ? hit.slot : -1;if(hit)pickedCopy=hit.copy
        setHover(linkedSlot>=0 ? linkedSlot : picked,linkedSlot>=0 ? undefined : pickedCopy)
    }
    onReadingsChanged:if(reconcileTimer)reconcileTimer.restart()
    // Rank changes can update linkedSlot while the scene's readings binding is
    // evaluating. Offset publication must wait until that binding has settled.
    onLinkedSlotChanged:if(reconcileTimer)reconcileTimer.restart()
    function updateLabel() {
        var slot=hoverPin>=0 ? hoverPin : selectedPin,row=readings.slots[slot]
        if(!row || !row.occupied){if(labelPoint){labelPoint=null;leader.requestPaint()}labelRow=null;return}
        var a=Stars.point(row,starTime,0,width,height,pinSpec,pinCopies),b=Stars.point(row,starTime,1,width,height,pinSpec,pinCopies)
        labelPoint=hoverPin>=0 ? (hoverCopy ? b : a) : a.alpha>=b.alpha ? a : b;labelRow=row;leader.requestPaint()
    }
    onWidthChanged:updateLabel()
    onHeightChanged:updateLabel()
    function rowTooltip(row) {
        if(!row || !row.occupied)return ""
        return row.name+" · "+row.kind+" PID "+row.pid+"\n"+readings.title+": "+(!row.known ? "—" : (row.partial ? "≥" : "")+row.value.toFixed(1)+readings.unit)+"\nRSS "+(row.ramKnown ? row.memory.toFixed(1)+" MiB · "+(100*row.ramShare).toFixed(2)+"% of known RSS in this directory" : "unknown")+(row.sizeClamped ? " · glyph size capped" : "")+"\nClick to inspect. Orbit is schematic, not age or process death."
    }
    Image { id:texture;source:"image://processstars/"+starsLayer.readings.revision;cache:false;smooth:false;visible:false }
    Loader {
        anchors.fill:parent;active:view.gpuField
        sourceComponent:Component {
            ProcessStarsGpu {
                source:texture;phase:starsLayer.starTime;pinSpec:starsLayer.pinSpec;pinCopies:starsLayer.pinCopies;selectedSlot:starsLayer.readings.selectedSlot
                onStatusChanged:if(status===ShaderEffect.Error)view.shaderFailed=true
            }
        }
    }
    Canvas {
        id:fallback;anchors.fill:parent;visible:!view.gpuField
        property real time:starsLayer.starTime
        onTimeChanged:if(visible)requestPaint()
        onWidthChanged:requestPaint()
        onHeightChanged:requestPaint()
        onPaint:{
            if(!visible)return
            var c=getContext("2d");c.reset();var shadow=Math.min(width,height)*.24
            c.save();c.beginPath();c.rect(0,0,width,height);c.arc(width/2,height/2,shadow,0,Math.PI*2,true);c.clip()
            for(var i=0;i<starsLayer.readings.slots.length;i++){
                var row=starsLayer.readings.slots[i];if(!row.occupied)continue
                for(var k=0;k<2;k++){
                    var p=Stars.point(row,starsLayer.starTime,k,width,height,starsLayer.pinSpec,starsLayer.pinCopies);if(p.alpha<.001)continue
                    c.globalAlpha=p.alpha;c.fillStyle=row.color;c.strokeStyle=row.selected ? view.ink : row.color;c.lineWidth=row.selected ? 2 : 1
                    c.beginPath();c.arc(p.x,p.y,row.radius,0,Math.PI*2)
                    if(row.known && row.ramKnown)c.fill();else c.stroke()
                    if(row.selected){c.beginPath();c.arc(p.x,p.y,row.radius+2,0,Math.PI*2);c.stroke()}
                }
            }c.restore();c.globalAlpha=1
        }
    }
    Canvas {
        id:leader;anchors.fill:parent
        onPaint:{var c=getContext("2d");c.reset();if(!starsLayer.labelPoint)return;c.strokeStyle="#8aabbc";c.lineWidth=.7;c.beginPath();c.moveTo(starsLayer.labelPoint.x,starsLayer.labelPoint.y);c.lineTo(nameTag.x+8,nameTag.y+nameTag.height);c.stroke()}
    }
    Rectangle {
        id:nameTag;visible:!!starsLayer.labelPoint
        x:starsLayer.labelPoint ? Math.max(4,Math.min(starsLayer.width-width-4,starsLayer.labelPoint.x+14)) : 0
        y:starsLayer.labelPoint ? Math.max(4,starsLayer.labelPoint.y-35) : 0
        width:Math.min(230,nameLabel.implicitWidth+16);height:30;radius:8;color:"#ec040609";border.color:"#35485a"
        Text { id:nameLabel;anchors.centerIn:parent;width:Math.min(214,implicitWidth);text:starsLayer.labelRow ? starsLayer.labelRow.name+" · "+starsLayer.labelRow.pid : "";color:view.ink;font.pixelSize:12;elide:Text.ElideRight;textFormat:Text.PlainText }
    }
    HoverHandler {
        id:pointer;blocking:true
        cursorShape:starsLayer.hoverPin>=0 ? Qt.PointingHandCursor : Qt.ArrowCursor
        onHoveredChanged:if(hovered)starsLayer.hoverPending=true;else{starsLayer.hoverPending=false;starsLayer.pointerKnown=false;starsLayer.picked=-1;if(starsLayer.linkedSlot<0)starsLayer.setHover(-1)}
    }
    MouseArea {
        anchors.fill:parent
        onClicked:mouse=>{var hit=Stars.pick(mouse.x,mouse.y,starsLayer.readings.slots,starsLayer.starTime,width,height,starsLayer.pinSpec,starsLayer.pinCopies);if(hit)view.selectCurrent(starsLayer.readings.slots[hit.slot])}
    }
    ToolTip.visible:pointer.hovered && starsLayer.hoverPin>=0
    ToolTip.text:starsLayer.rowTooltip(starsLayer.readings.slots[starsLayer.hoverPin])
}
