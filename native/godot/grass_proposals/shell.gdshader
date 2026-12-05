shader_type spatial;
render_mode cull_disabled;
uniform float level=0.0;
float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
void fragment(){
 vec2 p=UV*80.0;vec2 cell=floor(p);float r=hash(cell);
 float height=0.5+0.5*r;
 vec2 center=vec2(0.25+hash(cell+3.0)*0.5,0.25+hash(cell+8.0)*0.5);
 float radius=0.38*(1.0-level/height);
 if(level>height||distance(fract(p),center)>radius)discard;
 ALBEDO=mix(vec3(0.16,0.27,0.065),vec3(0.30,0.43,0.12),r)*mix(0.65,1.12,level);
 ALBEDO=pow(ALBEDO,vec3(2.2));
 ROUGHNESS=0.95;SPECULAR=0.08;
}
