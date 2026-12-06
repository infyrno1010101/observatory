#version 440
layout(location=0) in vec2 uv;
layout(location=1) in vec4 tint;
layout(location=2) in vec4 statusInfo;
layout(location=3) in vec2 screenPoint;
layout(location=4) in float spacer;
layout(location=0) out vec4 fragColor;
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
void main(){
    if(spacer>.001)discard;
    float shadow=min(ub.fieldSize.x,ub.fieldSize.y)*.24;
    if(length(screenPoint)<shadow || tint.a<.001)discard;
    float r=length(uv),unknown=step(statusInfo.x,.1),ramUnknown=step(statusInfo.y,.1);
    float footprint=1.-smoothstep(.72,1.,r);
    float core=exp(-r*r*3.5)*.85+footprint*.22;
    float hollow=1.-smoothstep(.10,.25,abs(r-.82));
    if(unknown>.5 || ramUnknown>.5){
        core=hollow;
        if(mod(floor((atan(uv.y,uv.x)+3.141593)*5.),2.)>.5)core*=.2;
    }
    float halo=exp(-r*r*.72)*(.11+.27*statusInfo.z);
    float spikes=pow(max(0.,1.-abs(uv.x)*3.),8.)*exp(-abs(uv.y)*1.5)+pow(max(0.,1.-abs(uv.y)*3.),8.)*exp(-abs(uv.x)*1.5);
    float alpha=clamp(core*.90+halo+spikes*.12*statusInfo.z,0.,1.);
    if(statusInfo.x>.1 && statusInfo.x<.9 && uv.x>0. && uv.y>0. && r>.6)alpha*=.25;
    vec3 rgb=mix(tint.rgb,vec3(.97,.99,1.),exp(-r*r*10.)*.78);
    if(statusInfo.w>.5){float outline=1.-smoothstep(.02,.10,abs(r-1.15));alpha=max(alpha,outline);rgb=mix(rgb,vec3(1.),outline);}
    alpha*=tint.a*ub.qt_Opacity;
    fragColor=vec4(rgb*alpha,alpha);
}
