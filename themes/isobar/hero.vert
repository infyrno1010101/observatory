#version 440
layout(location=0) in vec4 qt_Vertex;
layout(location=1) in vec2 qt_MultiTexCoord0;
layout(location=0) out vec4 terrain;
layout(location=1) out vec2 uv;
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
    uv=qt_MultiTexCoord0;
    float history=max(0.,uv.y*max(0.,ub.sampleCount-1.)-(1.-ub.sampleArrival));
    float core=uv.x*max(0.,ub.coreCount-1.);
    vec4 reading=texture(source,vec2((history+.5)/120.,(core+.5)/64.));
    float h=reading.r;
    float depth=uv.y;
    float perspective=.32+.68*depth;
    float x=.5+(uv.x-.5)*perspective*.82;
    float y=.21+depth*.67-sqrt(h)*(.13+.25*depth);
    float tilt=(uv.x-.5)*.065;
    vec2 position=vec2(x,y+tilt)*ub.fieldSize;
    terrain=vec4(h,reading.g,depth,core);
    gl_Position=ub.qt_Matrix*vec4(position,0.,1.);
}
