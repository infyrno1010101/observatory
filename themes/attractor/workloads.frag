#version 440
layout(location=0) in vec2 edgeUV;
layout(location=1) in vec4 tint;
layout(location=2) in vec4 signalInfo;
layout(location=3) in vec3 surface;
layout(location=0) out vec4 fragColor;
layout(std140,binding=0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float phase;
    vec4 layoutSpec;
    vec2 fieldSize;
    vec4 geometrySpec;
} ub;
layout(binding=1) uniform sampler2D source;
void main() {
    if(edgeUV.y>.001)discard;
    float t=signalInfo.x,status=signalInfo.y,heat=signalInfo.z,band=surface.x;
    if(status<.1 && mod(floor(t*48.),2.)>0.)discard;
    if(status>.1 && status<.9 && mod(floor(t*48.),8.)<1.)discard;
    float u=edgeUV.x*2.-1.;
    float feather=1.-smoothstep(.08,1.,abs(u));
    // Fixed-speed sweeps indicate emphasis, not transfer rate. Their strength
    // follows resource heat; zero and unknown never acquire moving highlights.
    float q=fract(t-ub.phase*.12+signalInfo.w);
    float d=abs(q-.5);
    float sweep=(1.-smoothstep(.015,.12,d))*step(.001,heat)*step(.1,status);
    float core=(1.-smoothstep(0.,.025,d))*sweep;
    float energy=(.20+1.25*heat)*sweep;
    vec3 rgb=tint.rgb;
    float alpha=tint.a*feather;
    if(band<.5){rgb=vec3(.005,.01,.018);}
    else if(band<1.5){alpha*=.55+2.2*energy;}
    else if(band<2.5){
        // An asymmetric shaded face and a fine specular ridge read as a
        // translucent rolled surface, while the resource hue stays visible.
        float ridge=1.-smoothstep(.03,.32,abs(u+surface.y*.48));
        rgb*=.35+.28*(1.-u)+.35*ridge;
        rgb=mix(rgb,tint.rgb*1.35,clamp(energy,0.,.82));
        rgb=mix(rgb,vec3(.93,.98,1.),core*(.08+.15*heat));
        alpha*=.88+.12*energy;
    }
    else {
        rgb*=.8+.6*energy;
        rgb=mix(rgb,vec3(.94,.99,1.),core*(.12+.20*heat));
        alpha*=.65+.7*energy;
        if(band>5.5 && surface.z>.5){rgb=vec3(.94,.98,1.);alpha=tint.a*feather;}
    }
    alpha=clamp(alpha,0.,1.)*ub.qt_Opacity;
    fragColor=vec4(clamp(rgb,0.,1.)*alpha,alpha);
}
