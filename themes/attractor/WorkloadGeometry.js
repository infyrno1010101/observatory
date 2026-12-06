.pragma library
// A fixed identity lane. Motion changes its light, never its position or hit target.
function point(t,lane,count,seed,w,h) {
    var pi=Math.PI,s=Math.sin(pi*t),f=(lane+.5)/Math.max(1,count)
    var lens=.32*s*s
    var y=.08+.84*(f+(.5-f)*lens)
    y+=.14*Math.sin(2*pi*t)*s + .06/Math.max(1,count)*Math.sin(2*pi*t+seed*2*pi)*s
    return {x:w*(.015+.97*t),y:h*y}
}
function halfWidth(heat) { return 1.6+7*heat }
function nearest(x,y,slots,start,count,w,h) {
    var t=Math.max(0,Math.min(1,(x/Math.max(1,w)-.015)/.97)),best=-1,distance=1e9
    for(var i=0;i<count;i++) {
        var row=slots[start+i];if(!row || !row.occupied)continue
        var p=point(t,i,count,row.seed,w,h),d=Math.hypot(p.x-x,p.y-y)
        if(d<=Math.max(10,halfWidth(row.heat)+4) && d<distance){distance=d;best=start+i}
    }
    return best
}
