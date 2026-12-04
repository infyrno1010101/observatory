import QtQuick
import QtQuick.Window

Canvas {
    id: trace
    readonly property real maxTimeGap: {
        var gaps=[]
        for(var i=1;i<times.length;i++) if(times[i]>times[i-1]) gaps.push(times[i]-times[i-1])
        gaps.sort((a,b)=>a-b)
        return gaps.length ? Math.min(5,Math.max(1,gaps[Math.floor((gaps.length-1)/2)]))*2.5 : 3.75
    }
    function timeGap(index) { return index>0 && times[index]-times[index-1]>maxTimeGap }

    property var motionController:{var item=parent;while(item){if(typeof item.atlasMotion!=='undefined')return item.atlasMotion;item=item.parent}return null}
    function adjacentChange(series){if(!series || series.length<2)return false;var last=series[series.length-1],previous=series[series.length-2];return typeof last==='number' && typeof previous==='number' && last!==previous}
    readonly property bool changingReading:adjacentChange(values) || adjacentChange(baselineValues) || (contextDepth && contextTraces && contextTraces.length===2 && (adjacentChange(contextTraces[0]) || adjacentChange(contextTraces[1])))
    readonly property real arrival:motionController && changingReading ? motionController.progress:1
    onArrivalChanged:{if(visible && Window.window){var point=mapToItem(Window.window.contentItem,0,0);if(point.y+height>0 && point.y<Window.window.height)requestPaint()}}
    readonly property bool scrolling:motionController && typeof motionController.canScroll!=='undefined' && motionController.canScroll && times.length>1 && times[0]===motionController.currentStart && times[times.length-1]===motionController.currentEnd
    readonly property real scrollPhase:scrolling ? motionController.scrollProgress:1
    readonly property real displayStart:scrolling ? motionController.displayStart:(times.length ? times[0]:0)
    readonly property real displayEnd:scrolling ? motionController.displayEnd:(times.length ? times[times.length-1]:0)
    readonly property real scrollScale:times.length>1 ? (times[times.length-1]-times[0])/Math.max(.001,displayEnd-displayStart):1
    readonly property real scrollOffset:{var left=Math.max(4,axisWidth)+plotInset;return times.length>1 ? left*(1-scrollScale)+(times[0]-displayStart)/Math.max(.001,displayEnd-displayStart)*(plotRight-left):0}
    onScrollPhaseChanged:{if(visible && Window.window){var point=mapToItem(Window.window.contentItem,0,0);if(point.y+height>0 && point.y<Window.window.height)requestPaint()}}
    // Reveal only the newest measured segment; readouts retain exact samples.
    function revealX(index){return index===values.length-1 && index>0 && typeof values[index-1]==='number' ? xAt(index-1)+(xAt(index)-xAt(index-1))*arrival:xAt(index)}
    function revealValue(series,index){return index===values.length-1 && index>0 && typeof series[index-1]==='number' && typeof series[index]==='number' ? series[index-1]+(series[index]-series[index-1])*arrival:series[index]}
    // Styles are assigned during construction; normal data/size changes schedule paints.
    property real strokeWidth:1.1
    property bool contextDepth:false
    property var comparisonValues:[]
    property color comparisonTint:tokens.secondary || '#d799cf'
    // Full windows only: a missing sample breaks every derived guide containing it.
    function rollingMean(size){
        var result=[],sum=0,missing=0
        for(var i=0;i<values.length;i++){
            if(typeof values[i]==='number' && isFinite(values[i]))sum+=values[i];else missing++
            if(i>=size){if(typeof values[i-size]==='number' && isFinite(values[i-size]))sum-=values[i-size];else missing--}
            result.push(i>=size-1 && missing===0 ? sum/size:null)
        }
        return result
    }
    readonly property var contextTraces:contextDepth ? [rollingMean(5),rollingMean(15)]:[]
    property string plotStyle:'line'
    property bool barTopTrace:false
    property real barOffset:0
    readonly property real plotInset:plotStyle==='bars' ? 10:0
    property int paintCount: 0
    property bool profileEnabled:false
    property real profileMs:0
    property var values: []
    property var baselineValues:[]
    property var readoutValues:values
    property string hoverUnit:unit
    property int readingDecimals:2
    onBaselineValuesChanged:requestPaint()
    property var times: []
    property var timeLabels:[]
    property var tokens: ({line:'#243650', muted:'#96acc9', accent:'#66f4d5'})
    property color tint: tokens.accent
    property real minimum:0
    property var referenceLines:[]
    property real ceiling: 100
    readonly property real scaleCeiling:Math.max(minimum+0.000000001,ceiling)
    readonly property real scaleSpan:scaleCeiling-minimum
    function fraction(value){return (Math.max(minimum,Math.min(scaleCeiling,value))-minimum)/scaleSpan}
    function axisLabel(value){
        var decimals=scaleSpan<1 ? Math.min(8,Math.ceil(-Math.log(scaleSpan)/Math.LN10)+1):scaleSpan<100 ? 1:0
        var label=value.toFixed(decimals);return (decimals>0 ? label.replace(/\.?0+$/,''):label)+unit
    }
    readonly property var axisLabels:[axisLabel(scaleCeiling),axisLabel((minimum+scaleCeiling)/2),axisLabel(minimum)]
    property int cursor: -1
    property var linkedCursor:null
    property string readingLabel:'Reading'
    readonly property int linkedIndex:linkedCursor && linkedCursor.time>=0 ? timeIndex(linkedCursor.time):-1
    readonly property int trackingCursor:linkedCursor && linkedCursor.time>=0 ? linkedIndex:hoverCursor
    function timeIndex(time){if(!times.length || time<times[0] || time>times[times.length-1])return -1;var best=0,distance=Infinity;for(var i=0;i<times.length;i++){var delta=Math.abs(times[i]-time);if(delta<distance){best=i;distance=delta}}return best}
    function publishHover(x){var i=nearestIndex(x);hoverCursor=i;if(linkedCursor && i>=0)linkedCursor.update(times[i],trace)}
    function releaseHover(){hoverCursor=-1;if(linkedCursor)linkedCursor.clear(trace)}
    function valueReading(i){return typeof readoutValues[i]==='number' ? readoutValues[i].toFixed(readingDecimals)+(hoverUnit ? ' '+hoverUnit:''):'unavailable'}
    function hoverReading(){var i=trackingCursor;return i>=0 ? readingLabel+' · '+valueReading(i)+' · '+(timeLabels[i] ? timeLabels[i]+' · ':'')+'T−'+(times[times.length-1]-times[i]).toFixed(1)+' s':''}
    Component.onDestruction:releaseHover()
    onTrackingCursorChanged:requestPaint()
    HoverHandler { blocking:false;onPointChanged:if(hovered)trace.publishHover(point.position.x);onHoveredChanged:{if(hovered)trace.publishHover(point.position.x);else trace.releaseHover()} }
    property int hoverCursor: -1
    onHoverCursorChanged: requestPaint()
    property bool showEndpoint: false
    property bool fillArea: false
    property bool drawGrid: true
    property bool showTimeAxis:false
    property bool showAxis: false
    property int axisWidth: 0
    property int profileWidth:showAxis && width>300 ? 44:0
    readonly property real plotRight:width-4-profileWidth-plotInset
    function windowStatistics(){
        var count=0,total=0,low=Infinity,high=-Infinity
        for(var i=0;i<values.length;i++)if(typeof values[i]==='number' && isFinite(values[i])){count++;total+=values[i];low=Math.min(low,values[i]);high=Math.max(high,values[i])}
        var last=values.length ? values[values.length-1]:null,previous=values.length>1 ? values[values.length-2]:null
        return {count:count,minimum:count ? low:null,maximum:count ? high:null,mean:count ? total/count:null,last:typeof last==='number' && isFinite(last) ? last:null,delta:typeof last==='number' && typeof previous==='number' && isFinite(last) && isFinite(previous) ? last-previous:null}
    }
    readonly property var statistics:windowStatistics()
    function distribution(series){
        var bins=[];for(var i=0;i<12;i++)bins.push(0)
        for(var i=0;i<series.length;i++)if(typeof series[i]==='number')bins[Math.max(0,Math.min(11,Math.floor((series[i]-minimum)/scaleSpan*12))) ]++
        return bins
    }
    readonly property var frequencyBins:distribution(values)
    readonly property var comparisonBins:distribution(comparisonValues)
    // Five-sample trailing range; a missing sample breaks the entire envelope window.
    function trailingRanges(){
        var result=[]
        for(var i=0;i<values.length;i++){
            var low=Infinity,high=-Infinity,valid=true
            for(var j=Math.max(0,i-4);j<=i;j++){
                if(typeof values[j]!=='number' || !isFinite(values[j])){valid=false;break}
                low=Math.min(low,values[j]);high=Math.max(high,values[j])
            }
            result.push(valid ? {low:low,high:high}:null)
        }
        return result
    }
    readonly property var rangeEnvelope:trailingRanges()
    readonly property bool rangeBars:showAxis && height>=65
    Accessible.name:'Telemetry history'
    Accessible.description:'Thin line shows retained readings. Vertical whiskers show retained sample ranges; the shaded envelope is the trailing five-sample range; FREQ bars show their distribution; paired colors share a count scale. Dashed depth contours, when enabled, show complete 5- and 15-sample rolling means. Gaps remain unknown.'
    onProfileWidthChanged:requestPaint()
    property string unit: ''
    onValuesChanged: requestPaint()
    onTimesChanged: requestPaint()
    onTokensChanged: requestPaint()
    onTintChanged: requestPaint()
    onCeilingChanged: requestPaint()
    onCursorChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onShowEndpointChanged: requestPaint()
    onFillAreaChanged: requestPaint()
    onDrawGridChanged: requestPaint()
    onShowAxisChanged: requestPaint()
    onAxisWidthChanged: requestPaint()
    readonly property var samplePositions:{
        var positions=[],left=Math.max(4,axisWidth)+plotInset,right=plotRight
        for(var i=0;i<times.length;i++)positions.push(times.length>1 ? (times[i]-times[0])/Math.max(.001,times[times.length-1]-times[0])*(right-left)+left:right)
        return positions
    }
    function staticXAt(index){return index>=0 && index<samplePositions.length ? samplePositions[index]:plotRight}
    function xAt(index){return staticXAt(index)*scrollScale+scrollOffset}
    function nearestIndex(x) {
        if(!times.length)return -1
        var best=0,distance=Infinity
        for(var i=0;i<times.length;i++){var xx=xAt(i);if(xx<Math.max(4,axisWidth)+plotInset-.01 || xx>plotRight+.01)continue;var d=Math.abs(xx-x);if(d<distance){distance=d;best=i}}
        return best
    }
    Text { visible:trace.profileWidth>0 && trace.showAxis;x:trace.plotRight+7;y:0;text:'FREQ';color:trace.tokens.muted;font.pixelSize:7;font.family:'monospace' }
    TraceBackdrop { anchors.fill:parent;z:-1;trace:trace }
    onPaint: {
        var profileStart=profileEnabled ? Date.now():0
        paintCount += 1
        var c=getContext('2d');c.reset()
        var historyValues=values,historyTimes=times,baseValues=baselineValues,positions=samplePositions
        var scale=scrollScale,offset=scrollOffset,phase=arrival,plotEnd=plotRight,rangeMinimum=minimum,rangeMaximum=scaleCeiling,rangeWidth=scaleSpan
        function px(index){return (index>=0 && index<positions.length ? positions[index]:plotEnd)*scale+offset}
        function rx(index){return index===historyValues.length-1 && index>0 && typeof historyValues[index-1]==='number' ? px(index-1)+(px(index)-px(index-1))*phase:px(index)}
        function rv(series,index){return !trace.timeGap(index) && index===historyValues.length-1 && index>0 && typeof series[index-1]==='number' && typeof series[index]==='number' ? series[index-1]+(series[index]-series[index-1])*phase:series[index]}
        function f(value){return (Math.max(rangeMinimum,Math.min(rangeMaximum,value))-rangeMinimum)/rangeWidth}
        var left=Math.max(4,axisWidth)+plotInset, bottom=height-(showTimeAxis && height>=65 ? 22:8), top=8, span=Math.max(1,bottom-top)
        if(showAxis && showTimeAxis && height>=65 && historyTimes.length){
            c.fillStyle=tokens.muted;c.font='7px monospace';c.strokeStyle=tokens.line;c.lineWidth=.5
            var duration=displayEnd-displayStart,lag=historyTimes[historyTimes.length-1]-displayEnd
            for(var tick=0;tick<=4;tick++){
                var tx=left+(plotRight-left)*tick/4
                c.beginPath();c.moveTo(tx,bottom+2);c.lineTo(tx,bottom+5);c.stroke()
                c.textAlign=tick===0 ? 'left':tick===4 ? 'right':'center'
                c.fillText('T−'+(lag+duration*(1-tick/4)).toFixed(duration<10 ? 1:0)+'s',tx,bottom+14)
            }
        }
        c.save();c.beginPath();c.rect(left,top,Math.max(1,plotRight-left),span+1);c.clip()
        if(showAxis && height>=65 && typeof statistics.mean==='number'){
            var meanY=bottom-f(statistics.mean)*span
            c.strokeStyle=tint;c.globalAlpha=.3;c.lineWidth=.7;c.setLineDash([1,4]);c.beginPath();c.moveTo(left,meanY);c.lineTo(plotRight,meanY);c.stroke();c.setLineDash([]);c.globalAlpha=1
        }
        if(fillArea){
            var wash=c.createLinearGradient(0,top,0,bottom)
            var col=Qt.color(tint);wash.addColorStop(0,Qt.rgba(col.r,col.g,col.b,.18).toString());wash.addColorStop(1,Qt.rgba(col.r,col.g,col.b,.015).toString())
            c.fillStyle=wash
            var sample=0
            while(sample<historyValues.length){
                while(sample<historyValues.length && (typeof historyValues[sample]!=='number' || (baseValues.length && typeof baseValues[sample]!=='number')))sample++
                if(sample>=historyValues.length)break
                var first=sample;c.beginPath()
                c.moveTo(px(sample),baseValues.length ? bottom-f(baseValues[sample])*span:bottom)
                while(sample<historyValues.length && (sample===first || !trace.timeGap(sample)) && typeof historyValues[sample]==='number' && (!baseValues.length || typeof baseValues[sample]==='number')){c.lineTo(rx(sample),bottom-f(rv(historyValues,sample))*span);sample++}
                if(baseValues.length){for(var back=sample-1;back>=first;back--)c.lineTo(rx(back),bottom-f(rv(baseValues,back))*span)}
                else c.lineTo(rx(sample-1),bottom)
                c.closePath();c.fill()
            }
        }

        if(showAxis && fillArea && !baseValues.length && height>=65){
            // Layered measured ranges give depth without inventing extra traces.
            var band=rangeEnvelope,start=0;c.fillStyle=tint;c.globalAlpha=.075
            while(start<band.length){
                while(start<band.length && !band[start])start++
                if(start>=band.length)break
                var end=start;while(end+1<band.length && band[end+1] && !trace.timeGap(end+1))end++
                c.beginPath()
                for(var b=start;b<=end;b++){var xx=rx(b),yy=bottom-f(band[b].high)*span;if(b===start)c.moveTo(xx,yy);else c.lineTo(xx,yy)}
                for(var b=end;b>=start;b--)c.lineTo(rx(b),bottom-f(band[b].low)*span)
                c.closePath();c.fill();start=end+1
            }
            c.globalAlpha=1
        }
        if(contextDepth && height>=42){
            // Measured rolling means form quieter depth contours behind the exact trace.
            c.save();c.beginPath();c.rect(left,top,plotRight-left,span+1);c.clip()
            var near=contextTraces[0],far=contextTraces[1],start=0;c.fillStyle=tint;c.globalAlpha=.10
            while(start<near.length){
                while(start<near.length && (typeof near[start]!=='number' || typeof far[start]!=='number'))start++
                if(start>=near.length)break
                var end=start;while(end+1<near.length && !trace.timeGap(end+1) && typeof near[end+1]==='number' && typeof far[end+1]==='number')end++
                c.beginPath()
                for(var i=start;i<=end;i++){var bx=rx(i),by=bottom-f(rv(near,i))*span;if(i===start)c.moveTo(bx,by);else c.lineTo(bx,by)}
                for(var i=end;i>=start;i--)c.lineTo(rx(i),bottom-f(rv(far,i))*span)
                c.closePath();c.fill();start=end+1
            }
            for(var layer=contextTraces.length-1;layer>=0;layer--){
                var guide=contextTraces[layer],connected=false
                c.strokeStyle=layer===0 ? tint:(tokens.text || tint);c.lineWidth=layer===0 ? .8:.6;c.globalAlpha=layer===0 ? .48:.25
                c.setLineDash(layer===0 ? [3,2]:[1,3]);c.beginPath()
                for(var i=0;i<guide.length;i++){
                    if(trace.timeGap(i))connected=false
                    if(typeof guide[i]!=='number'){connected=false;continue}
                    var gx=rx(i),gy=bottom-f(rv(guide,i))*span
                    if(connected)c.lineTo(gx,gy);else c.moveTo(gx,gy)
                    connected=true
                }
                c.stroke();c.setLineDash([])
            }
            c.restore()
        }
        if(rangeBars){
            var group=Math.max(1,Math.ceil(historyValues.length/32));c.strokeStyle=tint;c.globalAlpha=.26;c.lineWidth=1
            for(var begin=0;begin<historyValues.length;begin+=group){
                var low=Infinity,high=-Infinity,valid=true,end=Math.min(historyValues.length,begin+group)
                for(var sample=begin;sample<end;sample++){if(typeof historyValues[sample]!=='number'){valid=false;break}low=Math.min(low,historyValues[sample]);high=Math.max(high,historyValues[sample])}
                if(!valid || !isFinite(low))continue
                var xx=(px(begin)+px(end-1))/2,lo=bottom-f(low)*span,hi=bottom-f(high)*span
                c.beginPath();c.moveTo(xx,hi);c.lineTo(xx,lo);c.moveTo(xx-2,hi);c.lineTo(xx+2,hi);c.stroke()
            }
            c.globalAlpha=1
        }
        c.restore()
        if(profileWidth>0 && showAxis){
            var bins=frequencyBins,paired=comparisonValues.length>0,other=comparisonBins
            var peak=1;for(var b=0;b<12;b++)peak=Math.max(peak,bins[b],paired ? other[b]:0)
            c.strokeStyle=tokens.line;c.lineWidth=.5;c.beginPath();c.moveTo(plotRight+4,top);c.lineTo(plotRight+4,bottom);c.stroke()
            c.fillStyle=tint;c.globalAlpha=.35
            for(var b=0;b<12;b++){
                var yy=bottom-(b+1)/12*span+1,barHeight=Math.max(1,span/12-2)
                c.fillRect(plotRight+7,yy,(profileWidth-24)*bins[b]/peak,paired ? Math.max(.5,barHeight/2):barHeight)
                if(paired){c.fillStyle=comparisonTint;c.fillRect(plotRight+7,yy+barHeight/2,(profileWidth-24)*other[b]/peak,Math.max(.5,barHeight/2));c.fillStyle=tint}
                if(!paired && span>110 && bins[b]>0){c.globalAlpha=.85;c.fillStyle=tokens.muted;c.font='7px monospace';c.textAlign='right';c.fillText(String(bins[b]),width-5,yy+barHeight*.5+3);c.fillStyle=tint;c.globalAlpha=.35}
            }
            c.globalAlpha=1
        }
        c.save();c.beginPath();c.rect(left-1,top,Math.max(1,plotRight-left+2),span+1);c.clip()
        if(plotStyle==='bars' || plotStyle==='comb'){
            c.save();c.beginPath();c.rect(left-1,top,plotRight-left+2,span+1);c.clip();c.fillStyle=tint;c.globalAlpha=plotStyle==='comb' ? .16:.65
            for(var i=0;i<historyValues.length;i++){
                if(typeof historyValues[i]!=='number')continue
                var gap=historyTimes.length>1 ? Math.abs(px(Math.min(historyTimes.length-1,i+1))-px(Math.max(0,i-1)))/(i>0 && i<historyTimes.length-1 ? 2:1):12
                var barWidth=plotStyle==='comb' ? 1:Math.max(1,Math.min(10,gap*.27))
                var xx=px(i)+barOffset*barWidth*1.25,yy=bottom-f(rv(historyValues,i))*span
                c.fillRect(xx-barWidth/2,yy,barWidth,Math.max(1,bottom-yy))
                if(plotStyle==='bars'){
                    c.globalAlpha=.95;c.fillRect(xx-barWidth/2,yy,barWidth,1)
                    c.globalAlpha=.65
                }
            }
            c.restore()
        }
        if(plotStyle==='bars' && barTopTrace){
            c.strokeStyle=tint;c.lineWidth=.8;c.globalAlpha=.65;c.beginPath();var linked=false
            for(var i=0;i<historyValues.length;i++){
                if(trace.timeGap(i))linked=false
                if(typeof historyValues[i]!=='number'){linked=false;continue}
                var bx=px(i),by=bottom-f(rv(historyValues,i))*span
                if(linked)c.lineTo(bx,by);else c.moveTo(bx,by);linked=true
            }
            c.stroke();c.globalAlpha=1
        }
        if(plotStyle!=='bars'){
            c.strokeStyle=tint;c.lineWidth=strokeWidth;c.beginPath()
            var connected=false,previousY=0
            for(var i=0;i<historyValues.length;i++){
                if(trace.timeGap(i))connected=false
                if(typeof historyValues[i] !== 'number'){connected=false;continue}
                var x=rx(i),y=bottom-f(rv(historyValues,i))*span
                if(connected){if(plotStyle==='steps')c.lineTo(x,previousY);c.lineTo(x,y)}else c.moveTo(x,y)
                connected=true;previousY=y
            }
            c.lineWidth=4;c.globalAlpha=.08;c.stroke()
            c.lineWidth=strokeWidth;c.globalAlpha=1;c.stroke();c.fillStyle=tint
            for(var k=0;k<historyValues.length;k++){
                if(typeof historyValues[k] !== 'number')continue
                var isolated=(k===0 || typeof historyValues[k-1]!=='number') && (k===historyValues.length-1 || typeof historyValues[k+1]!=='number')
                if(plotStyle!=='points' && historyValues.length>=30 && !isolated)continue
                c.beginPath();c.arc(rx(k),bottom-f(rv(historyValues,k))*span,plotStyle==='points' ? 1.9:1.3,0,Math.PI*2);c.fill()
            }
        }
        if((showEndpoint || showAxis) && historyValues.length && typeof historyValues[historyValues.length-1]==='number'){
            var last=historyValues.length-1,ex=rx(last),ey=bottom-f(rv(historyValues,last))*span
            c.fillStyle=tint;c.globalAlpha=.12;c.beginPath();c.arc(ex,ey,5+3*(1-arrival),0,Math.PI*2);c.fill()
            c.globalAlpha=1;c.beginPath();c.arc(ex,ey,2.5,0,Math.PI*2);c.fill()
            c.fillStyle=tokens.text || tint;c.fillRect(ex-.7,ey-.7,1.4,1.4)
        }
        if(showAxis && height>=65 && historyValues.length && typeof historyValues[historyValues.length-1]==='number'){
            var lastValue=historyValues[historyValues.length-1],tag=(Math.abs(lastValue)<1 ? lastValue.toFixed(2):lastValue.toFixed(1))+unit,tagY=Math.max(top,Math.min(bottom-13,bottom-f(lastValue)*span-7))
            c.font='9px monospace';var tagWidth=c.measureText(tag).width+8
            c.fillStyle='#132735';c.fillRect(plotRight-tagWidth,tagY,tagWidth,13);c.strokeStyle=tint;c.lineWidth=.5;c.strokeRect(plotRight-tagWidth,tagY,tagWidth,13)
            c.fillStyle=tokens.text || tint;c.textAlign='left';c.fillText(tag,plotRight-tagWidth+4,tagY+10)
        }
        if(showAxis && height>=65){
            for(var ref=0;ref<referenceLines.length;ref++){
                var line=referenceLines[ref];if(typeof line.value!=='number' || line.value<minimum || line.value>scaleCeiling)continue
                var ry=bottom-f(line.value)*span;c.strokeStyle=line.color || tokens.muted;c.fillStyle=line.color || tokens.muted;c.globalAlpha=.7;c.lineWidth=.7;c.setLineDash([2,3]);c.beginPath();c.moveTo(left,ry);c.lineTo(plotRight,ry);c.stroke();c.setLineDash([]);c.font='7px monospace';var leftLabel=referenceLines.length>1 && ref===0;c.textAlign=leftLabel ? 'left':'right';c.fillText(line.label,leftLabel ? left+3:plotRight-3,Math.max(top+7,Math.min(bottom-2,ry-3)));c.globalAlpha=1
            }
        }
        if(trackingCursor>=0 && trackingCursor<historyTimes.length){
            c.strokeStyle=tokens.accent;c.lineWidth=1;c.globalAlpha=.5;c.beginPath();c.moveTo(px(trackingCursor),top);c.lineTo(px(trackingCursor),bottom);c.stroke();c.globalAlpha=1
            if(typeof historyValues[trackingCursor]==='number'){var hy=bottom-f(historyValues[trackingCursor])*span;c.strokeStyle=tokens.text || tokens.accent;c.beginPath();c.arc(px(trackingCursor),hy,4,0,Math.PI*2);c.stroke()}
        }
        if(cursor>=0 && cursor<historyTimes.length){
            c.strokeStyle=tokens.muted;c.lineWidth=1;c.setLineDash([3,4]);c.beginPath();c.moveTo(px(cursor),top);c.lineTo(px(cursor),bottom);c.stroke()
        }
        c.restore()
        if(profileEnabled)profileMs+=Date.now()-profileStart
    }
}
