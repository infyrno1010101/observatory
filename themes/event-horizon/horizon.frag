#version 440
layout(location=0) in vec2 edgeUV;
layout(location=1) in vec4 tint;
layout(location=2) in vec4 signalInfo;
layout(location=3) in vec2 screenPoint;
layout(location=4) in float layer;
layout(location=0) out vec4 fragColor;
layout(std140,binding=0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float phase;
    vec4 layoutSpec;
    vec4 activity;
    vec2 fieldSize;
    vec4 geometrySpec;
} ub;
layout(binding=1) uniform sampler2D source;
void main() {
    if(edgeUV.y>.001)discard;
    float shadow=min(ub.fieldSize.x,ub.fieldSize.y)*.24;
    if(length(screenPoint)<shadow)discard;
    float t=signalInfo.x,status=signalInfo.y,heat=signalInfo.z;
    if(status<.1 && mod(floor(t*32.),2.)>0.)discard;
    if(status>.1 && status<.9 && mod(floor(t*32.),8.)<1.)discard;
    float q=fract(t-ub.phase*.12+signalInfo.w),d=abs(q-.5);
    float sweep=(1.-smoothstep(.02,.16,d))*step(.001,heat)*step(.1,status);
    float feather=1.-smoothstep(.08,1.,abs(edgeUV.x*2.-1.));
    float energy=sweep*(.25+1.4*heat);
    float alpha=clamp(tint.a*feather*(.7+1.3*energy),0.,1.)*ub.qt_Opacity;
    if(layer<.25 && ub.layoutSpec.y>0.){
        float clearance=min(12.,shadow*.13);
        float moat=1.-smoothstep(clearance,clearance+3.,abs(length(screenPoint)-shadow*1.30));
        alpha*=1.-.94*moat;
    }
    vec3 rgb=mix(tint.rgb,min(vec3(1.),tint.rgb*1.8),clamp(energy,0.,1.));
    fragColor=vec4(rgb*alpha,alpha);
}
