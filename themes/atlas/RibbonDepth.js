.pragma library
// Clip a small surface polygon to camera z=0. Coplanar faces belong to front.
function clip(points,front){
    var count=0
    for(var i=0;i<points.length;i++)if((points[i].z>=0)===front)count++
    if(count===0)return []
    if(count===points.length)return points
    var result=[],previous=points[points.length-1],was=(previous.z>=0)===front
    for(var i=0;i<points.length;i++){
        var current=points[i],inside=(current.z>=0)===front
        if(inside!==was){var t=previous.z/(previous.z-current.z);result.push({x:previous.x+(current.x-previous.x)*t,y:previous.y+(current.y-previous.y)*t,z:0})}
        if(inside)result.push(current)
        previous=current;was=inside
    }
    return result
}
