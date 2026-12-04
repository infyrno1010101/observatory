#version 440
layout(location=0) in vec2 uv;
layout(location=0) out vec4 fragColor;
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
void main() {
    float at=uv.x*119.;
    if(ub.count<2. || at>=ub.count-1.) discard;
    float next=floor(at)+1.;
    vec4 mask=texture(source,vec2((next+.5)/120.,(ub.plane+8.5)/12.));
    if(mask.g<.99) discard;
    float recency=at/max(1.,ub.count-1.);
    float edge=abs(uv.y-.5)*2.;
    float beam=exp(-edge*edge*110.)*.95+exp(-edge*edge*6.)*.28;
    float glint=pow(.5+.5*cos(recency*22.-ub.phase*2.),22.);
    float alpha=min(1.,beam*(.50+.50*recency)*(.80+.45*glint));
    vec3 color=mix(vec3(.58,.72,.76),ub.tint.rgb,.35+.65*recency);
    color=mix(color,vec3(.91,1.,.85),glint*.65);
    fragColor=vec4(color*alpha,alpha)*ub.qt_Opacity;
}
