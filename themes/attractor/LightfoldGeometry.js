.pragma library
// Static software counterpart of lightfold.vert. No animation timer calls this.
function point(t,v,w,h,phase,memory,known) {
    var tau=Math.PI*2,u=(t-.5)*tau*.94,drift=phase*.12
    var x=1.05*Math.sin(u),y=.58*Math.sin(2*u),z=.42*Math.cos(u)
    var dx=1.05*Math.cos(u),dy=1.16*Math.cos(2*u),length=Math.hypot(dx,dy)
    var twist=1.38*u+.12*Math.sin(drift),envelope=1+(known ? (memory-.5)*.24 : 0)
    function smooth(a,b,x){var q=Math.max(0,Math.min(1,(x-a)/(b-a)));return q*q*(3-2*q)}
    envelope*=.10+.90*smooth(0,.13,t)*(1-smooth(.87,1,t))
    x+=-dy/length*Math.cos(twist)*v*.24*envelope
    y+=dx/length*Math.cos(twist)*v*.24*envelope+.035*Math.sin(3*u+drift)*Math.sin(tau*t)
    z+=Math.sin(twist)*v*.24*envelope
    var yaw=.54+.11*Math.sin(phase*.09),roll=-.29
    var lateral=x*Math.cos(yaw)+z*Math.sin(yaw),depth=z*Math.cos(yaw)-x*Math.sin(yaw),vertical=y+.15*depth
    var scale=Math.min(w*.44,h*.40)/(1-.16*depth)
    return {x:w*.5+scale*(lateral*Math.cos(roll)-vertical*Math.sin(roll)),y:h*.50+scale*(lateral*Math.sin(roll)+vertical*Math.cos(roll)),depth:depth}
}
