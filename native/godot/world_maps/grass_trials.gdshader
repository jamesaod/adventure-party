shader_type spatial;
render_mode cull_disabled, diffuse_burley;
#include "source_material.gdshaderinc"
#include "type_a_material.gdshaderinc"
uniform float grass_detail_scale=1.7;
#include "grass_surface.gdshaderinc"
uniform vec3 terrain_min;
uniform vec3 terrain_extent;
uniform vec3 root_normal=vec3(0,1,0);
uniform int trial_mode=1;
varying vec3 root_world;
varying vec2 root_uv;
varying float layer_height;
void vertex(){
 if(trial_mode==3){
  root_world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
  layer_height=INSTANCE_CUSTOM.x;
  VERTEX.y+=layer_height;
  root_uv=UV;
 }else{
  root_world=MODEL_MATRIX[3].xyz;
  root_uv=INSTANCE_CUSTOM.xy;
  layer_height=0.;
 }
}
float hash2(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
void fragment(){
 if(trial_mode==2){
  float x=UV.x*7.;float id=floor(x);float y=UV.y;
  float h=.65+.35*hash2(vec2(id,7.));
  float center=.5+.16*sin(y*2.+id*2.3)*y;
  float width=.28*(1.-y/h);
  if(y>h || abs(fract(x)-center)>width)discard;
 }
 if(trial_mode==3){
  vec2 cells=root_uv/.035;vec2 id=floor(cells);vec2 q=fract(cells);
  vec2 center=vec2(.25+.5*hash2(id),.25+.5*hash2(id+17.));
  float h=.035+.045*hash2(id+31.);
  float radius=.28*(1.-layer_height/h);
  if(layer_height>h || length(q-center)>radius)discard;
 }
 vec3 g=(root_world-terrain_min)/max(terrain_extent,vec3(.0001));g=vec3(g.x,1.-g.z,g.y);
 vec3 n=vec3(root_normal.x,-root_normal.z,root_normal.y);
 vec3 matched=vec3(0.);
 float footprint=trial_mode==1?.09:(trial_mode==2?.15:.035);
 for(int j=0;j<4;j++){for(int i=0;i<4;i++){
  vec2 offset=(vec2(float(i),float(j))+.5)/4.-.5;
  TypeAResult turf=surface_grass(root_uv+offset*footprint,g,n);
  matched+=turf.color;
 }}
 ALBEDO=matched/16.;ROUGHNESS=.800000072;SPECULAR=0.;
 // Match ground lighting at the roots; shape remains world-up on ramps.
 NORMAL=normalize((VIEW_MATRIX*vec4(root_normal,0.)).xyz);
}
