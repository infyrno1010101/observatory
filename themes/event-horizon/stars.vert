#version 440
layout(location=0) in vec4 qt_Vertex;
layout(location=1) in vec2 qt_MultiTexCoord0;
layout(location=0) out vec2 uv;
layout(location=1) out vec4 tint;
layout(location=2) out vec4 statusInfo;
layout(location=3) out vec2 screenPoint;
layout(location=4) out float spacer;
layout(std140,binding=0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float phase;
    vec4 pinSpec;
    vec2 pinCopies;
    float selectedSlot;
    vec2 fieldSize;
} ub;
layout(binding=1) uniform sampler2D source;
const float pi=3.14159265359;
void main(){
    float row=round(qt_MultiTexCoord0.y*255.),corner=mod(row,4.);
    float sprite=min(63.,floor(row*.25)+step(2.5,corner)),index=floor(sprite/2.),copy=mod(sprite,2.);
    float slot=index;
    if(ub.selectedSlot>=0.)slot=index>30.5 ? ub.selectedSlot : index>=ub.selectedSlot ? index+1. : index;
    float tx=(slot+.5)/32.;
    vec4 color=texture(source,vec2(tx,.5/5.)),data=texture(source,vec2(tx,1.5/5.));
    vec4 size=texture(source,vec2(tx,2.5/5.)),seed=texture(source,vec2(tx,3.5/5.)),offset=texture(source,vec2(tx,4.5/5.));
    spacer=corner<1.5 ? 0. : 1.;
    uv=vec2(0.);tint=vec4(0.);statusInfo=vec4(0.);screenPoint=vec2(0.);
    if(data.b<.5){gl_Position=ub.qt_Matrix*vec4(0.,0.,0.,1.);return;}
    float seedPhase=(seed.r*65280.+seed.g*255.)/65535.;
    float clock=ub.phase+(offset.r*65280.+offset.g*255.)/65535.*240.;
    if(abs(slot-ub.pinSpec.x)<.1)clock=ub.pinSpec.y;
    else if(abs(slot-ub.pinSpec.z)<.1)clock=ub.pinSpec.w;
    float age=fract(clock/240.+seedPhase),fade=2./240.;
    float alpha=copy>.5 ? (age<fade ? 1.-smoothstep(0.,fade,age) : 0.) : (age<fade ? smoothstep(0.,fade,age) : 1.);
    if(abs(slot-ub.pinSpec.x)<.1)alpha=abs(copy-ub.pinCopies.x)<.1 ? 1. : 0.;
    else if(abs(slot-ub.pinSpec.z)<.1)alpha=abs(copy-ub.pinCopies.y)<.1 ? 1. : 0.;
    float t=copy>.5 ? 1. : 1.-pow(1.-age,1.15);
    float a=seed.b*2.*pi+clock*2.*pi/120.;
    vec2 direction=vec2(cos(a),sin(a)*.7);
    float shadow=min(ub.fieldSize.x,ub.fieldSize.y)*.24,outer=min(ub.fieldSize.x*.43,ub.fieldSize.y*.42/.7);
    vec2 center=direction*(outer*(1.-t)+shadow*1.015/length(direction)*t);
    float radius=size.r*16.,extent=radius*3.1+2.;
    vec2 local=vec2(qt_MultiTexCoord0.x*2.-1.,(corner>.5 && corner<2.5) ? 1. : -1.);
    float live=corner<1.5 ? 1. : 0.;
    vec2 p=center+local*extent*live;
    uv=local*extent/max(radius,.1);
    tint=vec4(color.rgb,alpha*live);
    statusInfo=vec4(data.g,size.g,data.r,abs(slot-ub.selectedSlot)<.1 ? 1. : 0.);
    screenPoint=p;
    gl_Position=ub.qt_Matrix*vec4(p+ub.fieldSize*.5,0.,1.);
}
