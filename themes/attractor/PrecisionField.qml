import QtQuick
import QtQuick.Controls
import "Projection.js" as Projection

Item {
    id:chamber
    required property var view
                        Canvas {
                            id:grid;anchors.fill:parent
                            property bool flatView:view.flat
                            property bool scaleDetail:view.detail
                            property real rangeMax:view.plane.xMax
                            onFlatViewChanged:requestPaint()
                            onScaleDetailChanged:requestPaint()
                            onRangeMaxChanged:requestPaint()
                            onWidthChanged:requestPaint()
                            onHeightChanged:requestPaint()
                            onPaint: {
                                var c=getContext("2d");c.reset();c.font="11px monospace"
                                function p(x,y,t){return Projection.point({nx:x,ny:y,t:t},view.flat,view.detail)}
                                function line(a,b){c.beginPath();c.moveTo(a.x*width,a.y*height);c.lineTo(b.x*width,b.y*height);c.stroke()}
                                c.strokeStyle="#1b2933";c.lineWidth=1
                                for(var i=0;i<=4;i++){line(p(i/4,0,1),p(i/4,1,1));line(p(0,i/4,1),p(1,i/4,1))}
                                c.fillStyle="#8fa2ae"
                                for(var j=0;j<=4;j++) {
                                    var q=p(j/4,0,1);c.fillText((view.plane.xMax*j/4).toFixed(view.plane.xMax<10 ? 1 : 0),q.x*width-4,q.y*height+18)
                                    q=p(0,j/4,1);c.fillText((25*j)+"",q.x*width-29,q.y*height+4)
                                }
                            }
                        }
                        Image { id:texture;source:"image://portrait/"+view.portraitData.revision;visible:false;smooth:false;cache:false }
                        Loader { anchors.fill:parent;sourceComponent:view.gpuField ? gpuPath : staticPath }
                        Component {
                            id:gpuPath
                            ShaderEffect {
                                objectName:"attractorShader"
                                property variant source:texture
                                property real phase:view.phase%Math.PI
                                property vector2d fieldSize:Qt.vector2d(width,height)
                                property real plane:view.channel
                                property real count:view.portraitData.count
                                property real flatView:view.flat ? 1 : 0
                                property real detail:view.detail ? 1 : 0
                                property color tint:view.tint
                                mesh:GridMesh { resolution:Qt.size(119,2) }
                                vertexShader:"path.vert.qsb";fragmentShader:"path.frag.qsb"
                                onStatusChanged:if(status===ShaderEffect.Error)view.shaderFailed=true
                            }
                        }
                        Component {
                            id:staticPath
                            Canvas {
                                property var path:view.points
                                property bool flatView:view.flat
                                property bool scaleDetail:view.detail
                                onPathChanged:requestPaint()
                                onFlatViewChanged:requestPaint()
                                onScaleDetailChanged:requestPaint()
                                onWidthChanged:requestPaint()
                                onHeightChanged:requestPaint()
                                onPaint:{
                                    var c=getContext("2d");c.reset();c.strokeStyle=view.tint;c.lineWidth=1.5;c.beginPath()
                                    for(var i=0;i<path.length;i++){var p=path[i];if(!p.valid)continue;var q=view.xy(p);if(p.connected)c.lineTo(q.x*width,q.y*height);else c.moveTo(q.x*width,q.y*height)}c.stroke()
                                }
                            }
                        }
                        Canvas {
                            id:isolatedPoints
                            anchors.fill:parent
                            property var path:view.points
                            property bool flatView:view.flat
                            property bool scaleDetail:view.detail
                            onPathChanged:requestPaint()
                            onFlatViewChanged:requestPaint()
                            onScaleDetailChanged:requestPaint()
                            onWidthChanged:requestPaint()
                            onHeightChanged:requestPaint()
                            onPaint: {
                                var c=getContext("2d");c.reset();c.fillStyle=view.tint
                                for(var i=0;i<path.length;i++) {
                                    var p=path[i]
                                    if(!p.valid || p.connected || (i+1<path.length && path[i+1].connected))continue
                                    var q=view.xy(p);c.beginPath();c.arc(q.x*width,q.y*height,1.5,0,Math.PI*2);c.fill()
                                }
                            }
                        }
                        Rectangle {
                            objectName:"selectedPhasePoint"
                            visible:view.selected.valid
                            x:view.xy(view.selected).x*chamber.width-5
                            y:view.xy(view.selected).y*chamber.height-5
                            width:10;height:10;radius:5;color:view.ink;border.width:2;border.color:view.tint
                            Rectangle { anchors.centerIn:parent;width:22;height:22;radius:11;color:"transparent";border.color:view.tint;opacity:.35 }
                        }
                        MouseArea {
                            anchors.fill:parent
                            hoverEnabled:true
                            property int nearest:-1
                            function find(x,y){var best=-1,d=64;for(var i=0;i<view.points.length;i++){var p=view.points[i];if(!p.valid)continue;var q=view.xy(p);var dx=q.x*width-x,dy=q.y*height-y,dd=dx*dx+dy*dy;if(dd<=d){d=dd;best=i}}return best}
                            onPositionChanged:mouse=>nearest=find(mouse.x,mouse.y)
                            onExited:nearest=-1
                            onClicked:mouse=>{var i=find(mouse.x,mouse.y);if(i>=0)monitor.inspect(i)}
                            ToolTip.visible:containsMouse && nearest>=0
                            ToolTip.text:nearest>=0 ? "Sample "+(nearest+1)+" / "+(view.s.sampleLabels||[])[nearest]+" · click to inspect" : ""
                        }
                        Text { color:view.muted;font.family:"monospace"; x:4;y:0;text:"Y / "+view.plane.yLabel.toUpperCase()+" %";font.pixelSize:11 }

}
