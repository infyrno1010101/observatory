import QtQuick
import QtQuick.Layouts
import QtQuick.Controls

Rectangle {
    id:flow
    objectName:'atlasCoreHistory'
    required property var snapshot
    required property var tokens
    property var linkedCursor:null
    readonly property var series:snapshot.coreHistory ? snapshot.coreHistory.series:[]
    readonly property int total:snapshot.coreHistory ? snapshot.coreHistory.total:0
    readonly property int sampleIndex:axis.trackingCursor>=0 ? axis.trackingCursor:(snapshot.held || snapshot.replaying ? snapshot.position:Math.max(0,(snapshot.sampleTimes || []).length-1))
    readonly property int hoveredCore:hover.containsMouse && axis.trackingCursor>=0 ? nearestCore(hover.mouseY,axis.trackingCursor):-1
    property bool autoRange:true
    readonly property bool keyboardBusy:rangeButton.activeFocus
    function rangeCeiling(){if(!autoRange)return 100;var high=0;for(var i=0;i<series.length;i++)for(var j=0;j<series[i].values.length;j++)if(typeof series[i].values[j]==='number')high=Math.max(high,series[i].values[j]);var host=snapshot.cpuHistory || [];for(var i=0;i<host.length;i++)if(typeof host[i]==='number')high=Math.max(high,host[i]);return Math.min(100,Math.max(10,Math.ceil(high*1.1/10)*10))}
    readonly property real ceiling:rangeCeiling()
    function tooltip(){if(hoveredCore<0 || hoveredCore>=series.length || axis.trackingCursor<0)return '';var value=series[hoveredCore].values[axis.trackingCursor];return hoveredCore>=0 ? series[hoveredCore].label+' · '+(typeof value==='number' ? value.toFixed(1)+'%':'unavailable')+' · '+(snapshot.sampleLabels || [])[axis.trackingCursor]+'\nBands = 10–90% and 25–75% of displayed cores; dashed = median; white = host mean. COUNT = known cores at this sample':''}
    color:'#09131e';border.color:tokens.line;clip:true
    function colorFor(index){return Qt.hsla(.49+(index%11)*.009,.5,.66,.38)}
    function nearestCore(y,index){var best=-1,distance=Infinity;for(var i=0;i<series.length;i++){var value=series[i].values[index];if(typeof value!=='number')continue;var dy=Math.abs(y-(axis.height-8-value/ceiling*Math.max(1,axis.height-16)));if(dy<distance){distance=dy;best=i}}return best}
    function counts(){var bins=[];for(var b=0;b<12;b++)bins.push(0);for(var i=0;i<series.length;i++){var value=series[i].values[sampleIndex];if(typeof value==='number')bins[Math.min(11,Math.max(0,Math.floor(value/ceiling*12)))]++}return bins}
    readonly property var distribution:counts()
    function quantile(values,p){var at=(values.length-1)*p;return values[Math.floor(at)]+(values[Math.ceil(at)]-values[Math.floor(at)])*(at-Math.floor(at))}
    function interquartiles(){
        var result=[],times=snapshot.sampleTimes || []
        for(var i=0;i<times.length;i++){
            var values=[];for(var row=0;row<series.length;row++)if(typeof series[row].values[i]==='number')values.push(series[row].values[i])
            values.sort(function(a,b){return a-b})
            result.push(values.length ? {outerLow:quantile(values,.1),low:quantile(values,.25),median:quantile(values,.5),high:quantile(values,.75),outerHigh:quantile(values,.9),count:values.length}:null)
        }
        return result
    }
    readonly property var envelope:interquartiles()
    Text { x:8;y:6;text:'CORE HISTORY / '+flow.series.length+(flow.total>flow.series.length ? ' OF '+flow.total:'')+' TRACES';color:flow.tokens.muted;font.pixelSize:8;font.family:'monospace' }
    Text { visible:parent.width>440;anchors.right:parent.right;anchors.rightMargin:70;y:6;text:'10–90% / 25–75% / MEDIAN / HOST';color:flow.tokens.muted;font.pixelSize:7;font.family:'monospace' }
    Button { id:rangeButton;objectName:'atlasCoreRange';anchors.right:parent.right;anchors.rightMargin:5;y:2;padding:3;text:flow.autoRange ? 'AUTO':'0–100%';onClicked:flow.autoRange=!flow.autoRange
        contentItem:Text { text:rangeButton.text;color:flow.tokens.accent;font.family:'monospace';font.pixelSize:7 }
        background:Rectangle { color:rangeButton.hovered ? '#192b38':'#0b1722';border.color:rangeButton.activeFocus ? flow.tokens.accent:flow.tokens.line }
        Accessible.name:'Toggle core history auto range or fixed zero to one hundred percent'
    }
    SignalTrace {
        id:axis;x:4;y:23;width:parent.width-40;height:parent.height-29
        values:flow.snapshot.cpuHistory || [];times:flow.snapshot.sampleTimes || [];timeLabels:flow.snapshot.sampleLabels || []
        tokens:flow.tokens;tint:'#eff6ff';strokeWidth:1.6;unit:'%';readingLabel:'Host CPU mean';ceiling:flow.ceiling
        showAxis:height>42;axisWidth:showAxis ? 33:4;profileWidth:0;showEndpoint:false
        linkedCursor:flow.linkedCursor;cursor:flow.snapshot.held || flow.snapshot.replaying ? flow.snapshot.position:-1
        onTrackingCursorChanged:curves.requestPaint()
    }
    Item {
        x:axis.x+Math.max(4,axis.axisWidth);y:axis.y;width:Math.max(1,axis.plotRight-Math.max(4,axis.axisWidth));height:axis.height;clip:true
    Canvas {
        id:curves;objectName:'atlasCoreStatic';property int paintCount:0;x:-Math.max(4,axis.axisWidth);y:0;width:axis.width;height:axis.height;antialiasing:true
        transform:Matrix4x4 { matrix:Qt.matrix4x4(axis.scrollScale,0,0,axis.scrollOffset,0,1,0,0,0,0,1,0,0,0,0,1) }
        onWidthChanged:requestPaint();onHeightChanged:requestPaint()
        Connections { target:flow;function onSeriesChanged(){curves.requestPaint()}function onHoveredCoreChanged(){curves.requestPaint()}function onCeilingChanged(){curves.requestPaint()}function onEnvelopeChanged(){curves.requestPaint()}function onSampleIndexChanged(){curves.requestPaint()} }
        Connections { target:axis;function onTimesChanged(){curves.requestPaint()} }
        onPaint:{
            paintCount++
            var c=getContext('2d');c.reset();var bottom=height-8,span=Math.max(1,height-16)
            // Percentile ribbons summarize actual displayed-core readings at each timestamp.
            var band=flow.envelope,limit=Math.max(0,band.length-1)
            var layers=[{lo:'outerLow',hi:'outerHigh',fill:'rgba(91,146,216,.10)'},{lo:'low',hi:'high',fill:'rgba(112,210,193,.18)'}]
            for(var layer=0;layer<layers.length;layer++){
                var spec=layers[layer],start=0;c.fillStyle=spec.fill
                while(start<limit){
                    while(start<limit && !band[start])start++;if(start>=limit)break
                    var end=start;while(end+1<limit && band[end+1])end++
                    c.beginPath();for(var i=start;i<=end;i++){var xx=axis.staticXAt(i),yy=bottom-band[i][spec.hi]/flow.ceiling*span;if(i===start)c.moveTo(xx,yy);else c.lineTo(xx,yy)}
                    for(var i=end;i>=start;i--)c.lineTo(axis.staticXAt(i),bottom-band[i][spec.lo]/flow.ceiling*span)
                    c.closePath();c.fill();start=end+1
                }
            }
            var contours=['outerLow','low','median','high','outerHigh'];c.lineWidth=.7
            for(var contour=0;contour<contours.length;contour++){
                c.strokeStyle=contour===2 ? 'rgba(158,208,239,.7)':'rgba(122,182,220,.28)';c.setLineDash(contour===2 ? [3,3]:[]);c.beginPath();var connected=false
                for(var i=0;i<limit;i++){if(!band[i]){connected=false;continue}var x=axis.staticXAt(i),y=bottom-band[i][contours[contour]]/flow.ceiling*span;if(connected)c.lineTo(x,y);else c.moveTo(x,y);connected=true}c.stroke()
            }
            c.setLineDash([])
            for(var row=0;row<flow.series.length;row++){
                var values=flow.series[row].values,connected=false;c.strokeStyle=flow.colorFor(row);c.lineWidth=row===flow.hoveredCore ? 1.5:.65;c.globalAlpha=flow.hoveredCore<0 || row===flow.hoveredCore ? 1:.3;c.beginPath()
                for(var i=0;i<Math.max(0,values.length-1);i++){
                    if(typeof values[i]!=='number'){connected=false;continue}
                    var xx=axis.staticXAt(i),yy=bottom-values[i]/flow.ceiling*span
                    if(connected)c.lineTo(xx,yy);else c.moveTo(xx,yy);connected=true
                }
                c.stroke()
                var sample=flow.sampleIndex
                if(typeof values[sample]==='number'){c.fillStyle=flow.colorFor(row);c.fillRect(axis.staticXAt(sample)-1,bottom-values[sample]/flow.ceiling*span-1,2,2)}
            }
            c.globalAlpha=1
        }
    }
    }
    Canvas {
        id:arrivalCurves;objectName:'atlasCoreArrival';property int paintCount:0;x:axis.x;y:axis.y;width:axis.width;height:axis.height;antialiasing:true
        readonly property real progress:axis.motionController ? axis.motionController.progress:1
        onProgressChanged:if(visible)requestPaint()
        onWidthChanged:requestPaint();onHeightChanged:requestPaint()
        Connections { target:flow;function onSeriesChanged(){arrivalCurves.requestPaint()}function onHoveredCoreChanged(){arrivalCurves.requestPaint()}function onCeilingChanged(){arrivalCurves.requestPaint()} }
        Connections { target:axis;function onTimesChanged(){arrivalCurves.requestPaint()} }
        onPaint:{
            paintCount++;var c=getContext('2d');c.reset();var bottom=height-8,span=Math.max(1,height-16);c.save();c.beginPath();c.rect(Math.max(4,axis.axisWidth),0,Math.max(1,axis.plotRight-Math.max(4,axis.axisWidth)),height);c.clip()
            var band=flow.envelope,last=band.length-1
            if(last>0 && band[last] && band[last-1]){
                var a=band[last-1],b=band[last],x0=axis.xAt(last-1),x1=x0+(axis.xAt(last)-x0)*progress
                var layers=[{lo:'outerLow',hi:'outerHigh',fill:'rgba(91,146,216,.10)'},{lo:'low',hi:'high',fill:'rgba(112,210,193,.18)'}]
                for(var layer=0;layer<layers.length;layer++){
                    var spec=layers[layer];c.fillStyle=spec.fill;c.beginPath();c.moveTo(x0,bottom-a[spec.hi]/flow.ceiling*span);c.lineTo(x1,bottom-(a[spec.hi]+(b[spec.hi]-a[spec.hi])*progress)/flow.ceiling*span);c.lineTo(x1,bottom-(a[spec.lo]+(b[spec.lo]-a[spec.lo])*progress)/flow.ceiling*span);c.lineTo(x0,bottom-a[spec.lo]/flow.ceiling*span);c.closePath();c.fill()
                }
                var contours=['outerLow','low','median','high','outerHigh'];c.lineWidth=.7
                for(var k=0;k<contours.length;k++){var key=contours[k];c.strokeStyle=k===2 ? 'rgba(158,208,239,.7)':'rgba(122,182,220,.28)';c.setLineDash(k===2 ? [3,3]:[]);c.beginPath();c.moveTo(x0,bottom-a[key]/flow.ceiling*span);c.lineTo(x1,bottom-(a[key]+(b[key]-a[key])*progress)/flow.ceiling*span);c.stroke()}c.setLineDash([])
            }
            for(var row=0;row<flow.series.length;row++){
                var values=flow.series[row].values,last=values.length-1
                if(last<0 || typeof values[last]!=='number')continue
                c.strokeStyle=flow.colorFor(row);c.fillStyle=flow.colorFor(row);c.lineWidth=row===flow.hoveredCore ? 1.5:.65;c.globalAlpha=flow.hoveredCore<0 || row===flow.hoveredCore ? 1:.3
                var xx=axis.xAt(last),yy=bottom-values[last]/flow.ceiling*span
                if(last>0 && typeof values[last-1]==='number'){
                    var fromX=axis.xAt(last-1),fromY=bottom-values[last-1]/flow.ceiling*span
                    c.beginPath();c.moveTo(fromX,fromY);c.lineTo(fromX+(xx-fromX)*progress,fromY+(yy-fromY)*progress);c.stroke()
                }else c.fillRect(xx-1,yy-1,2,2)
            }
            c.globalAlpha=1;c.restore()
        }
    }
    Column {
        x:parent.width-30;y:24;width:25;height:parent.height-30;spacing:1
        Repeater { model:12
            Rectangle { required property int index;readonly property int count:flow.distribution[11-index];width:parent.width; height:Math.max(1,(parent.height-11)/12);color:'#10212d'
                Rectangle { height:parent.height;width:parent.width*parent.count/Math.max(1,Math.max.apply(null,flow.distribution));color:flow.tokens.accent;opacity:.6 }
            }
        }
    }
    Text { anchors.right:parent.right;anchors.rightMargin:6;y:17;text:'COUNT';color:flow.tokens.muted;font.pixelSize:6;font.family:'monospace' }
    MouseArea {
        id:hover;x:axis.x;y:axis.y;width:axis.width;height:axis.height;hoverEnabled:true;cursorShape:Qt.PointingHandCursor
        onPositionChanged:function(mouse){axis.publishHover(mouse.x)}
        onExited:axis.releaseHover()
        onClicked:function(mouse){var index=axis.nearestIndex(mouse.x);if(index>=0)monitor.inspect(index)}
        ChartTooltip { tokens:flow.tokens;visible:hover.containsMouse && flow.hoveredCore>=0 && axis.trackingCursor>=0;text:flow.tooltip() }
    }
    Accessible.name:'Measured logical CPU history, '+series.length+' displayed cores'
    Accessible.description:'Coloured lines show retained core utilization; white shows host mean. Right bars count known cores by utilization at the selected time. Missing samples remain gaps.'
}
