#version 440
layout(location=0) in vec4 qt_Vertex;
layout(location=1) in vec2 qt_MultiTexCoord0;
layout(location=0) out vec2 uv;
layout(std140,binding=0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float phase;
    vec2 fieldSize;
    float plane;
    float count;
    float flatView;
    float detail;
    vec4 tint;
} ub;
layout(binding=1) uniform sampler2D source;
float unpack16(vec2 v) { return dot(v,vec2(65280.,255.))/65535.; }
vec2 projectPoint(float i) {
    vec4 v=texture(source,vec2((clamp(i,0.,max(0.,ub.count-1.))+.5)/120.,(ub.plane+.5)/12.));
    vec4 m=texture(source,vec2((clamp(i,0.,max(0.,ub.count-1.))+.5)/120.,(ub.plane+4.5)/12.));
    vec2 p=vec2(unpack16(v.rg),unpack16(vec2(v.b,m.r)));
    if(ub.detail>.5) p=sqrt(p);
    float z=1.-unpack16(m.gb);
    return mix(vec2(.10+.55*p.x+.30*z,.90-.60*p.y-.30*z),vec2(.10+.82*p.x,.90-.80*p.y),ub.flatView)*ub.fieldSize;
}
void main() {
    uv=qt_MultiTexCoord0;
    float i=round(uv.x*119.);
    vec2 p=projectPoint(i);
    vec4 here=texture(source,vec2((i+.5)/120.,(ub.plane+8.5)/12.));
    vec4 after=texture(source,vec2((min(i+1.,119.)+.5)/120.,(ub.plane+8.5)/12.));
    vec2 prev=here.g>.99 ? projectPoint(i-1.) : p;
    vec2 next=(i+1.<ub.count && after.g>.99) ? projectPoint(i+1.) : p;
    vec2 tangent=next-prev;
    float lengthT=length(tangent);
    vec2 normal=lengthT>.001 ? vec2(-tangent.y,tangent.x)/lengthT : vec2(0.,1.);
    p+=normal*(uv.y-.5)*12.;
    gl_Position=ub.qt_Matrix*vec4(p,0.,1.);
}
