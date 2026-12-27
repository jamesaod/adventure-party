shader_type spatial;
render_mode cull_disabled,unshaded;

uniform sampler2D ripple : repeat_enable, filter_linear_mipmap;
uniform sampler2D mirror : filter_linear, repeat_disable;
uniform bool aerial;
uniform float sunlight = 1.;
uniform vec4 quays[32];
uniform vec4 docks[16];
uniform int quay_count;
uniform int dock_count;
uniform vec4 boats[12];
uniform vec4 hull_sizes[12];
uniform int boat_count;
uniform float sea_clock;
varying vec2 world;

void vertex(){
    world=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;
}

vec2 hash(vec2 p){
    vec3 q=fract(p.xyx*vec3(.1031,.1030,.0973));
    q+=dot(q,q.yzx+33.33);
    return fract((q.xx+q.yz)*q.zy);
}
vec2 noise2(vec2 p){
    vec2 i=floor(p),t=fract(p);
    t=t*t*(3.-2.*t);
    return mix(mix(hash(i),hash(i+vec2(1,0)),t.x),
               mix(hash(i+vec2(0,1)),hash(i+1.),t.x),t.y)-.5;
}

void fragment(){
    float time=TIME;
    vec3 eye=normalize(mat3(INV_VIEW_MATRIX)*VIEW);
    vec2 w=world;
    vec2 swell=noise2(w*vec2(.61,1.85)+vec2(-.18,.34)*time);
    vec2 waves=noise2(w*vec2(1.84,5.4)+swell*.82+vec2(.29,.58)*time);
    vec2 grain=texture(ripple,w*vec2(.18,.47)-time*vec2(.025,.048)).gb-.5;
    vec2 slope=swell*.14+waves*.12+grain*.18;
    vec3 normal=normalize(vec3(slope.x,1.,slope.y));
    float fresnel=pow(1.-clamp(dot(normal,eye),0.,1.),3.5);
    float distance_m=length(VERTEX);
    float far_mix=smoothstep(36.,215.,distance_m);
    float edge=25.;
    float shade=0.;
    if(abs(w.x)<125. && abs(w.y)<280.){
        for(int i=0;i<quay_count;i++){
            vec2 q=w-quays[i].xy,d=quays[i].zw-quays[i].xy;
            edge=min(edge,length(q-d*clamp(dot(q,d)/dot(d,d),0.,1.)));
        }
        for(int i=0;i<dock_count;i++){
            vec2 q=w-docks[i].xy,d=docks[i].zw-docks[i].xy;
            float len=length(d);
            d/=len;
            float z=dot(q,d);
            float x=abs(dot(q,vec2(-d.y,d.x)));
            float delta=length(vec2(max(x-1.2,0.),max(abs(z-.5*len)-.5*len,0.)));
            shade=max(shade,1.-smoothstep(.0,1.15,delta));
            float spacing=(len-.37)/ceil(len/3.25);
            float post=.20+spacing*round(clamp(z-.20,0.,len-.37)/spacing);
            edge=min(edge,length(vec2(x-1.08,z-post))-.16);
        }
    }
    float shallows=exp(-edge*.38);
    float ripple_ring=sin(24.*edge-3.*time+waves.x*4.);
    vec3 deep=vec3(.009,.058,.077);
    vec3 base=mix(deep,vec3(.045,.145,.129),shallows);
    base+=vec3(.015,.039,.038)*(swell.x+waves.y);
    vec2 screen=vec2(SCREEN_UV.x,1.-SCREEN_UV.y);
    vec2 shift=slope*vec2(.125,.32)*(1.-far_mix*.85);
    vec3 reflection=vec3(.28,.43,.53);
    if(!aerial){
        reflection=texture(mirror,clamp(screen+shift,vec2(.002),vec2(.998))).rgb;
    }
    vec3 sky=mix(vec3(.28,.45,.61),vec3(.79,.76,.66),far_mix);
    reflection=mix(reflection,sky,far_mix*.76);
    vec3 water=mix(base,reflection*vec3(.55,.75,.84),.19+.62*fresnel);
    float crest=smoothstep(.18,.41,waves.y+grain.x*.38+ripple_ring*.2);
    float fringe=1.-smoothstep(.0,.29,edge+swell.x*.19);
    water=mix(water,vec3(.54,.66,.62),crest*fringe*.69);
    water*=1.-.47*shade;
    water*=1.-.31*exp(-max(0.,edge)*3.);
    // Short, broken contact foam and a trailing V in each vessel's frame.
    float wash=0.;
    float hull_shade=0.;
    for(int i=0;i<boat_count;i++){
        vec2 delta=w-boats[i].xy;
        vec2 size=hull_sizes[i].xy;
        float run=hull_sizes[i].z;
        float limit=size.x+run*16.+4.;
        if(dot(delta,delta)>limit*limit)continue;
        vec2 axis=boats[i].zw;
        float z=dot(delta,axis);
        float x=abs(dot(delta,vec2(axis.y,-axis.x)));
        float gap=(length(vec2(x,z)/(size.yx*vec2(.86,.91)))-1.)*size.y;
        hull_shade=max(hull_shade,1.-smoothstep(.0,1.8,gap));
        float tail=-z-size.x*.37;
        float hull_ripple=grain.x*.31+swell.y*.23;
        float foam=1.-smoothstep(.04,.34,abs(gap+hull_ripple));
        float arc=abs(x-size.y*.83-tail*.24+hull_ripple);
        float wake=(1.-smoothstep(.0,.95,arc))*smoothstep(-2.,1.,tail)*(1.-smoothstep(1.,15.,tail));
        float curl=.7+.3*sin(4.*tail-3.*sea_clock+waves.x*5.);
        wash=max(wash,foam*(.19+.36*run)+run*wake*curl);
    }
    water*=1.-.39*hull_shade;
    water=mix(water,vec3(.59,.76,.76),wash*smoothstep(-.18,.48,grain.x+waves.y+.14));
    vec3 sun=normalize(vec3(-.65,.68,.33));
    float glint=pow(max(0.,dot(reflect(-eye,normal),sun)),105.);
    water+=vec3(1.,.83,.56)*glint*1.7;
    ALBEDO=water*mix(vec3(.032,.053,.089),vec3(1.),sunlight);
}



