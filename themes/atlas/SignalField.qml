import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "FieldSurface.js" as Surface
import "RibbonDepth.js" as Depth

Rectangle {
    id:field
    property var linkedCursor:null
    property var atlasMotion:null
    required property var snapshot
    required property var tokens
    property bool motionEnabled:true
    property bool active:true
    property int quality:1
    property string selectedResource:''
    readonly property bool inspectorOpen:inspector.visible
    readonly property bool keyboardBusy:inspectorOpen || cpuInspect.activeFocus || gpuInspect.activeFocus
    readonly property bool animated:motionEnabled && quality>0
    readonly property int frameInterval:quality===2 ? 33:100
    readonly property int pointCount:quality===2 ? 1800:1100
    readonly property var surfacePoints:makeSurface(pointCount)
    readonly property var surfaceWeave:Surface.weave(surfacePoints)
    function buffers(count){return {x:new Float32Array(count),y:new Float32Array(count),z:new Float32Array(count),size:new Float32Array(count),facing:new Uint8Array(count),colour:new Uint8Array(count),light:new Float32Array(count),valid:new Uint8Array(count),heads:new Int32Array(60),weaveHeads:new Int32Array(6),weaveNext:new Int32Array(count*2),error:new Float32Array(count),distance:new Float32Array(count),next:new Int32Array(count)}}
    readonly property var cpuBuffer:buffers(pointCount)
    readonly property var gpuBuffer:buffers(pointCount)
    function makeSurface(count){
        var points=[],golden=Math.PI*(3-Math.sqrt(5))
        for(var i=0;i<count;i++){
            var y=1-2*(i+.5)/count,angle=i*golden+.055*Math.sin(i*12.9898),r=Math.sqrt(Math.max(0,1-y*y))
            points.push({x:Math.cos(angle)*r,y:y,z:Math.sin(angle)*r,latitude:Math.asin(y),angle:angle,waveSin:Math.sin(angle*3+Math.asin(y)*2),waveCos:Math.cos(angle*3+Math.asin(y)*2),crease:Math.cos(Math.asin(y)*6-angle*2),bend:Math.sin(Math.asin(y)*2),cross:Math.sin(angle*2),grain:.5+.5*Math.sin(i*19.713),grainX:Math.sin(i*7.137),grainY:Math.cos(i*11.731),layer:i%5<2 ? .35+.59*(.5+.5*Math.sin(i*4.17)):1})
        }
        return points
    }
    function curveParameters(count){
        var result=[]
        for(var i=0;i<=count;i++){var t=i/count;result.push({t:t,arch:Math.sin(Math.PI*t),sine:Math.sin(t*Math.PI*2),cosine:Math.cos(t*Math.PI*2)})}
        return result
    }
    readonly property var lineParameters:curveParameters(48)
    readonly property var membraneParameters:curveParameters(32)
    signal inspectHistory()
    function makePalette(magenta){var colors=[];for(var i=0;i<64;i++)colors.push((magenta ? 'rgba(226,111,203,':'rgba(104,224,241,')+(i/63).toFixed(3)+')');return colors}
    readonly property var cyanPalette:makePalette(false)
    readonly property var magentaPalette:makePalette(true)
    readonly property var seamPalette:makeSeamPalette()
    function makeSeamPalette(){var result=[];for(var i=0;i<64;i++)result.push('rgba(170,171,227,'+(i/63).toFixed(3)+')');return result}
    function cloudCentre(gpu,w,h){
        var orbit=Math.min(w*.12,h*.30),angle=phase*.68,side=gpu ? 1:-.6
        var separation=.78+.24*Math.sin(phase*.41)
        return {x:w*.48+side*orbit*(separation*Math.cos(angle)+.18*Math.sin(phase*.37+(gpu ? 1.1:0))),y:h*.50+h*.035*Math.sin(phase*.43)+(gpu ? .46*Math.sin(angle*1.12):-.32*Math.sin(angle*.93))*orbit,z:(gpu ? 1:-1)*h*.12*Math.sin(angle*.87)}
    }
    readonly property var cpuCentre:cloudCentre(false,mesh.width,mesh.height)
    readonly property var gpuCentre:cloudCentre(true,mesh.width,mesh.height)
    property real visualCpu:cpu
    property real visualGpu:gpu
    Behavior on visualCpu { enabled:field.animated && field.active;NumberAnimation { duration:400;easing.type:Easing.OutCubic } }
    Behavior on visualGpu { enabled:field.animated && field.active;NumberAnimation { duration:400;easing.type:Easing.OutCubic } }
    property real phase:0
    property real lastFrameTime:0
    property int paintCount:0
    property int completedPaintCount:0
    property bool profileEnabled:false
    property var profileTotals:({frames:0,setupMs:0,geometryMs:0,weaveMs:0,particlesMs:0,finishMs:0})
    readonly property real cpu:typeof snapshot.cpu==='number' ? snapshot.cpu/100:0
    readonly property bool gpuKnown: snapshot.gpu && typeof snapshot.gpu.util==='number'
    readonly property real gpu:snapshot.gpu && typeof snapshot.gpu.util==='number' ? snapshot.gpu.util/100:0
    Label { z:10;anchors.right:parent.right;anchors.top:parent.top;anchors.margins:12;visible:!field.gpuKnown;text:'GPU SOURCE UNAVAILABLE';color:field.tokens.muted;font.pixelSize:12 }
    color:'#070e18';border.color:tokens.line;radius:2
    component FieldButton:Button {
        id:button;padding:7
        contentItem:Text { text:button.text;color:field.tokens.text;font.pixelSize:11;font.family:'monospace';horizontalAlignment:Text.AlignHCenter;verticalAlignment:Text.AlignVCenter }
        background:Rectangle { color:button.down ? '#203b47':button.hovered ? '#1b303d':'#0b1722';border.color:button.activeFocus ? field.tokens.accent:field.tokens.line;radius:3 }
    }
    function percent(v){return typeof v==='number' ? v.toFixed(1)+'%':'—'}
    function rate(v){return typeof v==='number' ? v.toFixed(2)+' MiB/s':'—'}
    onSnapshotChanged:if(active)mesh.requestPaint()
    onActiveChanged:if(active)mesh.requestPaint()
    onPhaseChanged:mesh.requestPaint()
    onQualityChanged:mesh.requestPaint()
    onSelectedResourceChanged:mesh.requestPaint()
    Timer {
        interval:field.frameInterval;repeat:true;running:field.animated && field.active && field.visible
        onRunningChanged:field.lastFrameTime=Date.now()
        onTriggered:{var now=Date.now();var elapsed=Math.max(0,Math.min(150,now-field.lastFrameTime));field.lastFrameTime=now;field.phase+=elapsed*.00055}
    }
    Text { objectName:'atlasFieldTitle';x:16;y:13;text:'04 / SIGNAL FIELD';color:field.tokens.accent;font.pixelSize:10;font.family:'monospace';font.letterSpacing:1.6 }
    Text { anchors.right:parent.right;anchors.rightMargin:16;y:field.height-23;text:field.animated ? (field.quality===2 ? 'SMOOTH / 30 FPS TARGET':'EFFICIENT / 10 FPS TARGET'):'STILL / INSPECT';color:field.tokens.muted;font.pixelSize:9;font.family:'monospace' }
    Canvas {
        id:mesh;renderStrategy:Canvas.Threaded;onPainted:field.completedPaintCount++;x:8;y:42;width:parent.width-16;height:parent.height-77;antialiasing:true
        onWidthChanged:requestPaint();onHeightChanged:requestPaint()
        onPaint:{
            var profileStart=field.profileEnabled ? Date.now():0,profileMark=profileStart,profile=field.profileTotals
            field.paintCount++
            var phase=field.phase
            var c=getContext('2d');c.reset();var w=width,h=height,center=w*.5
            c.strokeStyle='#0e1b27';c.lineWidth=.5
            for(var gx=0;gx<w;gx+=42){c.beginPath();c.moveTo(gx,0);c.lineTo(gx,h);c.stroke()}
            for(var gy=0;gy<h;gy+=36){c.beginPath();c.moveTo(0,gy);c.lineTo(w,gy);c.stroke()}
            var lobes=[],centres=[field.cpuCentre,field.gpuCentre]
            for(var resource=0;resource<2;resource++){
                var centre=centres[resource],load=resource ? field.visualGpu:field.visualCpu,size=Math.min(w*.21,h*(resource ? .29:.31))*(1+load*.10)
                for(var lobe=0;lobe<3;lobe++){
                    var t=phase*(.88+lobe*.13)+resource*1.8+lobe*2.094
                    var radius=size*(.61+.11*Math.sin(phase*.73+lobe*1.7+resource)+.035*Math.sin(phase*.39+lobe*2))
                    lobes.push({x:centre.x+size*(.53*Math.sin(t)+.14*Math.sin(t*.63)),y:centre.y+size*(.35*Math.cos(t*.83)+.10*Math.sin(t*1.21)),z:centre.z+size*.28*Math.sin(t*.71+2),r:radius,inv:1/(radius*radius*2.56)})
                }
            }
            // Shared slow waves deform both the membrane and the particle surfaces.
            var sin12=Math.sin(phase*.63),cos12=Math.cos(phase*.63),sin14=Math.sin(phase*.81),cos14=Math.cos(phase*.81)
            function curveFrame(param){
                var twist=.38*(param.sine*cos12+param.cosine*sin12)+.12*param.arch*Math.sin(phase*.37+param.t*3),tt=param.t+.085*Math.sin(phase*.48)*param.arch*param.arch
                return {x:w*(.17+.66*tt),arch:Math.pow(Math.max(0,Math.sin(Math.PI*tt)),.94+.13*Math.sin(phase*.39))*(1+.075*Math.sin(phase*.85+param.t*4)),sine:Math.sin(twist),cosine:Math.cos(twist),wave:h*.065*(param.sine*cos14+param.cosine*sin14)}
            }
            var lineFrames=field.lineParameters.map(curveFrame),membraneFrames=field.membraneParameters.map(curveFrame)
            function bandAngle(band){var angle=(band+.5)/24*Math.PI*2;return {sine:Math.sin(angle),cosine:Math.cos(angle)}}
            function ribbonPoint(t,band,sample,angle){
                if(!sample)sample=curveFrame({t:t,arch:Math.sin(Math.PI*t),sine:Math.sin(t*Math.PI*2),cosine:Math.cos(t*Math.PI*2)})
                if(!angle)angle=bandAngle(band)
                var sine=angle.sine*sample.cosine+angle.cosine*sample.sine,cosine=angle.cosine*sample.cosine-angle.sine*sample.sine
                var depth=-sine*sample.arch*h*.40,perspective=1/(1-depth/(h*3))
                return {x:w*.5+(sample.x-w*.5)*perspective,y:h*.52+sample.arch*(cosine*h*(.43+.045*Math.sin(phase*.61+(cosine<0 ? 1.4:4.1)))+sample.wave+h*.035*Math.sin(phase*.51+t*5+cosine)*sample.arch)*perspective,z:depth/h}
            }
            var ribbonSheens=[]
            for(var face=0;face<4;face++){
                var upper=face%2===1,front=face>=2,sheen=c.createLinearGradient(w*.15,0,w*.85,h)
                sheen.addColorStop(0,upper ? 'rgba(198,144,119,.08)':'rgba(75,155,153,.07)')
                sheen.addColorStop(.45,upper ? (front ? 'rgba(223,169,148,.20)':'rgba(161,117,146,.13)'):(front ? 'rgba(113,220,185,.20)':'rgba(66,139,162,.13)'))
                sheen.addColorStop(1,upper ? 'rgba(198,144,119,.08)':'rgba(75,155,153,.07)');ribbonSheens.push(sheen)
            }
            // Sample each filament once; paint its back/front segments in depth order.
            var ribbonPaths=[]
            for(var pathBand=0;pathBand<24;pathBand+=2){var points=[],pathAngle=bandAngle(pathBand);for(var sample=0;sample<=48;sample++)points.push(ribbonPoint(sample/48,pathBand,lineFrames[sample],pathAngle));ribbonPaths.push(points)}
            var ribbonSheets={}
            for(var sheetBand=0;sheetBand<24;sheetBand+=6){
                var lower=[],upper=[],lowAngle=bandAngle(sheetBand-.32),highAngle=bandAngle(sheetBand+.32),quads=[]
                for(var i=0;i<=32;i+=2){lower.push(ribbonPoint(i/32,sheetBand-.32,membraneFrames[i],lowAngle));upper.push(ribbonPoint(i/32,sheetBand+.32,membraneFrames[i],highAngle))}
                for(var i=1;i<lower.length;i++)quads.push([lower[i-1],lower[i],upper[i],upper[i-1]])
                ribbonSheets[sheetBand]=quads
            }
            function ribbons(front){
                for(var band=0;band<24;band+=2){
                    var angle=bandAngle(band),upper=angle.cosine<0
                    c.strokeStyle=ribbonSheens[(front ? 2:0)+(upper ? 1:0)]
                    if(band%3===0){
                        c.beginPath();var quads=ribbonSheets[band]
                        for(var face=0;face<quads.length;face++){
                            var polygon=Depth.clip(quads[face],front);if(!polygon.length)continue
                            c.moveTo(polygon[0].x,polygon[0].y);for(var vertex=1;vertex<polygon.length;vertex++)c.lineTo(polygon[vertex].x,polygon[vertex].y);c.closePath()
                        }
                        c.fillStyle=upper ? (front ? 'rgba(196,143,127,.055)':'rgba(133,105,151,.025)'):(front ? 'rgba(91,199,170,.055)':'rgba(55,119,151,.025)');c.fill()
                    }
                    c.lineWidth=band%6===0 ? 1:.6;c.beginPath()
                    var path=ribbonPaths[band/2],previous=null,connected=false
                    for(var step=0;step<path.length;step++){
                        var p=path[step],belongs=(p.z>=0)===front
                        if(previous && ((previous.z>=0)!==(p.z>=0))){
                            var mix=previous.z/(previous.z-p.z),crossX=previous.x+(p.x-previous.x)*mix,crossY=previous.y+(p.y-previous.y)*mix
                            if(connected)c.lineTo(crossX,crossY);else c.moveTo(crossX,crossY)
                            connected=belongs
                        }
                        if(belongs){if(connected)c.lineTo(p.x,p.y);else c.moveTo(p.x,p.y);connected=true}else connected=false
                        previous=p
                    }
                    c.stroke()
                    if(band%3===0){
                        var travel=(phase*.13+band*.063)%1
                        for(var trail=0;trail<5;trail++){
                            var t=travel-trail*.008;if(t<0)continue
                            var v=ribbonPoint(t,band,null,angle);if((v.z>=0)!==front)continue;if(trail===0){c.fillStyle='rgba(162,239,220,.09)';c.beginPath();c.arc(v.x,v.y,4,0,Math.PI*2);c.fill()}c.fillStyle='rgba(159,238,216,'+(.65-trail*.12)+')';c.beginPath();c.arc(v.x,v.y,trail===0 ? 1.5:.65,0,Math.PI*2);c.fill()
                        }
                    }
                }
            }
            // A closed, translucent membrane uses the same boundary as the filaments.
            function membranePath(){
            c.beginPath()
            for(var edge=0;edge<=48;edge++){var v=ribbonPoint(edge/48,11.5,lineFrames[edge]);if(edge===0)c.moveTo(v.x,v.y);else c.lineTo(v.x,v.y)}
            for(var edge=48;edge>=0;edge--){var v=ribbonPoint(edge/48,-.5,lineFrames[edge]);c.lineTo(v.x,v.y)}
            c.closePath()
            }
            membranePath()
            var membrane=c.createLinearGradient(0,h*.08,0,h*.94)
            membrane.addColorStop(0,'rgba(200,133,123,.10)');membrane.addColorStop(.5,'rgba(39,70,102,.035)');membrane.addColorStop(1,'rgba(71,206,173,.10)')
            c.fillStyle=membrane;c.fill()
            var rim=c.createLinearGradient(0,0,0,h);rim.addColorStop(0,'rgba(225,160,143,.50)');rim.addColorStop(.5,'rgba(129,168,202,.13)');rim.addColorStop(1,'rgba(102,236,191,.55)')
            c.strokeStyle=rim;c.globalAlpha=.15;c.lineWidth=5;c.stroke();c.globalAlpha=1;c.lineWidth=1.2;c.stroke()
            ribbons(false)
            function prepareCloud(offset,buffer){
                var sources=field.surfacePoints,output={},spin=phase*(offset ? -.18:.16),cs=Math.cos(spin),sn=Math.sin(spin),flowSin=Math.sin(phase*.61),flowCos=Math.cos(phase*.61),flowBend=Math.sin(phase*.43),iterations=field.quality===2 ? 8:7
                for(var head=0;head<60;head++)buffer.heads[head]=-1
                for(var i=0;i<sources.length;i++){
                    var source=sources[i],nx=source.x*cs+source.z*sn,ny=source.y,nz=-source.x*sn+source.z*cs
                    // Coherent directional shear moves material through the shared surface.
                    nx+=.15*(source.waveSin*flowCos+source.waveCos*flowSin)*(1-ny*ny);ny+=.10*(source.cross*flowCos-source.bend*flowBend)
                    var inverseLength=1/Math.sqrt(nx*nx+ny*ny+nz*nz);nx*=inverseLength;ny*=inverseLength;nz*=inverseLength
                    var layer=source.layer<1 ? source.layer*(.98+.035*(source.bend*flowCos+source.cross*flowSin)*.5):1
                    Surface.project(lobes,offset+i%3,nx,ny,nz,layer,iterations,output,buffer.distance[i]);buffer.distance[i]=output.distance
                    var perspective=1/(1-output.z/(h*3)),light=Math.max(0,Math.min(.98,.23+.55*Math.max(0,-output.nx*.35-output.ny*.4+output.nz*.65)+.12*source.grain))*(source.layer<1 ? .9:1)
                    var depth=Math.max(0,Math.min(1,.5+output.z/(h*1.2)));light=Math.min(.98,light*(.76+.32*depth));buffer.size[i]=Math.max(.6,Math.min(1.6,perspective*(.72+.56*depth)))
                    buffer.x[i]=w*.5+(output.x-w*.5)*perspective;buffer.y[i]=h*.5+(output.y-h*.5)*perspective;buffer.z[i]=output.z;buffer.light[i]=light;buffer.error[i]=output.error;buffer.valid[i]=1
                    var colour=output.cpu>.75 ? 0:output.cpu<.25 ? 2:1,group=((output.nz>=0 ? 3:0)+colour)*10+Math.min(9,Math.floor(light*10))
                    buffer.facing[i]=output.nz>=0 ? 1:0;buffer.colour[i]=colour
                    buffer.next[i]=buffer.heads[group];buffer.heads[group]=i
                }
            }
            function prepareWeave(buffer){
                var edges=field.surfaceWeave,x=buffer.x,y=buffer.y,z=buffer.z,facing=buffer.facing,colours=buffer.colour,light=buffer.light,heads=buffer.weaveHeads,next=buffer.weaveNext
                var maxLength=h*.14,maxLengthSquared=maxLength*maxLength
                for(var group=0;group<6;group++)heads[group]=-1
                // Classify each edge once, then reuse these batches in both depth passes.
                for(var edge=0;edge<edges.length/2;edge++){
                    var a=edges[edge*2],b=edges[edge*2+1]
                    if(facing[a]!==facing[b] || light[a]+light[b]<.55)continue
                    var dx=x[a]-x[b],dy=y[a]-y[b],dz=z[a]-z[b]
                    if(dx*dx+dy*dy+dz*dz>maxLengthSquared)continue
                    var colour=colours[a]===colours[b] ? colours[a]:1,group=facing[a]*3+colour
                    next[edge]=heads[group];heads[group]=edge
                }
            }
            function paintWeave(buffer,front){if(buffer===field.gpuBuffer && !field.gpuKnown)return;
                var edges=field.surfaceWeave,x=buffer.x,y=buffer.y,heads=buffer.weaveHeads,next=buffer.weaveNext
                var inks=front ? ['rgba(104,224,241,.16)','rgba(170,171,227,.14)','rgba(226,111,203,.16)']:['rgba(104,224,241,.035)','rgba(170,171,227,.03)','rgba(226,111,203,.035)']
                c.lineWidth=front ? .55:.4
                for(var colour=0;colour<3;colour++){
                    c.strokeStyle=inks[colour];c.beginPath()
                    for(var edge=heads[(front ? 3:0)+colour];edge>=0;edge=next[edge]){
                        var a=edges[edge*2],b=edges[edge*2+1]
                        c.moveTo(x[a],y[a]);c.lineTo(x[b],y[b])
                    }
                    c.stroke()
                }
            }
            function paintParticles(buffer,front){if(buffer===field.gpuBuffer && !field.gpuKnown)return;
                paintWeave(buffer,front)
                var sources=field.surfacePoints,palettes=[field.cyanPalette,field.seamPalette,field.magentaPalette]
                for(var colour=0;colour<3;colour++)for(var bucket=0;bucket<10;bucket++){
                    c.fillStyle=palettes[colour][Math.min(63,Math.round((bucket+.5)/10*63))];c.globalAlpha=front ? 1:.30;c.beginPath()
                    for(var i=buffer.heads[((front ? 3:0)+colour)*10+bucket];i>=0;i=buffer.next[i]){
                        var source=sources[i],size=buffer.size[i],radius=((front ? 1.6:.9)+source.grain*.7)*size,px=buffer.x[i],py=buffer.y[i]
                        c.rect(px,py,radius,radius)
                        if(front){c.rect(px+source.grainX*2.5*size,py+source.grainY*2.5*size,.8*size,.8*size);c.rect(px-source.grainY*2*size,py+source.grainX*2*size,.7*size,.7*size)}
                    }
                    c.fill()
                }
                c.globalAlpha=1
                if(front){c.fillStyle='rgba(226,246,255,.65)';c.beginPath();for(var i=0;i<sources.length;i++)if(sources[i].grain>.96 && buffer.light[i]>.65)c.rect(buffer.x[i],buffer.y[i],2.2,2.2);c.fill()}
            }
            if(field.profileEnabled){profile.setupMs+=Date.now()-profileMark;profileMark=Date.now()}
            prepareCloud(0,field.cpuBuffer);prepareCloud(3,field.gpuBuffer)
            if(field.profileEnabled){profile.geometryMs+=Date.now()-profileMark;profileMark=Date.now()}
            prepareWeave(field.cpuBuffer);prepareWeave(field.gpuBuffer)
            if(field.profileEnabled){profile.weaveMs+=Date.now()-profileMark;profileMark=Date.now()}
            // A shallow camera aspect keeps the moving volume within the reference-like lens.
            c.save();c.translate(0,h*.5);c.scale(1,.84);c.translate(0,-h*.5)
            paintParticles(field.cpuBuffer,false);paintParticles(field.gpuBuffer,false)
            // Dark body between back and front samples supplies actual occlusion and thickness.
            for(var l=0;l<lobes.length;l++){
                if(l>=3 && !field.gpuKnown)continue
                var item=lobes[l],perspective=1/(1-item.z/(h*3)),cx=w*.5+(item.x-w*.5)*perspective,cy=h*.5+(item.y-h*.5)*perspective,radius=item.r*1.25*perspective,magenta=l>=3
                var body=c.createRadialGradient(cx-radius*.15,cy-radius*.18,0,cx,cy,radius)
                body.addColorStop(0,magenta ? 'rgba(34,12,43,.68)':'rgba(7,34,48,.68)');body.addColorStop(.6,magenta ? 'rgba(54,19,65,.51)':'rgba(12,57,74,.51)');body.addColorStop(.88,magenta ? 'rgba(123,55,132,.24)':'rgba(49,146,171,.24)');body.addColorStop(1,'rgba(0,0,0,0)')
                c.fillStyle=body;c.fillRect(cx-radius,cy-radius,radius*2,radius*2)
            }
            paintParticles(field.cpuBuffer,true);paintParticles(field.gpuBuffer,true)
            c.restore()
            if(field.profileEnabled){profile.particlesMs+=Date.now()-profileMark;profileMark=Date.now()}
            ribbons(true)
            for(var node=0;node<2;node++){
                var nx=w*(node ? .83:.17),ny=h*.52,glow=c.createRadialGradient(nx,ny,0,nx,ny,9)
                glow.addColorStop(0,'rgba(229,239,176,.7)');glow.addColorStop(1,'rgba(180,233,194,0)');c.fillStyle=glow;c.fillRect(nx-9,ny-9,18,18);c.fillStyle='#dcebc0';c.beginPath();c.arc(nx,ny,1.8,0,Math.PI*2);c.fill()
            }
            if(field.selectedResource){
                var selectedGpu=field.selectedResource==='gpu',sx=centres[selectedGpu ? 1:0].x,sy=h*.5+(centres[selectedGpu ? 1:0].y-h*.5)*.84
                c.strokeStyle=selectedGpu ? 'rgba(201,137,201,.65)':'rgba(99,234,219,.65)';c.setLineDash([3,6]);c.beginPath();c.ellipse(sx-w*.16,sy-h*.39,w*.32,h*.78);c.stroke();c.setLineDash([])
            }
            if(field.height>330)for(var side=0;side<2;side++)for(var n=0;n<6;n++){
                var sx=side ? w-110:110,sy=h*(.07+n*.17),ex=side ? w*.83:w*.17,ey=h*.52
                for(var filament=0;filament<5;filament++){
                    c.strokeStyle=n%2 ? 'rgba(200,138,197,.17)':'rgba(95,217,206,.18)';c.lineWidth=.5;c.beginPath();c.moveTo(sx,sy+filament*2);c.bezierCurveTo(w*(side ? .92:.08),sy,w*(side ? .89:.11),ey+(filament-2)*7,ex,ey);c.stroke()
                }
                var t=(phase*.27+n*.17)%1,q=1-t,px=q*q*q*sx+3*q*q*t*w*(side ? .92:.08)+3*q*t*t*w*(side ? .89:.11)+t*t*t*ex,py=q*q*q*sy+3*q*q*t*sy+3*q*t*t*ey+t*t*t*ey
                c.fillStyle=n%2 ? '#c989c9':'#7ceadd';c.fillRect(px-1,py-1,2,2)
            }

            if(field.profileEnabled){profile.finishMs+=Date.now()-profileMark;profile.frames++}
        }
    }
    MouseArea {
        id:hit;objectName:'atlasFieldHit';x:mesh.x;y:mesh.y;width:mesh.width;height:mesh.height;hoverEnabled:true
        property string hoveredResource:''
        function resourceAt(px,py){
            var cx=field.cpuCentre.x,cy=height*.5+(field.cpuCentre.y-height*.5)*.84,gx=field.gpuCentre.x,gy=height*.5+(field.gpuCentre.y-height*.5)*.84
            var cpuDistance=Math.pow((px-cx)/(width*.16),2)+Math.pow((py-cy)/(height*.36),2)
            var gpuDistance=Math.pow((px-gx)/(width*.14),2)+Math.pow((py-gy)/(height*.34),2)
            return gpuDistance<=1 && gpuDistance<cpuDistance ? 'gpu':cpuDistance<=1 ? 'cpu':gpuDistance<=1 ? 'gpu':''
        }

        cursorShape:hoveredResource ? Qt.PointingHandCursor:Qt.ArrowCursor
        onPositionChanged:function(mouse){hoveredResource=resourceAt(mouse.x,mouse.y)}
        onExited:hoveredResource=''
        onClicked:function(mouse){var resource=resourceAt(mouse.x,mouse.y);if(resource){field.selectedResource=resource;inspector.open()}}
        ToolTip {
            id:resourceTip
            visible:hit.containsMouse && hit.hoveredResource!=='' && !inspector.visible;delay:350
            text:hit.hoveredResource==='gpu' ? 'Inspect GPU · utilization, temperature, memory and history':'Inspect CPU · machine capacity, threads and history'
            contentItem:Text { text:resourceTip.text;color:field.tokens.text;font.pixelSize:11 }
            background:Rectangle { color:'#142331';border.color:field.tokens.line;radius:3 }
        }
    }
    Popup {
        id:inspector;objectName:'atlasResourceInspector';x:(field.width-width)/2;y:Math.max(16,(field.height-height)/2);width:Math.min(440,field.width-32);height:320;padding:16;focus:true;closePolicy:Popup.CloseOnEscape | Popup.CloseOnPressOutside
        background:Rectangle { color:'#101d2a';border.color:field.selectedResource==='gpu' ? field.tokens.secondary:field.tokens.accent;radius:4 }
        contentItem:ColumnLayout { property var atlasMotion:field.atlasMotion;spacing:10
            Text { objectName:'atlasResourceTitle';textFormat:Text.PlainText;Layout.fillWidth:true;text:field.selectedResource==='gpu' ? 'GPU / '+(field.snapshot.gpu ? field.snapshot.gpu.name:'Unavailable'):'CPU / TOTAL MACHINE';color:field.tokens.text;wrapMode:Text.WordWrap;font.pixelSize:15;font.family:'monospace' }
            Text { Layout.fillWidth:true;color:field.tokens.muted;font.pixelSize:12;wrapMode:Text.WordWrap
                text:field.selectedResource==='gpu' ? 'Utilization '+field.percent(field.snapshot.gpu ? field.snapshot.gpu.util:null)+'  ·  VRAM '+(field.snapshot.gpu && typeof field.snapshot.gpu.used==='number' ? field.snapshot.gpu.used+' / '+field.snapshot.gpu.total+' GiB':'—')+'\nTemperature '+monitor.formatTemperature(field.snapshot.gpu ? field.snapshot.gpu.temperature:null,field.snapshot.temperatureUnit)+'  ·  Power '+(field.snapshot.gpu && typeof field.snapshot.gpu.power==='number' ? field.snapshot.gpu.power+' W':'—'):'Utilization '+field.percent(field.snapshot.cpu)+'  ·  '+(field.snapshot.cores || []).length+' logical threads\nCPU percentages use total machine capacity.'
            }
            SignalTrace { timeLabels:field.snapshot.sampleLabels || [];linkedCursor:field.linkedCursor; id:detailTrace;cursor:field.snapshot.held || field.snapshot.replaying ? field.snapshot.position:-1;objectName:'atlasResourceHistory';Layout.fillWidth:true;Layout.fillHeight:true;values:field.selectedResource==='gpu' ? (field.snapshot.gpuHistory || []):(field.snapshot.cpuHistory || []);times:field.snapshot.sampleTimes || [];tokens:field.tokens;tint:field.selectedResource==='gpu' ? field.tokens.secondary:field.tokens.accent;showAxis:true;axisWidth:48;unit:'%';ceiling:100;fillArea:true
                MouseArea { anchors.fill:parent;hoverEnabled:true;cursorShape:Qt.PointingHandCursor;onPositionChanged:function(mouse){detailTrace.publishHover(mouse.x)};onExited:detailTrace.releaseHover();onClicked:function(mouse){var i=detailTrace.nearestIndex(mouse.x);if(i>=0)monitor.inspect(i)} }
            }
            RowLayout { Layout.fillWidth:true
                FieldButton { objectName:'atlasInspectTimeline';text:'Open timeline';onClicked:{inspector.close();field.inspectHistory()} }
                Item { Layout.fillWidth:true }
                FieldButton { objectName:'atlasCloseInspector';text:'Close';onClicked:inspector.close() }
            }
        }
    }
    Column {
        visible:field.height>330
        x:14;y:52;spacing:Math.max(3,(mesh.height-180)/5)
        Repeater { model:[['CPU',field.percent(field.snapshot.cpu)],['RAM',field.percent(field.snapshot.memory)],['ROOT USED',field.percent(field.snapshot.disk)],['CPU THREADS',String((field.snapshot.cores || []).length)],['ALL RX',field.rate(field.snapshot.rx)],['ALL TX',field.rate(field.snapshot.tx)]]
            Rectangle { required property var modelData;width:104;height:30;color:'#0a1721';border.color:field.tokens.line
                Text { x:7;y:3;text:parent.modelData[0];color:field.tokens.muted;font.pixelSize:7;font.family:'monospace';font.letterSpacing:.6 }
                Text { x:7;y:14;text:parent.modelData[1];color:field.tokens.accent;font.pixelSize:10;font.family:'monospace' }
                Rectangle { anchors.right:parent.right;anchors.rightMargin:6;y:6;width:3;height:3;color:field.tokens.accent;opacity:parent.modelData[1]==='—' ? .2:.8 }
            }
        }
    }
    Column {
        visible:field.height>330
        anchors.right:parent.right;anchors.rightMargin:14;y:52;spacing:Math.max(3,(mesh.height-180)/5)
        Repeater { model:[['GPU',field.percent(field.snapshot.gpu ? field.snapshot.gpu.util:null)],['VRAM',field.snapshot.gpu && typeof field.snapshot.gpu.used==='number' ? field.snapshot.gpu.used+' GiB':'—'],['GPU THERMAL',monitor.formatTemperature(field.snapshot.gpu ? field.snapshot.gpu.temperature:null,field.snapshot.temperatureUnit)],['GPU POWER',field.snapshot.gpu && typeof field.snapshot.gpu.power==='number' ? field.snapshot.gpu.power+' W':'—'],['GPU FAN',field.percent(field.snapshot.gpu ? field.snapshot.gpu.fan:null)],['GPU LIMIT',field.snapshot.gpu && typeof field.snapshot.gpu.powerLimit==='number' ? field.snapshot.gpu.powerLimit+' W':'—']]
            Rectangle { required property var modelData;width:104;height:30;color:'#0a1721';border.color:field.tokens.line
                Text { x:7;y:3;text:parent.modelData[0];color:field.tokens.muted;font.pixelSize:7;font.family:'monospace';font.letterSpacing:.6 }
                Text { x:7;y:14;text:parent.modelData[1];color:field.tokens.secondary;font.pixelSize:10;font.family:'monospace' }
                Rectangle { anchors.right:parent.right;anchors.rightMargin:6;y:6;width:3;height:3;color:field.tokens.secondary;opacity:parent.modelData[1]==='—' ? .2:.8 }
            }
        }
    }
    Row { anchors.right:parent.right;anchors.rightMargin:14;y:5;spacing:8
        FieldButton { id:cpuInspect;objectName:'atlasCpuInspect';text:'CPU / Inspect';onClicked:{field.selectedResource='cpu';inspector.open()} }
        FieldButton { id:gpuInspect;objectName:'atlasGpuInspect';text:'GPU / Inspect';onClicked:{field.selectedResource='gpu';inspector.open()} }
    }
    Text { x:16;anchors.bottom:parent.bottom;anchors.bottomMargin:12;width:parent.width-200;wrapMode:Text.WordWrap;text:'SCHEMATIC · load shapes clouds; animated paths are decorative';color:field.tokens.muted;font.pixelSize:9;font.family:'monospace' }
}
