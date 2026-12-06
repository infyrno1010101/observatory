#version 440
layout(location=0) in vec4 qt_Vertex;
layout(location=1) in vec2 qt_MultiTexCoord0;
layout(location=0) out vec2 edgeUV;
layout(location=1) out vec4 tint;
layout(location=2) out vec4 signalInfo;
layout(location=3) out vec2 screenPoint;
layout(location=4) out float layer;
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
const float pi=3.14159265359;
vec2 disk(float t,float strand) {
    float a=t*2.*pi,r=mix(.44,1.,strand/23.)*min(ub.fieldSize.x*.47,ub.fieldSize.y*.91);
    float shadow=min(ub.fieldSize.x,ub.fieldSize.y)*.24;
    vec2 p=vec2(cos(a)*r,sin(a)*r*.32);
    // Bounded schematic lensing: only the far side bends up around the shadow.
    if(sin(a)<0.)p.y-=pow(max(0.,1.-pow(cos(a)/.73,2.)),2.)*shadow*.85;
    return p;
}
vec2 path(float t,float strand,float seed) {
    float shadow=min(ub.fieldSize.x,ub.fieldSize.y)*.24;
    if(strand<24.)return disk(t,strand);
    if(strand<29.){
        float a=t*2.*pi,r=shadow*(1.015+(strand-24.)*.023);
        return vec2(cos(a),sin(a))*r;
    }
    float lane=floor((strand-29.)/2.);
    float a=-pi*.5+2.*pi*(lane+.5)/ub.layoutSpec.y+(t-.5)*2.*pi/ub.layoutSpec.y*.68;
    return vec2(cos(a),sin(a))*shadow*1.30;
}
void main() {
    float row=round(qt_MultiTexCoord0.y*(ub.geometrySpec.z*4.-1.)),corner=mod(row,4.);
    float segment=min(ub.geometrySpec.z-1.,floor(row*.25)+step(2.5,corner));
    float strand=floor(segment/96.),t=mod(segment,96.)/96.,nt=t+1./96.;
    float endpoint=(corner>.5 && corner<2.5)?1.:0.,te=mix(t,nt,endpoint);
    vec3 rgb=vec3(1.,.49,.13);float alpha=.20,width=1.,seed=strand*.073,status=1.,heat=0.;
    bool track=strand>=29.;
    if(track){
        float lane=floor((strand-29.)/2.),slot=ub.layoutSpec.x+lane;
        vec4 color=texture(source,vec2((slot+.5)/12.,.5/3.));
        vec4 data=texture(source,vec2((slot+.5)/12.,1.5/3.));
        vec4 identity=texture(source,vec2((slot+.5)/12.,2.5/3.));
        if(lane>=ub.layoutSpec.y || slot>=12. || data.b<.5){gl_Position=ub.qt_Matrix*vec4(0.,0.,0.,1.);edgeUV=vec2(0.,1.);tint=vec4(0.);signalInfo=vec4(0.);screenPoint=vec2(0.);layer=0.;return;}
        bool halo=mod(strand-29.,2.)<.5;
        width=halo ? 6.+5.*data.r : 1.5+4.*data.r;
        alpha=halo ? .12+.10*data.r : .72;
        rgb=color.rgb;seed=identity.r;status=data.g;heat=data.r;
        if(ub.layoutSpec.w>=0. && identity.g<.5)alpha*=.48;
        if(identity.g>.5){alpha*=1.15;if(!halo)rgb=mix(rgb,vec3(1.),.45);}
        else if(abs(ub.layoutSpec.z-slot)<.1){alpha*=1.1;if(!halo)rgb=mix(rgb,vec3(1.),.12);}
        alpha*=smoothstep(0.,.03,te)*(1.-smoothstep(.97,1.,te));
    } else if(strand>=24.){
        float rim=strand-24.;width=rim<.5?2.2:rim>3.5?4.:.8;
        alpha=rim<.5?.85:rim>3.5?.10:.32;
        rgb=mix(vec3(1.,.34,.06),vec3(1.,.91,.67),rim<.5?.95:.3);
        heat=0.;status=1.;
    } else {
        heat=max(ub.activity.x,ub.activity.y);status=ub.activity.z;
        alpha=(.14+.20*heat)*(.6+.4*sin(te*2.*pi));
        rgb=mix(vec3(.60,.16,.025),vec3(1.,.71,.31),strand/23.);
        width=1.6+2.8*heat;
    }
    if(strand<24. && status<.1)rgb=vec3(.43,.47,.52);
    layer=track ? 1. : strand>=24. ? .5 : 0.;
    vec2 a=path(t,strand,seed),b=path(nt,strand,seed),delta=b-a;
    vec2 along=delta/max(length(delta),.001),normal=vec2(-along.y,along.x);
    float live=corner<1.5?1.:0.;
    vec2 p=mix(a,b,endpoint)+normal*width*(2.*qt_MultiTexCoord0.x-1.)*live;
    if(corner<1.5)p+=along*(endpoint*2.-1.)*.2;
    screenPoint=p;
    edgeUV=vec2(qt_MultiTexCoord0.x,corner<1.5?0.:1.);
    tint=vec4(rgb,alpha);
    signalInfo=vec4(te,status,heat,seed);
    gl_Position=ub.qt_Matrix*vec4(p+ub.fieldSize*.5,0.,1.);
}
