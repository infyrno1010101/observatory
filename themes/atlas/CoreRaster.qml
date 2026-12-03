import QtQuick
import QtQuick.Controls

Item {
    id:raster
    required property var snapshot
    required property var tokens
    property var linkedCursor:null
    property var motionController:{var item=parent;while(item){if(typeof item.atlasMotion!=='undefined')return item.atlasMotion;item=item.parent}return null}
    readonly property var series:(snapshot.coreHistory ? snapshot.coreHistory.series:[]).slice(0,64)
    readonly property var times:snapshot.sampleTimes || []
    readonly property int count:times.length
    readonly property real plotLeft:24
    readonly property real plotRight:Math.max(plotLeft+1,width-24)
    readonly property real plotBottom:Math.max(1,height-12)
    readonly property real step:(plotRight-plotLeft)/Math.max(1,count)
    readonly property real rowHeight:plotBottom/Math.max(1,series.length)
    readonly property real arrival:motionController ? motionController.progress:1
    readonly property bool scrolling:motionController && typeof motionController.canScroll!=='undefined' && motionController.canScroll && count>1 && times[0]===motionController.currentStart && times[count-1]===motionController.currentEnd
    readonly property real scrollPhase:scrolling ? motionController.scrollProgress:1
    readonly property real scrollScale:scrolling && motionController.previousCount>0 ? 1+(count/motionController.previousCount-1)*(1-scrollPhase):1
    readonly property real scrollOffset:scrolling && motionController.previousCount>0 ? plotLeft*(1-scrollScale)+(motionController.previousCount-1-motionController.previousLastIndex)*(plotRight-plotLeft)/motionController.previousCount*(1-scrollPhase):0
    property int hoverSample:-1
    property int hoverCore:-1
    readonly property int selected:linkedCursor && linkedCursor.time>=0 ? times.indexOf(linkedCursor.time):snapshot.held || snapshot.replaying ? snapshot.position:-1
    function shade(value){var t=Math.max(0,Math.min(1,value/100));return Qt.rgba(.12+t*.22,.28+t*.56,.38+t*.43,.18+t*.82)}
    function known(value){return typeof value==='number' && isFinite(value)}
    function release(){hoverSample=-1;hoverCore=-1;if(linkedCursor)linkedCursor.clear(raster)}
    Item { x:raster.plotLeft;y:0;width:raster.plotRight-raster.plotLeft;height:raster.plotBottom;clip:true
    Canvas {
        id:history;objectName:'atlasCoreRasterStatic';x:-raster.plotLeft;y:0;width:raster.width;height:raster.height;property int paintCount:0
        transform:Matrix4x4 { matrix:Qt.matrix4x4(raster.scrollScale,0,0,raster.scrollOffset,0,1,0,0,0,0,1,0,0,0,0,1) }
        onWidthChanged:requestPaint();onHeightChanged:requestPaint()
        Connections { target:raster;function onSeriesChanged(){history.requestPaint()} function onTimesChanged(){history.requestPaint()} function onTokensChanged(){history.requestPaint()} }
        onPaint:{
            paintCount++;var c=getContext('2d');c.reset();c.font='6px monospace';c.textAlign='right'
            for(var row=0;row<raster.series.length;row++){
                var data=raster.series[row].values,y=row*raster.rowHeight,h=Math.max(.6,raster.rowHeight-.7)
                c.fillStyle=raster.tokens.line;c.globalAlpha=.2;c.fillRect(raster.plotLeft,y,raster.plotRight-raster.plotLeft,h);c.globalAlpha=1
                for(var i=0;i<Math.min(data.length,raster.count-1);i++)if(raster.known(data[i])){c.fillStyle=raster.shade(data[i]);c.fillRect(raster.plotLeft+i*raster.step,y,Math.max(.5,raster.step-.4),h)}
            }
        }
    }
    }
    Canvas {
        id:latest;objectName:'atlasCoreRasterArrival';anchors.fill:parent;property int paintCount:0
        onWidthChanged:requestPaint();onHeightChanged:requestPaint()
        Connections { target:raster;function onSeriesChanged(){latest.requestPaint()} function onArrivalChanged(){if(raster.visible)latest.requestPaint()} function onScrollPhaseChanged(){if(raster.visible)latest.requestPaint()} }
        onPaint:{
            paintCount++;var c=getContext('2d');c.reset();if(!raster.count)return
            for(var row=0;row<raster.series.length;row++){
                var data=raster.series[row].values,value=data[raster.count-1],previous=data[raster.count-2]
                if(!raster.known(value))continue
                var reading=raster.known(previous) ? previous+(value-previous)*raster.arrival:value,y=row*raster.rowHeight,h=Math.max(.6,raster.rowHeight-.7)
                var cellX=(raster.plotRight-raster.step)*raster.scrollScale+raster.scrollOffset,cellLeft=Math.max(raster.plotLeft,cellX),cellRight=Math.min(raster.plotRight,cellX+raster.step*raster.scrollScale-.4);c.fillStyle=raster.shade(reading);if(cellRight>cellLeft)c.fillRect(cellLeft,y,cellRight-cellLeft,h)
                c.fillStyle=raster.tokens.accent;c.globalAlpha=.65;c.fillRect(raster.plotRight+4,y,Math.max(.5,(raster.width-raster.plotRight-5)*Math.max(0,Math.min(100,reading))/100),h);c.globalAlpha=1
            }
        }
    }
    Rectangle { readonly property real cellX:(raster.plotLeft+raster.selected*raster.step)*raster.scrollScale+raster.scrollOffset;visible:raster.selected>=0 && cellX+raster.step*raster.scrollScale>raster.plotLeft && cellX<raster.plotRight;x:Math.max(raster.plotLeft,cellX);y:0;width:Math.max(1,Math.min(raster.plotRight,cellX+raster.step*raster.scrollScale)-x);height:raster.plotBottom;color:'transparent';border.color:raster.tokens.accent;border.width:1;opacity:.65 }
    Repeater { model:raster.series.length
        Text { required property int index;visible:index%Math.max(1,Math.ceil(8/raster.rowHeight))===0;x:0;y:index*raster.rowHeight;width:raster.plotLeft-3;height:Math.max(7,raster.rowHeight);text:String(raster.series[index].label || raster.series[index].id).replace('CPU ','');color:raster.tokens.muted;font.family:'monospace';font.pixelSize:6;horizontalAlignment:Text.AlignRight }
    }
    Text { x:raster.plotLeft;y:raster.height-9;text:raster.series.length+'/'+(raster.snapshot.coreHistory ? raster.snapshot.coreHistory.total:raster.series.length)+' CORES · '+raster.count+' SAMPLES';color:raster.tokens.muted;font.family:'monospace';font.pixelSize:6 }
    Text { anchors.right:parent.right;y:raster.height-9;text:'0–100%';color:raster.tokens.muted;font.family:'monospace';font.pixelSize:6 }
    MouseArea {
        id:pointer;anchors.fill:parent;hoverEnabled:true
        onPositionChanged:function(mouse){
            if(!raster.count || !raster.series.length || mouse.x<raster.plotLeft || mouse.x>=raster.plotRight || mouse.y>=raster.plotBottom){raster.release();return}
            raster.hoverSample=Math.max(0,Math.min(raster.count-1,Math.floor(((mouse.x-raster.scrollOffset)/raster.scrollScale-raster.plotLeft)/raster.step)))
            raster.hoverCore=Math.max(0,Math.min(raster.series.length-1,Math.floor(mouse.y/raster.rowHeight)))
            if(raster.linkedCursor && raster.hoverSample>=0)raster.linkedCursor.update(raster.times[raster.hoverSample],raster)
        }
        onExited:raster.release()
        onClicked:if(raster.hoverSample>=0)monitor.inspect(raster.hoverSample)
    }
    ToolTip.visible:pointer.containsMouse && hoverSample>=0 && hoverCore>=0 && hoverCore<series.length
    ToolTip.text:{if(hoverCore<0 || hoverCore>=series.length)return '';var row=series[hoverCore],value=row.values[hoverSample];return row.label+' · '+(known(value) ? value.toFixed(1)+'%':'unavailable')+'\n'+((snapshot.sampleLabels || [])[hoverSample] || '')+' · click to Hold'}
    Component.onDestruction:release()
    Accessible.name:'Logical CPU history raster'
    Accessible.description:'Each row is a displayed logical CPU, up to 64; each column is a retained sample. Brightness maps measured utilization from zero to 100 percent. Empty cells mean unavailable. Right bars show latest readings; hover or click a cell to inspect its timestamp.'
}
