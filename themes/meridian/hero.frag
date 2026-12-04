#version 440
layout(location=0) in vec2 qt_TexCoord0;
layout(location=0) out vec4 fragColor;
layout(std140,binding=0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float phase;
    float cpuLoad;
    float gpuLoad;
    float memoryLoad;
    vec2 fieldSize;
} ub;

float line(float d,float w) { return w/(abs(d)+w); }
float glow(float d,float w) { float a=abs(d)/w; return exp(-a*a); }
void main() {
    vec2 p=(qt_TexCoord0-.5)*vec2(ub.fieldSize.x/ub.fieldSize.y,1.);
    float t=ub.phase;
    float y=p.y;
    bool blade=ub.fieldSize.x/ub.fieldSize.y>1.9;
    if(blade) p=vec2(p.y,p.x*.42);
    y=p.y;
    float h=.36;
    float inside=step(abs(y),h);
    float taper=.16+.045*(y/h+1.)*.5;
    float breath=.004*sin(y*15.-t*2.2)*( .2+ub.cpuLoad);
    float width=taper+breath;
    float x=p.x;
    float body=(1.-smoothstep(width-.004,width+.004,abs(x)))*inside;
    vec3 color=vec3(0.);
    // Eight rotating refractive facet rails.
    for(int i=0;i<8;i++) {
        float angle=float(i)*.785398+t*.19;
        float edge=width*cos(angle);
        float facing=.28+.72*pow(max(0.,sin(angle)),2.);
        float highlight=pow(max(0.,cos(angle-t*.4)),12.);
        vec3 tint=mix(vec3(.40,.24,.95),vec3(.36,.93,1.),sin(angle)*.5+.5);
        color+=tint*(glow(x-edge,.0018)*.7+glow(x-edge,.008)*.12)*facing*inside;
        float facet=exp(-abs(x-edge)/.026)*body;
        color+=tint*facet*(.10+highlight*.48);
        float reflection=glow(x-edge-.02*sin(y*4.+t*.5),.012)*body;
        color+=vec3(.66,.85,1.)*reflection*highlight*.32;
    }
    float wave=.5+.5*sin(y*21.+t*2.2);
    float scan=pow(wave,18.);
    float ripples=.5+.5*sin(y*170.+x*29.-t*7.);
    color+=vec3(.35,.75,1.)*body*(.055+.09*ub.cpuLoad+.17*scan);
    color+=vec3(1.,.5,.16)*body*pow(max(0.,x/width),3.)*step(0.,ub.gpuLoad)*(.025+max(0.,ub.gpuLoad)*.13*ripples);
    // The memory floor is directly positioned by used physical RAM.
    float floorY=h-2.*h*ub.memoryLoad;
    color+=vec3(1.,.23,.57)*body*((glow(y-floorY,.002)*.9+glow(y-floorY,.018)*.18)*step(0.,ub.memoryLoad));
    color+=vec3(.61,.25,.75)*body*step(floorY,y)*.035*step(0.,ub.memoryLoad);
    float edgeY=abs(y)-h;
    color+=vec3(.7,.89,1.)*glow(edgeY,.0015)*step(abs(x),width);
    // Optical reflection and the base docking ellipse.
    float ellipse=length(vec2(x/.29,(y-.383)/.035))-1.;
    color+=vec3(.24,.66,.80)*glow(ellipse,.016)*.3;
    for(int mote=0;mote<8;mote++) {
        float a=t*.3+float(mote)*.785398;
        vec2 center=vec2(.28*cos(a),.383+.035*sin(a));
        float spark=exp(-dot(p-center,p-center)/.000012);
        color+=mix(vec3(.35,.9,1.),vec3(1.,.3,.55),mod(float(mote),3.)/2.)*spark*(.35+ub.cpuLoad);
    }
    float axis=line(x,.0004)*(1.-smoothstep(.40,.49,abs(y)));
    color+=vec3(.14,.28,.43)*axis*.35*(1.-body);
    float pulseY=mod(t*.11,1.)-.5;
    color+=vec3(.4,.9,1.)*glow(y-pulseY,.004)*glow(x,.17)*.06;
    float alpha=clamp(max(color.r,max(color.g,color.b))*1.6,0.,1.);
    fragColor=vec4(min(color,vec3(1.))*ub.qt_Opacity,alpha*ub.qt_Opacity);
}
