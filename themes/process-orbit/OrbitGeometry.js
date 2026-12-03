var tau = 2 * Math.PI

function makeGeometry(strands, spokes) {
    var points = []
    var steps = 34
    var seed = 1811
    function random() {
        seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0
        return seed / 4294967296
    }
    function point(u, v, tube, extension) {
        var radial = .72 + tube * Math.cos(v) + extension
        points.push(radial * Math.cos(u), radial * Math.sin(u), tube * Math.sin(v),
                    Math.cos(u), Math.sin(u))
    }
    for (var i = 0; i < strands; ++i) {
        var start = random() * tau
        var twist = (random() - .5) * 19
        var offset = random() * tau
        var tube = .12 + random() * .23
        var length = 2 + random() * 4.2
        for (var j = 0; j <= steps; ++j) {
            var t = j / steps
            point(start + length * t, offset + twist * t + .32 * Math.sin(t * tau + offset), tube, 0)
        }
    }
    var rims = []
    for (var k = 0; k < spokes; ++k) {
        var u = k * tau / spokes + (random() - .5) * .026
        var v = (random() - .5) * 1.7
        var index = points.length / 5
        var thickness = .23 + random() * .07
        point(u, v, thickness, 0)
        point(u, v, thickness, .012 + .26 * Math.pow(random(), 3))
        point(u, .14, .292, 0)
        rims.push(u, index)
    }
    var count = points.length / 5
    return {
        points: new Float32Array(points), strands: strands, stride: (steps + 1) * 3, rims: rims,
        projected: new Float32Array(count * 3),
        rimBands: new Uint8Array(spokes), rimDots: new Float32Array(spokes)
    }
}

function camera(phase, width, height) {
    var yaw = .77 + .18 * Math.sin(phase * .56)
    var roll = -.27 + .18 * Math.sin(phase * .43 + 1)
    return {
        cy: Math.cos(yaw), sy: Math.sin(yaw), cr: Math.cos(roll), sr: Math.sin(roll),
        size: Math.min(width * .45, height * .455),
        x: width * .50, y: height * .51
    }
}

function project(view, x, y, z, out, index) {
    var lateral = x * view.cy + z * view.sy
    var depth = z * view.cy - x * view.sy
    var scale = view.size / (1 - .27 * depth)
    out[index] = view.x + scale * (1.28 * lateral * view.cr - y * view.sr)
    out[index + 1] = view.y + scale * (lateral * view.sr + y * view.cr)
    out[index + 2] = depth
}

function projectGeometry(view, mesh, phase) {
    var points = mesh.points
    var c = Math.cos(phase * .49)
    var s = Math.sin(phase * .49)
    for (var i = 0, j = 0; i < points.length; i += 5, j += 3) {
        var x = points[i] * c - points[i + 1] * s
        var y = points[i] * s + points[i + 1] * c
        var shift = .10 * (points[i + 3] * c + points[i + 4] * s) + .045 * y * x
        project(view, x, y, points[i + 2] + shift, mesh.projected, j)
    }
}

function marker(view, phase, rank, pid) {
    var angle = 1.62 + rank * 1.72 + phase * .49 + (pid % 83) * .002
    var out = [0, 0, 0]
    project(view, .99 * Math.cos(angle), .99 * Math.sin(angle), .04, out, 0)
    return Qt.point(out[0], out[1])
}

function angularLight(angle, center, sharpness) {
    return Math.pow(Math.max(0, Math.cos(angle - center)), sharpness)
}

