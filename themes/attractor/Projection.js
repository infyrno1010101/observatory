.pragma library
function point(p, flat, detail) {
    var x = detail ? Math.sqrt(p.nx) : p.nx
    var y = detail ? Math.sqrt(p.ny) : p.ny
    var z = 1-p.t
    return flat ? {x:.10+.82*x,y:.90-.80*y} : {x:.10+.55*x+.30*z,y:.90-.60*y-.30*z}
}
