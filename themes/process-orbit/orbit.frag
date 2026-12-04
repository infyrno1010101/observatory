#version 440

layout(location = 0) in vec2 lineUV;
layout(location = 1) in vec4 lineTint;
layout(location = 0) out vec4 fragColor;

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

void main() {
    // Every other grid quad connects two unrelated segments.
    if (mod(floor(lineUV.y), 2.) >= 1.)
        discard;
    float feather = 1. - smoothstep(.13, 1., abs(lineUV.x * 2. - 1.));
    float alpha = clamp(feather * lineTint.a, 0., 1.) * ub.qt_Opacity;
    fragColor = vec4(lineTint.rgb * alpha, alpha);
}
