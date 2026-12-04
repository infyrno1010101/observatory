#version 440
layout(location=0) in vec2 lineUV;
layout(location=1) in vec4 light;
layout(location=0) out vec4 fragColor;
layout(std140,binding=0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float phase;
    vec4 readings;
    vec4 known;
    vec2 fieldSize;
    vec4 geometrySpec;
} ub;
void main() {
    if(mod(floor(lineUV.y),4.)>=1.)discard;
    float feather=1.-smoothstep(.15,1.,abs(lineUV.x*2.-1.));
    float alpha=clamp(feather*light.a,0.,1.)*ub.qt_Opacity;
    fragColor=vec4(light.rgb*alpha,alpha);
}