function draw(ctx, mesh, view, phase, cpu) {
    projectGeometry(view, mesh, phase)
    var points = mesh.projected
    // Keep adjacent segments in one path so the rasterizer can join them.
    var shades = ['rgba(135,170,209,.22)', 'rgba(163,199,233,.34)',
                  'rgba(207,230,252,.49)', 'rgba(225,240,255,.64)']
    var stride = mesh.stride
    ctx.lineWidth = .68
    for (var band = 0; band < shades.length; ++band) {
        ctx.strokeStyle = shades[band]
        ctx.beginPath()
        for (var strand = 0; strand < mesh.strands; ++strand) {
            var start = strand * stride
            var end = start + stride - 3
            var connected = false
            for (var p = start; p < end; p += 3) {
                var depth = points[p + 2] + points[p + 5]
                var depthBand = depth < -.9 ? 0 : depth < 0 ? 1 : depth < .8 ? 2 : 3
                if (depthBand !== band) {
                    connected = false
                    continue
                }
                if (!connected)
                    ctx.moveTo(points[p], points[p + 1])
                ctx.lineTo(points[p + 3], points[p + 4])
                connected = true
            }
        }
        ctx.stroke()
    }

    var cyan = phase * .82 + .8
    var amber = -phase * .63 + 3.9
    var white = phase * .32 + 2.1
    var load = typeof cpu === 'number' ? Math.max(0, Math.min(1, cpu / 100)) : 0
    var rimCount = mesh.rims.length / 2
    for (var j = 0; j < rimCount; ++j) {
        var angle = mesh.rims[j * 2]
        var p = mesh.rims[j * 2 + 1] * 3
        var cold = angularLight(angle, cyan, 10)
        var warm = angularLight(angle, amber, 8)
        var beam = angularLight(angle, white, 13)
        var near = Math.max(0, points[p + 2])
        var light = Math.max(cold, warm, beam)
        var tint = warm > .32 && warm > cold ? 2 : cold > .28 ? 1 : 0
        var intensity = .20 + .32 * near + .46 * light + (tint === 1 ? load * .23 * cold : 0)
        mesh.rimBands[j] = tint * 4 + Math.min(3, Math.floor(intensity * 5))
        mesh.rimDots[j] = .64 + near * 1.15 + light * .93
    }
    var tints = ['209,231,255', '106,245,238', '255,202,111']
    for (var group = 0; group < 12; ++group) {
        var rgb = tints[Math.floor(group / 4)]
        var opacity = .25 + (group % 4) * .23
        ctx.fillStyle = 'rgba(' + rgb + ',' + opacity + ')'
        ctx.strokeStyle = 'rgba(' + rgb + ',' + opacity * .54 + ')'
        ctx.beginPath()
        for (var index = 0; index < rimCount; ++index) {
            if (mesh.rimBands[index] !== group)
                continue
            var point = mesh.rims[index * 2 + 1] * 3
            var dot = mesh.rimDots[index]
            ctx.moveTo(points[point], points[point + 1])
            ctx.lineTo(points[point + 3], points[point + 4])
            ctx.fillRect(points[point + 3], points[point + 4], dot, dot)
            if (group % 4 >= 2)
                ctx.fillRect(points[point], points[point + 1], dot, dot)
        }
        ctx.stroke()
    }
    var centers = [cyan, amber, white]
    var colors = ['#6be5dc', '#ffcb78', '#d8efff']
    for (var color = 0; color < centers.length; ++color) {
        ctx.strokeStyle = colors[color]
        for (var feather = 0; feather < 2; ++feather) {
            ctx.lineWidth = feather ? 1.4 : 9
            ctx.globalAlpha = feather ? .69 + (color === 0 ? .24 * load : 0) : .20
            ctx.beginPath()
            for (var dotIndex = 0; dotIndex < rimCount; ++dotIndex) {
                var rim = dotIndex * 2
                if (angularLight(mesh.rims[rim], centers[color], 10) < .41)
                    continue
                var from = (mesh.rims[rim + 1] + 2) * 3
                var to = (mesh.rims[((dotIndex + 1) % rimCount) * 2 + 1] + 2) * 3
                ctx.moveTo(points[from], points[from + 1])
                ctx.lineTo(points[to], points[to + 1])
            }
            ctx.stroke()
        }
    }
    ctx.globalAlpha = 1
}
