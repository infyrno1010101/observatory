#version 440
layout(location=0) in vec4 terrain;
layout(location=1) in vec2 uv;
layout(location=0) out vec4 fragColor;
layout(std140,binding=0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float phase;
    float cpuLoad;
    float gpuLoad;
    float memoryLoad;
    vec2 fieldSize;
    float sampleCount;
    float coreCount;
    float sampleArrival;
} ub;
layout(binding=1) uniform sampler2D source;
void main() {
    if(terrain.y < .96 || ub.sampleCount < 1. || ub.coreCount < 1.) discard;
    float h=terrain.x;
    float spacing=h*10.;
    float width=max(fwidth(spacing),.016);
    float contour=1.-smoothstep(0.,width*1.2,abs(fract(spacing+.5)-.5));
    float major=1.-smoothstep(0.,max(fwidth(h*2.),.01)*1.5,abs(fract(h*2.+.5)-.5));
    float coreLine=1.-smoothstep(0.,.04,abs(fract(terrain.w+.5)-.5));
    float front=smoothstep(.86,1.,terrain.z);
    float sweep=pow(.5+.5*sin(uv.x*8.-ub.phase*.7),10.)*front;
    vec3 bone=vec3(.91,.87,.78);
    vec3 color=mix(vec3(.07,.10,.16),vec3(.14,.19,.25),h);
    color+=mix(vec3(.31,.35,.43),bone,major)*contour*(.54+.6*terrain.z);
    color+=bone*coreLine*.09;
    color+=vec3(1.,.22,.10)*smoothstep(.86,.97,h)*.35;
    float water=1.-smoothstep(ub.memoryLoad-.02,ub.memoryLoad+.02,h);
    color=mix(color,vec3(.13,.26,.36),water*.24*step(0.,ub.memoryLoad));
    float shore=exp(-pow((h-ub.memoryLoad)/.012,2.));
    color+=vec3(.56,.72,.82)*shore*.6*step(0.,ub.memoryLoad);
    color+=bone*front*(.10+ub.cpuLoad*.2+sweep*.12);
    float weather=pow(.5+.5*sin(uv.x*9.-ub.phase*.6),18.);
    color+=vec3(.39,.29,.72)*weather*max(0.,ub.gpuLoad)*(1.-terrain.z)*.35;
    float fog=.48+.52*terrain.z;
    float edgeFade=smoothstep(0.,.04,uv.x)*(1.-smoothstep(.96,1.,uv.x));
    float alpha=(.70+.3*terrain.z)*edgeFade;
    fragColor=vec4(color*fog*alpha,alpha)*ub.qt_Opacity;
}
