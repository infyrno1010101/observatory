#version 440

layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec2 lineUV;
layout(location = 1) out vec4 lineTint;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float phase;
    float load;
    vec2 fieldSize;
    vec4 geometrySpec;
    vec4 familyLoads;
    vec4 familyAngles;
} ub;

const float tau = 6.28318530718;

float hash(float value) {
    return fract(sin(value * 127.1 + 311.7) * 43758.5453);
}

vec3 torus(float u, float v, float tube, float extension) {
    float angle = u + ub.phase * .49;
    float fold = 2. * angle - ub.phase * .61;
    float crossSection = v + .85 * sin(fold) + .35 * cos(angle + ub.phase * .44);
    float thickness = tube * (1. + .22 * sin(fold + .9));
    float radius = .70 + .038 * cos(fold) + thickness * cos(crossSection) + extension;
    vec2 xy = radius * vec2(cos(angle), sin(angle));
    return vec3(xy, thickness * sin(crossSection) +
                .15 * cos(angle + .28 * sin(ub.phase * .47)) + .09 * sin(fold));
}

vec3 project(vec3 p) {
    float yaw = .77 + .18 * sin(ub.phase * .56);
    float roll = -.27 + .18 * sin(ub.phase * .43 + 1.);
    float lateral = p.x * cos(yaw) + p.z * sin(yaw);
    float depth = p.z * cos(yaw) - p.x * sin(yaw);
    float scale = min(ub.fieldSize.x * .45, ub.fieldSize.y * .455) / (1. - .27 * depth);
    vec2 screen = ub.fieldSize * vec2(.50, .51) + scale *
        vec2(1.28 * lateral * cos(roll) - p.y * sin(roll), lateral * sin(roll) + p.y * cos(roll));
    return vec3(screen, depth);
}

float sweep(float angle, float center, float sharpness) {
    return pow(max(0., cos(angle - center)), sharpness);
}

vec3 highlights(float u) {
    return vec3(sweep(u, ub.phase * .91 + .8, 5.),
                sweep(u, -ub.phase * .72 + 3.9, 5.5),
                sweep(u, ub.phase * .46 + 2.1, 10.));
}

float familyLight(float u) {
    float value=0.;
    for(int i=0;i<3;i++) value+=sqrt(clamp(ub.familyLoads[i],0.,1.))*sweep(u,ub.familyAngles[i],22.);
    return min(1.,value);
}

vec3 lightTint(vec3 light) {
    vec3 tint = mix(vec3(.64, .80, 1.), vec3(.39, 1., .94), light.x);
    return mix(mix(tint, vec3(1., .73, .30), light.y), vec3(.9, .96, 1.), light.z);
}

void main() {
    float row = round(qt_MultiTexCoord0.y * (2. * ub.geometrySpec.w - 1.));
    float segment = floor(row * .5);
    float endpoint = mod(row, 2.);
    float threadCount = ub.geometrySpec.x * ub.geometrySpec.y;
    vec3 a;
    vec3 b;
    vec3 tint;
    float strength;
    float halfWidth;
    if (segment < threadCount) {
        float strand = floor(segment / ub.geometrySpec.y);
        float seed = strand * 7.;
        float t = mod(segment, ub.geometrySpec.y) / ub.geometrySpec.y;
        float next = t + 1. / ub.geometrySpec.y;
        float start = hash(seed) * tau;
        float twist = (hash(seed + 1.) - .5) * 19.;
        float offset = hash(seed + 2.) * tau;
        float tube = .12 + hash(seed + 3.) * .24;
        float length = 2. + hash(seed + 4.) * 4.2;
        a = project(torus(start + length * t, offset + twist * t + .32 * sin(t * tau + offset), tube, 0.));
        b = project(torus(start + length * next, offset + twist * next + .32 * sin(next * tau + offset), tube, 0.));
        float near = smoothstep(-.65, .70, (a.z + b.z) * .5);
        vec3 light = highlights(start + length * (t + next) * .5);
        float glint = max(light.z, max(light.x, light.y)) * smoothstep(.18, .32, tube);
        tint = mix(mix(vec3(.41, .59, .80), vec3(.79, .89, 1.), near), lightTint(light), glint);
        strength = mix(.13, .43, near) * mix(.65, 1.25, hash(seed + 5.)) + .48 * glint;
        halfWidth = mix(.68, 1.04, near) + .35 * glint;
    } else {
        float rimSegment = segment - threadCount;
        float kind = floor(rimSegment / ub.geometrySpec.z);
        float spoke = mod(rimSegment, ub.geometrySpec.z);
        float u = tau * spoke / ub.geometrySpec.z + (hash(spoke + 31.) - .5) * .022;
        float v = (hash(spoke + 73.) - .5) * 1.8;
        float tube = .24 + .075 * hash(spoke + 113.);
        float reach = .012 + .25 * pow(hash(spoke + 181.), 3.);
        a = project(torus(u, v, tube, 0.));
        b = project(torus(u, v, tube, reach));
        vec3 light = highlights(u);
        float measured = familyLight(u);
        float peak = max(light.z, max(light.x, light.y));
        float front = smoothstep(-.6, .65, a.z);
        tint = mix(lightTint(light), vec3(1., .97, .87), .26 * peak * peak);
        strength = .12 + .23 * front + .58 * peak + .42 * ub.load * light.x;
        tint=mix(tint,vec3(1.,.72,.26),measured);
        strength+=.65*measured;
        halfWidth = .7 + .56 * peak + measured;
        if (kind == 2.) {
            // Continuous soft light on a rim beneath the individual spoke tips.
            float edge = tau * spoke / ub.geometrySpec.z;
            float rim = - .85 * sin(2. * (edge + ub.phase * .49) - ub.phase * .61);
            a = project(torus(edge, rim, .292, 0.));
            b = project(torus(edge + tau / ub.geometrySpec.z, rim, .292, 0.));
            strength = (.10 + .76 * peak + .42 * ub.load * light.x + .55*familyLight(edge)) * mix(.7, 1., front);
            halfWidth = 1.1 + 7. * peak;
        } else if (kind == 1.) {
            vec2 direction = normalize(b.xy - a.xy + vec2(.0001, 0.));
            a.xy = b.xy - direction * .75;
            b.xy += direction * .75;
            strength = min(1., strength * 1.8);
            halfWidth += .42 + .45 * peak;
        }
    }
    vec2 delta = b.xy - a.xy;
    vec2 normal = vec2(-delta.y, delta.x) / max(length(delta), .001);
    vec2 position = mix(a.xy, b.xy, endpoint) + normal * halfWidth * (2. * qt_MultiTexCoord0.x - 1.);
    lineUV = vec2(qt_MultiTexCoord0.x, row);
    lineTint = vec4(tint, strength);
    gl_Position = ub.qt_Matrix * vec4(position, 0., 1.);
}
