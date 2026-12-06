.pragma library
function radius(w,h) { return Math.min(w,h)*.24 }
function angle(lane,count) { return -Math.PI/2+2*Math.PI*(lane+.5)/count }
function tag(lane,count,w,h) {
    var a=angle(lane,count),r=radius(w,h)*1.65
    return {x:w/2+Math.cos(a)*r,y:h/2+Math.sin(a)*r}
}
function pick(x,y,slots,start,count,w,h) {
    var dx=x-w/2,dy=y-h/2,r=Math.hypot(dx,dy),ring=radius(w,h)*1.30
    var a=Math.atan2(dy,dx),best=-1,distance=1e9
    for(var i=0;i<count;i++) {
        var row=slots[start+i];if(!row || !row.occupied)continue
        var delta=Math.atan2(Math.sin(a-angle(i,count)),Math.cos(a-angle(i,count)))
        var radial=Math.abs(r-ring)
        if(radial<=Math.max(12,3+5*row.heat) && Math.abs(delta)<=Math.PI/count*.74 && Math.abs(delta)<distance){best=start+i;distance=Math.abs(delta)}
    }
    return best
}
