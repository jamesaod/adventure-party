shader_type spatial;
varying vec3 timber;
varying float seed;
void vertex(){
 timber=VERTEX;
 seed=float(INSTANCE_ID)*17.71;
}
float hash(vec2 p){
 return fract(sin(dot(p,vec2(12.9898,78.233)))*43758.5453);
}
float grain(vec2 p){
 vec2 i=floor(p), f=smoothstep(vec2(0.),vec2(1.),fract(p));
 return mix(mix(hash(i),hash(i+vec2(1.,0.)),f.x),mix(hash(i+vec2(0.,1.)),hash(i+vec2(1.)),f.x),f.y);
}
void fragment(){
 vec2 uv=vec2(timber.x,timber.z+timber.y)+seed*.013;
 uv.y+=.12*grain(uv*vec2(4.,2.));
 float g=grain(uv*vec2(7.,39.))+.45*grain(uv*vec2(27.,87.));
 float seam=smoothstep(.46,.5,abs(timber.z));
 ALBEDO=COLOR.rgb*(.53+.63*g)*(1.-.63*seam);
 ROUGHNESS=.89;
}
