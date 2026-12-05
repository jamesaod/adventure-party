uniform bool restored_cover=false;
uniform sampler2D cover_weights : filter_linear, repeat_disable;
float rc_hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float rc_noise(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.0-2.0*f);return mix(mix(rc_hash(i),rc_hash(i+vec2(1,0)),f.x),mix(rc_hash(i+vec2(0,1)),rc_hash(i+vec2(1,1)),f.x),f.y);}
float rc_height(vec2 p){return rc_noise(p*18.0)*0.55+rc_noise(p*65.0)*0.2+rc_noise(p*5.0)*0.25;}
vec3 rc_ground(vec2 p,vec4 weights){
 float patches=0.5+(rc_noise(p*0.045)-0.5)*0.12,grit=rc_height(p),fibers=rc_noise(p*vec2(105.0,18.0));
 vec3 dry=vec3(0.1778884,0.1274377,0.0528606)*weights.r+vec3(0.1384316,0.1620294,0.0578054)*weights.g+vec3(0.1620294,0.1412633,0.0742136)*weights.b+vec3(0.0742136,0.0612461,0.0343398)*weights.a;
 vec3 green=vec3(0.184475,0.1912017,0.0612461)*weights.r+vec3(0.110,0.190,0.045)*weights.g+vec3(0.095,0.170,0.045)*weights.b+vec3(0.090,0.150,0.035)*weights.a;
 vec3 soil=mix(vec3(0.038,0.027,0.016),vec3(0.14,0.105,0.061),grit);
 vec3 turf=mix(dry,green,(0.62+(patches-0.5)*0.25))*0.75;
 float growth=0.92+(rc_noise(p*1.4)-0.5)*0.06;
 vec3 col=mix(soil,turf,growth*mix(0.5,0.94,0.25));
 float straw=smoothstep(0.73,0.85,fibers)*smoothstep(0.4,0.65,rc_noise(p*7.0));
 col=mix(col,vec3(0.21,0.16,0.065),straw*0.12);
 vec2 cell=floor(p*13.0),f=fract(p*13.0)-0.5;float a=rc_hash(cell)*6.283;
 vec2 q=mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)))*f;
 float leaf=1.0-smoothstep(0.8,1.0,length(q/vec2(0.22,0.43)));
 vec3 litter=mix(vec3(0.065,0.032,0.012),vec3(0.23,0.11,0.025),rc_hash(cell+7.0));
 vec3 forest=mix(col,litter,leaf*0.35);
 forest=mix(forest,vec3(0.090,0.150,0.032),0.25);
 return mix(col,forest,weights.a)*mix(0.94,1.06,grit)*(1.0-0.22*weights.a);
}
