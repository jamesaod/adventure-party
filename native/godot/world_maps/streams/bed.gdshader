shader_type spatial;
#include "res://world_maps/streams/water_depth.gdshaderinc"
#include "res://world_maps/grass_pbr.gdshaderinc"
#include "res://world_maps/trails/trail_material.gdshaderinc"
uniform sampler2D soil:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D grass:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D channel:filter_linear,repeat_disable;
uniform vec4 stream_bounds;
uniform float grass_specular=.08;
uniform float authored_to_world=0.4921259843;
uniform int filter_grid=4;
uniform bool bank_fringe_enabled=true;
float bank_noise(vec2 p){
 return sin(p.x*5.1+sin(p.y*3.7))*sin(p.y*4.3+sin(p.x*2.9))*.75+sin(p.x*19.3+p.y*13.1)*sin(p.y*17.7-p.x*11.9)*.25;
}
float bank_mud_weight(vec2 state,float wear,vec2 uv,vec2 position){
 // Preserve wet soil and submerged shading exactly; alter only dry-bank blending.
 if(!bank_fringe_enabled || state.g>0. || wear<=.001 || wear>=.999)return wear;
 float hg=grass_pbr_enabled?grass_layer_height(uv*GRASS_TEXTURE_REPEAT):.5;
 float band=4.*wear*(1.-wear);
 float score=2.*(wear-.5)+((.5-hg)*2.8+bank_noise(position)*.65)*band;
 float aa=max(.04,fwidth(score)*.75);
 return smoothstep(-aa,aa,score);
}
vec3 filtered_color(sampler2D tex,vec2 uv){
 vec3 color=vec3(0.);vec2 dx=dFdx(uv),dy=dFdy(uv);int count=clamp(filter_grid,1,4);
 for(int j=0;j<count;j++)for(int i=0;i<count;i++){
  vec2 offset=(vec2(float(i),float(j))+.5)/float(count)-.5;
  color+=texture(tex,uv+dx*offset.x+dy*offset.y).rgb;
 }
 return color/float(count*count);
}
varying vec2 world_xz;
varying vec3 grass_world_position;
varying vec3 grass_world_normal;
void vertex(){
 grass_paint_position=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;grass_camera_position=CAMERA_POSITION_WORLD;world_xz=VERTEX.xz;grass_world_position=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;grass_world_normal=MODEL_NORMAL_MATRIX*NORMAL;}
void fragment(){
 vec2 state=texture(channel,(world_xz-stream_bounds.xy)/stream_bounds.zw).rg/authored_to_world;
 // Same permanent stream wetness and submerged-bed absorption as outdoor_ground.gdshader.
 float wear=max(smoothstep(0.,.14,state.r),smoothstep(0.,.02,state.g));
 float mud=bank_mud_weight(state,wear,UV,world_xz);
 vec3 soil_color=filtered_color(soil,UV);
 vec3 wet_soil=soil_color*(1.-wear*.36);
 wet_soil=mix(wet_soil,wet_soil*vec3(.84,.78,.66),smoothstep(.55,.95,wear)*.25);
 vec2 detail_uv=mix(grass_relief_uv(UV,grass_world_position,grass_world_normal),grass_pbr_enabled?UV*GRASS_TEXTURE_REPEAT:UV,mud);
 ALBEDO=mix(grass_layer_color(grass,detail_uv),wet_soil,mud);
 ALBEDO=mix(ALBEDO,wet_soil*.45*water_depth_multiplier(state.g),smoothstep(0.,.02,state.g));
 ROUGHNESS=.95;SPECULAR=mix(grass_specular,.5,mud);
 if(grass_pbr_enabled){
  ROUGHNESS=mix(grass_surface_roughness(detail_uv),.95,mud);
  vec3 mapped=grass_mapped_normal(UV,detail_uv,grass_world_position,grass_world_normal);
  NORMAL=normalize((VIEW_MATRIX*vec4(normalize(mix(mapped,normalize(grass_world_normal),mud)),0.)).xyz);
  AO=mix(1.,grass_layer_ao(detail_uv),grass_ao_strength*(1.-mud));
 }
 terrain_stack(UV*3.,grass_world_position,grass_world_normal,VIEW_MATRIX,1.-mud,ALBEDO,NORMAL,ROUGHNESS,AO,SPECULAR);
 // Trail replaces only the dry vegetation share; wet mud and water remain intact.
 if(trails_enabled && state.g<=.0005 && mud<1.){
  float weight=trail_weight(grass_world_position,UV*3.)*(1.-mud);
  vec2 dirt_uv=UV*2.;
  vec3 mapped=normalize(grass_uv_frame(dirt_uv,grass_world_position,grass_world_normal)*(texture(trail_normal,dirt_uv).rgb*2.-1.));
  ALBEDO=mix(ALBEDO,texture(trail_albedo,dirt_uv).rgb,weight);
  NORMAL=normalize(mix(NORMAL,normalize((VIEW_MATRIX*vec4(mapped,0.)).xyz),weight));
  ROUGHNESS=mix(ROUGHNESS,.95,weight);SPECULAR=mix(SPECULAR,.25,weight);
  AO=mix(AO,mix(1.,texture(trail_ao,dirt_uv).r,.35),weight);
 }

}
