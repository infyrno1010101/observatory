#version 440
layout(location=0) in vec4 qt_Vertex;
layout(location=1) in vec2 qt_MultiTexCoord0;
layout(location=0) out vec2 lineUV;
layout(location=1) out vec4 light;
layout(std140,binding=0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float phase;
    vec4 readings;
    vec4 known;
    vec2 fieldSize;
    vec4 geometrySpec;
} ub;
const float tau=6.28318530718;
vec3 ribbon(float t,float v) {
    float u=(t-.5)*tau*.94;
    float drift=ub.phase*.12;
    vec3 center=vec3(1.05*sin(u),.58*sin(2.*u),.42*cos(u));
    // A bounded, schematic RAM envelope. Unknown uses the neutral base.
    float envelope=1.+ub.known.y*(ub.readings.y-.5)*.24;
    float twist=1.38*u+.12*sin(drift);
    vec2 tangent=normalize(vec2(1.05*cos(u),1.16*cos(2.*u)));
    vec3 cross=vec3(-tangent.y*cos(twist),tangent.x*cos(twist),sin(twist));
    float taper=smoothstep(0.,.13,t)*(1.-smoothstep(.87,1.,t));
    center+=cross*v*.24*envelope*mix(.10,1.,taper);
    center.y+=.035*sin(3.*u+drift)*sin(tau*t);
    return center;
}
vec3 project(vec3 p) {
    float yaw=.54+.11*sin(ub.phase*.09);
    float roll=-.29;
    float lateral=p.x*cos(yaw)+p.z*sin(yaw);
    float depth=p.z*cos(yaw)-p.x*sin(yaw);
    float vertical=p.y+.15*depth;
    float scale=min(ub.fieldSize.x*.44,ub.fieldSize.y*.40)/(1.-.16*depth);
    vec2 q=ub.fieldSize*vec2(.50,.50)+scale*vec2(lateral*cos(roll)-vertical*sin(roll),lateral*sin(roll)+vertical*cos(roll));
    return vec3(q,depth);
}
void main() {
    float row=round(qt_MultiTexCoord0.y*(ub.geometrySpec.w*4.-1.));
    float corner=mod(row,4.);
    float segment=min(ub.geometrySpec.w-1.,floor(row*.25)+step(2.5,corner));
    float strand=floor(segment/ub.geometrySpec.y);
    float t=mod(segment,ub.geometrySpec.y)/ub.geometrySpec.y;
    float next=t+1./ub.geometrySpec.y;
    float endpoint=(corner>.5 && corner<2.5) ? 1. : 0.;
    bool halo=strand>=64. && strand<66.;
    bool edge=strand>=66.;
    float v=strand<64. ? strand/63.*2.-1. : (mod(strand,2.)*2.-1.);
    vec3 a=project(ribbon(t,v));
    vec3 b=project(ribbon(next,v));
    float u=((t+next)*.5-.5)*tau*.94;
    float near=smoothstep(-.65,.60,(a.z+b.z)*.5);
    float specular=pow(.5+.5*cos(1.38*u-.65),10.);
    float sweep=pow(max(0.,cos(u-ub.phase*.43)),14.);
    float counter=pow(max(0.,cos(u+ub.phase*.26+2.4)),20.);
    float rim=pow(abs(v),7.);
    float rimHi=pow(max(v,0.),7.);
    float rimLo=pow(max(-v,0.),7.);
    float cpu=ub.known.x*ub.readings.x;
    float gpu=ub.known.z*ub.readings.z;
    float pressure=ub.known.w*step(.10,ub.readings.w);
    vec3 tint=mix(vec3(.16,.29,.36),vec3(.71,.82,.87),near);
    tint=mix(tint,vec3(.87,.97,1.),specular*.65+sweep*.30);
    tint=mix(tint,vec3(.60,.66,1.),rimHi*gpu*.65);
    tint=mix(tint,vec3(.53,.94,.88),cpu*.18);
    tint=mix(tint,vec3(1.,.65,.30),rimLo*pressure*.65);
    float strength=(.16+.20*near+.24*specular+.32*sweep+.17*counter+.14*cpu);
    float width=1.30+.24*near+.55*specular;
    if(halo) {width=7.+4.*sweep;strength=(.055+.15*sweep+.06*counter)*(.4+.6*near);tint=mix(tint,vec3(.83,.94,1.),.5);}
    if(edge) {width=.7+.5*sweep;strength=.42+.38*near+.45*sweep;tint=mix(tint,vec3(.92,.98,1.),.60);}
    // Open ends dissolve; there is no closing torus seam.
    float te=mix(t,next,endpoint);
    strength*=smoothstep(0.,.13,te)*(1.-smoothstep(.87,1.,te));
    vec2 delta=b.xy-a.xy;
    vec2 normal=vec2(-delta.y,delta.x)/max(length(delta),.001);
    vec2 along=delta/max(length(delta),.001);
    float liveWidth=corner<1.5 ? width : 0.;
    // Zero-area spacer rows eliminate long connector triangles between strips.
    vec2 p=mix(a.xy,b.xy,endpoint)+normal*liveWidth*(2.*qt_MultiTexCoord0.x-1.);
    if(corner<1.5)p+=along*(endpoint*2.-1.)*min(width*.4,.45);
    lineUV=vec2(qt_MultiTexCoord0.x,row);
    light=vec4(tint,strength);
    gl_Position=ub.qt_Matrix*vec4(p,0.,1.);
}
