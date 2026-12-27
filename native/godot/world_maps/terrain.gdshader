shader_type spatial;
render_mode diffuse_burley;
#include "source_material.gdshaderinc"
#include "type_a_material.gdshaderinc"
#include "grass_pbr.gdshaderinc"
#include "trails/trail_material.gdshaderinc"
#include "streams/water_depth.gdshaderinc"
uniform vec3 terrain_min=vec3(-5.366,-.08,-.866);
uniform vec3 terrain_extent=vec3(9.232,2.48,3.031);
uniform bool grass_enabled=true;
uniform int texture_style=0;
uniform sampler2D style_rock_texture:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
vec3 style_rock(vec3 p,vec3 n){
 vec3 weights=pow(abs(n),vec3(4.));weights/=max(dot(weights,vec3(1.)),.00001);
 return texture(style_rock_texture,p.yz/3.).rgb*weights.x+texture(style_rock_texture,p.xz/3.).rgb*weights.y+texture(style_rock_texture,p.xy/3.).rgb*weights.z;
}
uniform bool stream_enabled=false;
uniform bool submerged_rock_depth_enabled=true;
uniform sampler2D stream_rock_channel:filter_linear,repeat_disable;
uniform float stream_water_level=-.16;
uniform sampler2D stream_channel:filter_linear,repeat_disable;
uniform sampler2D stream_heights:filter_linear,repeat_disable;
uniform sampler2D stream_water_heights:filter_linear,repeat_disable;
uniform vec4 stream_bounds=vec4(0.,0.,1.,1.);
uniform bool gray_mode=false;
uniform bool grass_surface_mapping=true;
uniform float grass_detail_scale=1.7;
uniform sampler2D combat_grass_texture:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D combat_soil_texture:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform bool source_geometry=false;
uniform int filter_grid:hint_range(1,4)=4;
// Diagnostic endpoint established in Blender; affects grass coverage only.
uniform float grass_specular : hint_range(0.0,0.5) = 0.08;
uniform bool cut_edge_fade=true;
uniform float cut_grass_fade_width=.095;
uniform bool cut_edge_fringe=true;
uniform float cut_fringe_width=.22;
uniform float cut_grass_fade_softness=1.25;
uniform float cut_soil_strength=.15;
uniform bool cut_edge_ready=false;
uniform sampler2D cut_edge_distance:filter_linear,repeat_disable;
uniform vec4 cut_edge_bounds=vec4(0.,0.,1.,1.);
varying float rock_surface;
varying vec3 wp;
varying vec3 wn;
varying vec3 local_normal;
void vertex(){
 grass_camera_position=CAMERA_POSITION_WORLD;
 grass_paint_position=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 rock_surface=UV2.y;
 wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 wn=normalize(MODEL_NORMAL_MATRIX*NORMAL);
 local_normal=normalize(MODEL_NORMAL_MATRIX*(COLOR.rgb*2.-1.));
}
vec3 to_source(vec3 v){return vec3(v.x,-v.z,v.y);}
float grass_grain(vec2 uv){
 return mix(.099999994,.699999928,source_remap(source_fbm(vec3(uv.x,-uv.y,0.)*30.69999886*grass_detail_scale,2.299999952,.920000017,2.),.299999982,.799999952));
}
TypeAResult surface_grass(vec2 uv,vec3 generated,vec3 n){
 vec2 detail_uv=grass_relief_uv(uv/3.,wp,wn);
 TypeAResult result;result.color=grass_layer_color(combat_grass_texture,detail_uv);result.roughness=grass_pbr_enabled?grass_surface_roughness(detail_uv):.95;return result;
}
vec3 grass_grain_normal(vec2 uv,vec3 n,vec3 dx,vec3 dy,vec2 du,vec2 dv){
 float h=grass_grain(uv);
 float hx=grass_grain(uv+du*.1)-h;
 float hy=grass_grain(uv+dv*.1)-h;
 vec3 rx=cross(dy,n),ry=cross(n,dx);float det=dot(dx,rx);
 if(abs(det)<1e-18)return n;
 // Shallow grass micro-relief; rocks retain their authored bump unchanged.
 vec3 b=.1*abs(det)*n-.002/grass_detail_scale*sign(det)*(hx*rx+hy*ry);
 return normalize(mix(n,normalize(b),.675000012));
}
// World-anchored edge variation: clump scale plus smaller breaks.
float rock_edge_hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float rock_edge_noise(vec2 p){
 vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);
 return mix(mix(rock_edge_hash(i),rock_edge_hash(i+vec2(1.,0.)),f.x),mix(rock_edge_hash(i+vec2(0.,1.)),rock_edge_hash(i+vec2(1.,1.)),f.x),f.y)*2.-1.;
}
void fragment(){
 // Use triangle slope, not interpolated shading normals, to reject vertical grass.
 float face_up=abs(normalize(cross(dFdx(wp),dFdy(wp))).y);
 bool grass_facing=face_up>.45;
 vec2 stream_uv=(wp.xz-stream_bounds.xy)/stream_bounds.zw;
 if(stream_enabled && (rock_surface<.5 || rock_surface>1.5) && all(greaterThanEqual(stream_uv,vec2(0.))) && all(lessThanEqual(stream_uv,vec2(1.)))){
  float base=texture(stream_water_heights,stream_uv).r;
  if(wp.y<=base+.55 && texture(stream_channel,stream_uv).r>.0001)discard;
 }
 vec3 p=to_source(wp),n=normalize(to_source(wn));
 vec3 ln=source_geometry?to_source(local_normal):n;
 vec3 g=(wp-terrain_min)/max(terrain_extent,vec3(.0001));
 g=vec3(g.x,1.-g.z,g.y);
 vec3 px=dFdx(p),py=dFdy(p),nx=dFdx(n),ny=dFdy(n);
 vec3 gx=dFdx(g),gy=dFdy(g),lx=dFdx(ln),ly=dFdy(ln);
 vec2 uvx=dFdx(UV),uvy=dFdy(UV);
 vec3 c=vec3(0.),bn=vec3(0.);float rough=0.;float specular_sum=0.;
 // Textured flat turf uses hardware mip/anisotropic filtering. The costly
 // author rock supersampling remains only on surfaces that need it.
 int count=(grass_surface_mapping && grass_enabled && rock_surface<.5 && grass_facing && ln.z>=.56)?1:clamp(filter_grid,1,4);
 for(int j=0;j<count;j++){for(int i=0;i<count;i++){
  vec2 offset=(vec2(float(i),float(j))+.5)/float(count)-.5;
  vec3 sp=p+px*offset.x+py*offset.y;
  vec3 sn=normalize(n+nx*offset.x+ny*offset.y);
  bool vegetation=grass_enabled && rock_surface<.5 && grass_facing;
  float cover=vegetation?smoothstep(.45,.56,(ln+lx*offset.x+ly*offset.y).z):0.;
  // Evaluate the author's Rock graph grass branch, including its original
  // RGB curves, linear colors, roughness and shared bump height.
  // Explicit rock tags continue to exclude grass from exposed rock surfaces.
  TypeAResult stone;
  if(cover>=1.){stone.color=vec3(0.);stone.roughness=1.;}
  else if((texture_style==0 || texture_style==3))stone=type_a_material(sp,g,sn,ln,false);
  else {stone.color=style_rock(sp,sn);stone.roughness=1.;}
  TypeAResult turf;
  if(grass_surface_mapping && vegetation)turf=surface_grass(UV+uvx*offset.x+uvy*offset.y,g+gx*offset.x+gy*offset.y,sn);
  else turf=type_a_material(sp,g+gx*offset.x+gy*offset.y,sn,vec3(0.,0.,1.),true);
  c+=mix(stone.color,turf.color,cover);
  rough+=mix(stone.roughness,turf.roughness,cover);
  vec3 rock_bump=sn;
  if(cover<1. && (texture_style==0 || texture_style==3))rock_bump=type_a_bump(sp,sn,px,py,nx,ny);
  if(grass_surface_mapping && vegetation){
   vec3 grass_bump=sn;
   bn+=normalize(mix(rock_bump,grass_bump,cover));
  }else{bn+=rock_bump;}
  specular_sum+=mix(.5,grass_specular,cover);
 }}
 float samples=float(count*count);
 float rock_grass_cover=0.;
 if(cut_edge_fade && cut_edge_ready && rock_surface>1.5 && rock_surface<2.5 && grass_facing){
  vec2 mask_uv=(wp.xz-cut_edge_bounds.xy)/cut_edge_bounds.zw;
  float distance=texture(cut_edge_distance,mask_uv).r;
  if(distance<(cut_edge_fringe?.34:max(.080,cut_grass_fade_width))){
  float grass_cover=pow(1.-smoothstep(0.,cut_grass_fade_width,distance),cut_grass_fade_softness);
  if(cut_edge_fringe){
   float noise=rock_edge_noise(wp.xz*2.3)*.8+rock_edge_noise(wp.xz*11.+vec2(13.,7.))*.2;
   float irregular_distance=distance+noise*.09*smoothstep(0.,.04,distance);
   float coverage=1.-smoothstep(.01,cut_fringe_width,irregular_distance);
   float hg=grass_pbr_enabled?grass_layer_height(UV/1.5):.5+rock_edge_noise(wp.xz*35.)*.25;
   float score=2.*(coverage-.5)+(hg-.5)*2.8*4.*coverage*(1.-coverage);
   float aa=max(.04,fwidth(score)*.75);
   grass_cover=smoothstep(-aa,aa,score);
   if(coverage<=.001)grass_cover=0.;
   if(coverage>=.999)grass_cover=1.;
  }
  rock_grass_cover=grass_cover;
  float soil_cover=smoothstep(.035,.050,distance)*(1.-smoothstep(.060,.080,distance))*cut_soil_strength;
  TypeAResult edge_grass;
  if(grass_surface_mapping)edge_grass=surface_grass(UV,g,n);
  else edge_grass=type_a_material(p,g,n,vec3(0.,0.,1.),true);
  vec3 soil_weights=abs(n);soil_weights/=max(dot(soil_weights,vec3(1.)),.00001);
  float soil_detail=0.;
  if(soil_weights.z>0.){StoneResult sample_xy=type_a_planar(p.xy,0);soil_detail+=sample_xy.moss*soil_weights.z;}
  if(soil_weights.y>0.){StoneResult sample_xz=type_a_planar(p.xz,1);soil_detail+=sample_xz.moss*soil_weights.y;}
  if(soil_weights.x>0.){StoneResult sample_yz=type_a_planar(p.yz,2);soil_detail+=sample_yz.moss*soil_weights.x;}
  vec3 soil_color=texture(combat_soil_texture,UV/3.).rgb;
  c=mix(c,soil_color*samples,soil_cover);
  c=mix(c,edge_grass.color*samples,grass_cover);
  rough=mix(rough,edge_grass.roughness*samples,max(grass_cover,soil_cover));
  specular_sum=mix(specular_sum,grass_specular*samples,grass_cover);
  }
 }
 ALBEDO=gray_mode?vec3(.196):c/samples;
 ROUGHNESS=gray_mode?.95:rough/samples;
 SPECULAR=gray_mode?.5:specular_sum/samples;
 vec3 result=gray_mode?n:normalize(bn);
 NORMAL=normalize((VIEW_MATRIX*vec4(result.x,result.z,-result.y,0.)).xyz);
 if(grass_pbr_enabled && rock_surface<.5 && grass_facing && !gray_mode){
  vec2 detail_uv=grass_relief_uv(UV/3.,wp,wn);
  vec3 mapped=grass_mapped_normal(UV/3.,detail_uv,wp,wn);
  NORMAL=normalize((VIEW_MATRIX*vec4(mapped,0.)).xyz);
  AO=mix(1.,grass_layer_ao(detail_uv),grass_ao_strength);
 }
 if(cut_edge_fringe && rock_grass_cover>0. && !gray_mode){
  vec3 cap_grass_normal=normalize(wn);
  float cap_ao=1.;
  if(grass_pbr_enabled){
   vec2 uv=grass_relief_uv(UV/3.,wp,wn);
   cap_grass_normal=grass_mapped_normal(UV/3.,uv,wp,wn);
   cap_ao=mix(1.,grass_layer_ao(uv),grass_ao_strength);
  }
  NORMAL=normalize(mix(NORMAL,normalize((VIEW_MATRIX*vec4(cap_grass_normal,0.)).xyz),rock_grass_cover));
  AO=mix(AO,cap_ao,rock_grass_cover);
 }
 if(rock_surface<.5 && grass_facing && !gray_mode)terrain_stack(UV,wp,wn,VIEW_MATRIX,1.,ALBEDO,NORMAL,ROUGHNESS,AO,SPECULAR);
 if(trails_enabled && rock_surface<.5 && grass_facing && !gray_mode){
  float weight=trail_weight(wp,UV);
  vec2 dirt_uv=UV/1.5;
  vec3 mapped=normalize(grass_uv_frame(dirt_uv,wp,wn)*(texture(trail_normal,dirt_uv).rgb*2.-1.));
  ALBEDO=mix(ALBEDO,texture(trail_albedo,dirt_uv).rgb,weight);
  NORMAL=normalize(mix(NORMAL,normalize((VIEW_MATRIX*vec4(mapped,0.)).xyz),weight));
  ROUGHNESS=mix(ROUGHNESS,.95,weight);
  SPECULAR=mix(SPECULAR,.25,weight);
  AO=mix(AO,mix(1.,texture(trail_ao,dirt_uv).r,.35),weight);
 }

 if(stream_enabled && submerged_rock_depth_enabled && rock_surface>=.5 && !gray_mode && all(greaterThanEqual(stream_uv,vec2(0.))) && all(lessThanEqual(stream_uv,vec2(1.)))){
  vec4 channel_state=texture(stream_rock_channel,stream_uv);
  float level=stream_water_level-channel_state.b*.0015;
  // Excavation remains available underneath masked rock footprints.
  if(channel_state.r+level>.001){
   float surface_y=texture(stream_water_heights,stream_uv).r+level+.005;
   float depth=max(surface_y-wp.y,0.);
   if(depth>0.){
    float transmission=exp(-.55*depth/.15); // .15 world units per foot.
    float entry=smoothstep(0.,.0125,depth); // One-inch waterline transition.
    vec3 tint=mix(vec3(1.),water_depth_multiplier(depth/.4921259843),entry);
    ALBEDO*=tint*transmission;
    EMISSION+=vec3(.008,.018,.024)*(1.-transmission);
    SPECULAR*=transmission;
    ROUGHNESS=mix(1.,ROUGHNESS,transmission);
   }
  }
 }

}







