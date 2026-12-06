.pragma library
var period=240
function effective(row,time,pin) {
    if(row.slot===pin.x)return pin.y
    if(row.slot===pin.z)return pin.w
    return time+row.phaseOffset
}
function point(row,time,copy,w,h,pin,copies) {
    var clock=effective(row,time,pin),age=((clock/period+row.seed)%1+1)%1,fade=2/period
    var alpha=copy ? (age<fade ? 1-smooth(age/fade) : 0) : (age<fade ? smooth(age/fade) : 1)
    if(copies && row.slot===pin.x)alpha=copy===copies.x ? 1 : 0
    else if(copies && row.slot===pin.z)alpha=copy===copies.y ? 1 : 0
    var t=copy ? 1 : 1-Math.pow(1-age,1.15)
    var a=row.angle*2*Math.PI+clock*2*Math.PI/120
    var x=Math.cos(a),y=Math.sin(a)*.7,len=Math.hypot(x,y)
    var shadow=Math.min(w,h)*.24,outer=Math.min(w*.43,h*.42/.7)
    return {x:w/2+x*(outer*(1-t)+shadow*1.015/len*t),y:h/2+y*(outer*(1-t)+shadow*1.015/len*t),alpha:alpha}
}
function smooth(t) { t=Math.max(0,Math.min(1,t));return t*t*(3-2*t) }
function pick(x,y,rows,time,w,h,pin,copies) {
    var shadow=Math.min(w,h)*.24
    if(Math.hypot(x-w/2,y-h/2)<shadow)return null
    var best=null,distance=1e9
    for(var i=0;i<rows.length;i++){
        var row=rows[i];if(!row.occupied)continue
        for(var j=0;j<2;j++){
            var p=point(row,time,j,w,h,pin,copies),d=Math.hypot(x-p.x,y-p.y)
            if(p.alpha>.08 && d<=Math.max(10,row.radius+3) && d<distance){best={slot:i,x:p.x,y:p.y,copy:j};distance=d}
        }
    }return best
}
