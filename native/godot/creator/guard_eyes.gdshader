shader_type spatial;
render_mode cull_disabled;
uniform vec3 eye_color : source_color;
varying vec3 eye;
// Match the baked orbital alignment on both sides, retaining iris coordinates.
void vertex(){
    eye=VERTEX;
    VERTEX.x-=sign(eye.x)*2.25;
    VERTEX.y+=.024*(abs(eye.x)-31.);
}
void fragment(){
    float side=sign(eye.x);
    vec2 xy=vec2(eye.x-31.55*side,eye.y-.63)/6.02;
    float r=length(xy);
    float a=atan(xy.y,xy.x);
    float rays=.12*sin(41.*a+5.*r)+.08*sin(83.*a-3.*r)+.05*sin(117.*a+12.*r);
    vec3 brown=mix(vec3(.189,.088,.035),vec3(.076,.044,.025),smoothstep(.41,.87,r));
    brown*=eye_color/vec3(.095,.04,.021);
    brown*=.75+rays-.29*xy.y;
    vec3 iris=mix(vec3(.009,.005,.004),brown,smoothstep(.45,.53,r)*(1.-smoothstep(.80,.98,r)));
    vec3 white=mix(vec3(.335,.284,.248),vec3(.159,.102,.075),smoothstep(1.,2.35,abs(xy.x)));
    float shade=1.-.70*smoothstep(.04,.87,xy.y+.24*xy.x*xy.x)-.22*smoothstep(.31,.89,-xy.y+.09*xy.x*xy.x);
    ALBEDO=mix(iris,white,smoothstep(.97,1.035,r))*shade;
    float shine=1.-smoothstep(.052,.16,length((xy-vec2(.255,.26))*vec2(1.,1.26)));
    EMISSION=vec3(.72,.65,.59)*shine+vec3(.115)*(1.-smoothstep(.03,.085,length(xy+vec2(.38,.38))));
    ROUGHNESS=.34;
    SPECULAR=.24;
}

