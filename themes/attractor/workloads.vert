#version 440
layout(location=0) in vec4 qt_Vertex;
layout(location=1) in vec2 qt_MultiTexCoord0;
layout(location=0) out vec2 edgeUV;
layout(location=1) out vec4 tint;
layout(location=2) out vec4 signalInfo;
layout(location=3) out vec3 surface;
layout(std140,binding=0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float phase;
    vec4 layoutSpec;
    vec2 fieldSize;
    vec4 geometrySpec;
} ub;
layout(binding=1) uniform sampler2D source;
const float pi=3.14159265359;
vec2 point(float t,float lane,float seed) {
    float s=sin(pi*t),f=(lane+.5)/max(1.,ub.layoutSpec.y),lens=.32*s*s;
    float y=.08+.84*mix(f,.5,lens)+.14*sin(2.*pi*t)*s;
    y+=.06/max(1.,ub.layoutSpec.y)*sin(2.*pi*t+seed*2.*pi)*s;
    return ub.fieldSize*vec2(.015+.97*t,y);
}
void main() {
    float row=round(qt_MultiTexCoord0.y*(ub.geometrySpec.w*4.-1.));
    float corner=mod(row,4.);
    float segment=min(ub.geometrySpec.w-1.,floor(row*.25)+step(2.5,corner));
    float strand=floor(segment/ub.geometrySpec.y);
    float lane=floor(strand/ub.geometrySpec.x),band=mod(strand,ub.geometrySpec.x);
    float slot=ub.layoutSpec.x+lane;
    vec4 color=texture(source,vec2((slot+.5)/12.,.5/3.));
    vec4 data=texture(source,vec2((slot+.5)/12.,1.5/3.));
    vec4 identity=texture(source,vec2((slot+.5)/12.,2.5/3.));
    edgeUV=vec2(qt_MultiTexCoord0.x,corner<1.5 ? 0. : 1.);
    tint=vec4(0.);signalInfo=vec4(0.);surface=vec3(0.);
    if(lane>=ub.layoutSpec.y || slot>=12. || data.b<.5) {
        gl_Position=ub.qt_Matrix*vec4(0.,0.,0.,1.);return;
    }
    float t=mod(segment,ub.geometrySpec.y)/ub.geometrySpec.y,nt=t+1./ub.geometrySpec.y;
    float endpoint=(corner>.5 && corner<2.5) ? 1. : 0.;
    float te=mix(t,nt,endpoint);
    vec2 a=point(t,lane,identity.r),b=point(nt,lane,identity.r);
    vec2 delta=b-a,along=delta/max(length(delta),.001),normal=vec2(-along.y,along.x);
    // A stable rolled cross-section adds depth without moving the hit target.
    float roll=sin(te*2.*pi+identity.r*2.*pi);
    float face=.50+.50*abs(cos(te*2.*pi+identity.r*2.*pi));
    float halfWidth=(1.6+7.*data.r)*face;
    float width=halfWidth,offset=0.,strength=.74;
    if(band<.5){width=halfWidth+2.;offset=3.;strength=.48;}
    else if(band<1.5){width=halfWidth+6.;strength=.10+.08*data.r;}
    else if(band<2.5){width=halfWidth;strength=.84;}
    else if(band<4.5){width=.7;offset=(band<3.5 ? -1. : 1.)*halfWidth;strength=.52+.25*data.r;}
    else if(band<5.5){width=.55;offset=roll*halfWidth*.45;strength=.42;}
    else {width=.60;offset=-halfWidth*.82;strength=identity.g>.5 ? .96 : .18;}
    bool selected=identity.g>.5;
    if(ub.layoutSpec.w>=0. && !selected)strength*=.58;
    float taper=smoothstep(0.,.025,te)*(1.-smoothstep(.975,1.,te));
    float liveWidth=corner<1.5 ? width : 0.;
    float liveOffset=corner<1.5 ? offset : 0.;
    vec2 p=mix(a,b,endpoint)+normal*(liveOffset+liveWidth*(2.*qt_MultiTexCoord0.x-1.));
    if(corner<1.5)p+=along*(endpoint*2.-1.)*.25;
    tint=vec4(color.rgb,strength*taper);
    signalInfo=vec4(te,data.g,data.r,identity.r);
    surface=vec3(band,roll,selected ? 1. : 0.);
    gl_Position=ub.qt_Matrix*vec4(p,0.,1.);
}
