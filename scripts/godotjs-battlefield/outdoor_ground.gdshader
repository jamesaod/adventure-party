shader_type spatial;
#include "res://snow_surface.gdshaderinc"
render_mode cull_disabled;
#include "res://hex_surface_trial.gdshaderinc"
#include "res://water_depth.gdshaderinc"
#include "res://restored_cover_ground.gdshaderinc"
uniform sampler2D grass : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D soil : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 stream_bounds=vec4(-64.0,-64.0,128.0,128.0);
uniform sampler2D channel : filter_linear, repeat_disable;
uniform sampler2D wear_map : filter_linear, repeat_disable;
uniform int profile=0;
uniform bool textured_grass=false;
uniform sampler2D textured_grass_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D textured_grass_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float textured_grass_scale=3.0;
uniform float textured_grass_relief=0.8;
uniform float rain_wetness=0.0;
uniform float basin_water=0.0;
uniform sampler2D field_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D field_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D field_roughness : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D litter_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D litter_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D litter_roughness : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D canopy_map : filter_linear, repeat_disable;
global uniform float snow_light_normalization;
global uniform vec3 snow_ambient_irradiance;
uniform sampler2D snow_grain_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float snow_surface_detail=1.0;
uniform float snow_disturbance_darkening=0.5;
// Reuse only the fine luminance of the accepted pattern; grass density is irrelevant.
float snow_fibers(vec2 world,float coverage){
 vec2 pixel=fwidth(world);float visibility=1.0-smoothstep(0.008,0.025,max(pixel.x,pixel.y));
 if(coverage<=0.0||visibility<=0.0||snow_surface_detail<=0.0)return 0.0;
 vec3 fine=texture(snow_grain_texture,world/3.0).rgb;
 vec3 broad=textureLod(snow_grain_texture,world/3.0,5.0).rgb;
 return clamp(dot(fine-broad,vec3(0.2126,0.7152,0.0722))*4.0,-1.0,1.0)*visibility*snow_surface_detail;
}
uniform bool mud_enabled=false;
uniform bool mud_patch=false;
uniform sampler2D mud_pages : filter_nearest, repeat_disable;
uniform sampler2D mud_impressions : filter_linear, repeat_disable;
uniform vec2 mud_origin;
float mud_height(vec2 uv){vec2 m=texture(mud_impressions,uv).rg;return -.020*m.r+.006*m.g;}
varying vec2 ground_position;
// Diagnostic only: reproduce the rejected extra sun-normal response for A/B tests.
// combat-webgl.mjs uses snow normals inside combatLight (local emitters),
// not for daylight. Native outdoor currently has only the directional sun.
uniform float track_normal_test=0.0;
// Source terrain lift is 35 / 3.5 pixels per authored height unit.
// Ground calibration is 64 source pixels per 1.5 native hex spacing.
// Divide out camera foreshortening to retain that screen-space lift.
// This is independent of zoom; accumulation and contact depths are untouched.
uniform bool source_snow_projection=true;
void vertex(){
 ground_position=VERTEX.xz;
 if(textured_grass){
  TANGENT=normalize(vec3(1.0,-NORMAL.x/max(NORMAL.y,0.01),0.0));
  BINORMAL=normalize(cross(TANGENT,NORMAL));
 }
 if(mud_patch)VERTEX.y+=mud_height((VERTEX.xz-mud_origin)/4.0);
vec3 view_up=(VIEW_MATRIX*vec4(0.0,1.0,0.0,0.0)).xyz;
 float snow_scale=source_snow_projection?(35.0/3.5)*(1.5/64.0)/max(0.01,length(view_up.xy)):0.4921259843;
 VERTEX.y+=snow_height(VERTEX.xz)*snow_scale;
}
void fragment(){
 if(mud_enabled&&!mud_patch&&texture(mud_pages,(ground_position+64.)/128.).r>.5)discard;
 vec2 state=texture(channel,(ground_position-stream_bounds.xy)/stream_bounds.zw).rg;
 float bank_wetness=max(smoothstep(0.0,0.14,state.r),smoothstep(0.0,0.02,state.g));
 float wear=bank_wetness;
 wear=max(wear,texture(wear_map,(ground_position+64.0)/128.0).r);
 vec3 soil_color=texture(soil,ground_position/3.0).rgb;
 vec3 dry_ground=mix(texture(grass,ground_position/3.0).rgb,soil_color,wear);
 // Permanent stream wetness uses the browser bank mask, independent of rainfall.
 float wet=max(bank_wetness,rain_wetness);
 vec3 wet_soil=soil_color*(1.0-wet*0.36);
 wet_soil=mix(wet_soil,wet_soil*vec3(0.84,0.78,0.66),smoothstep(0.55,0.95,wet)*0.25);
 ALBEDO=mix(texture(grass,ground_position/3.0).rgb,wet_soil,wear);
 // Preserve bed detail and use the same linear absorption as submerged actors.
 float pool=smoothstep(0.0,0.02,state.g);
 vec3 wet_bed=wet_soil*0.45*water_depth_multiplier(state.g);
 ALBEDO=mix(ALBEDO,wet_bed,pool);
 ROUGHNESS=0.95;
 if(profile>0){
  // Two authored ground materials; leaf litter follows tree sites, not live shadows.
  float cover=profile==3?texture(canopy_map,(ground_position+64.0)/128.0).r:0.0;
  vec2 field_uv=ground_position/1.5;
  vec2 litter_uv=ground_position/1.125;
  vec3 field_base=mix(texture(field_color,field_uv).rgb,texture(grass,ground_position/3.0).rgb,0.55);
  vec3 base=mix(field_base,texture(litter_color,litter_uv).rgb,cover);
  ALBEDO=mix(base,ALBEDO,wear);
  vec3 n=mix(texture(field_normal,field_uv).rgb,texture(litter_normal,litter_uv).rgb,cover);
  NORMAL_MAP=mix(n,vec3(0.5,0.5,1.0),wear);
  NORMAL_MAP_DEPTH=0.65;
  ROUGHNESS=mix(mix(texture(field_roughness,field_uv).r,texture(litter_roughness,litter_uv).r,cover),0.95,wear);
 }
 if(textured_grass){
  vec2 grass_uv=ground_position/max(textured_grass_scale,0.25);
  float grass_cover=(1.0-wear)*(1.0-pool);
  ALBEDO=mix(ALBEDO,texture(textured_grass_color,grass_uv).rgb,grass_cover);
  NORMAL_MAP=mix(vec3(0.5,0.5,1.0),texture(textured_grass_normal,grass_uv).rgb,grass_cover);
  float distant=1.0-smoothstep(0.015,0.06,max(fwidth(grass_uv.x),fwidth(grass_uv.y)));
  NORMAL_MAP_DEPTH=textured_grass_relief*distant;
  ROUGHNESS=mix(ROUGHNESS,0.95,grass_cover);
 }
 if(hex_trial){
  // Reuse the existing bare-patch soil, world UV scale and wet response.
  float bare=hex_bare(ground_position)*(1.0-pool);
  ALBEDO=mix(ALBEDO,wet_soil,bare);
  NORMAL_MAP=mix(NORMAL_MAP,vec3(0.5,0.5,1.0),bare);
  ROUGHNESS=mix(ROUGHNESS,0.95,bare);
 }
 if(restored_cover){
  vec2 uv=(ground_position-vec2(-35.0,-12.2057714))/40.0;
  float border=min(min(uv.x,uv.y),min(1.0-uv.x,1.0-uv.y));
  float blend=smoothstep(0.0,0.025,border)*(1.0-smoothstep(0.18,0.35,wear));
  vec4 weights=texture(cover_weights,uv);
  vec2 p=ground_position/0.4921259843;float grit=rc_height(p);
  ALBEDO=mix(ALBEDO,rc_ground(p,weights),blend);
  vec3 n=normalize(vec3(-(rc_height(p+vec2(0.008,0))-grit)*1.3,-(rc_height(p+vec2(0,0.008))-grit)*1.3,1.0))*0.5+0.5;
  NORMAL_MAP=mix(vec3(0.5,0.5,1.0),n,blend);
  AO=mix(1.0,mix(0.7,1.0,grit),blend);
  ROUGHNESS=mix(ROUGHNESS,mix(0.96,0.76,weights.b),blend);
 }
 // Source basin mask and optical threshold; permanent stream remains independent.
 float depth=texture(wear_map,(ground_position+64.0)/128.0).g*0.1524;
 if(mud_patch){
  vec2 uv=(ground_position-mud_origin)/4.;vec2 m=texture(mud_impressions,uv).rg;
  ALBEDO*=1.-m.r*.52+m.g*.18;
  AO*=1.-m.r*.25;
  vec2 texel=1./vec2(textureSize(mud_impressions,0));
  float dx=(mud_height(uv+vec2(texel.x,0))-mud_height(uv-vec2(texel.x,0)))/(8.*texel.x);
  float dz=(mud_height(uv+vec2(0,texel.y))-mud_height(uv-vec2(0,texel.y)))/(8.*texel.y);
  NORMAL=normalize(NORMAL+(VIEW_MATRIX*vec4(-dx,0.,-dz,0.)).xyz);
 }
 float water=max(0.0,basin_water-0.1524+depth);
 float edge=max(0.0055,fwidth(water)*0.75);
 float puddle=smoothstep(0.0065-edge,0.0065+edge,water)*smoothstep(0.0,0.002,water)*(1.0-bank_wetness);
 ALBEDO=mix(ALBEDO,mix(wet_soil*0.65,pow(vec3(0.25,0.29,0.28),vec3(2.2)),0.38)+pow(vec3(0.035,0.042,0.045),vec3(2.2)),puddle);
 ROUGHNESS=mix(ROUGHNESS,0.18,puddle);
 // Port of combat-webgl snow coats, bounded slope and compacted-track tint.
 vec2 sd=snow_bounds.zw/vec2(textureSize(ground_snow,0));
 vec2 slope=vec2(snow_height(ground_position+vec2(sd.x,0))-snow_height(ground_position-vec2(sd.x,0)),snow_height(ground_position+vec2(0,sd.y))-snow_height(ground_position-vec2(0,sd.y)));
 vec4 raw=snow_at(ground_position);
 float snow_layers=snow_effective_depth(ground_position)/0.1524;
 // Manual uniform test depth uses the same thin/powder/height composition.
 vec3 layers=vec3(clamp(snow_layers,0.0,1.0),clamp(snow_layers-1.0,0.0,1.0),clamp(snow_layers-2.0,0.0,1.0));
 layers=vec3(smoothstep(0.015,0.34,raw.r),smoothstep(0.015,0.34,raw.g+raw.b),raw.b);
 float thin=0.62*layers.r;
 float target=mix(0.82,1.0,smoothstep(0.0,1.0,layers.b));
 float powder=clamp((target-thin)/max(0.0001,1.0-thin),0.0,1.0)*layers.g;
 if(snow_baseline_trial){thin=0.0;powder=clamp(snow_effective_depth(ground_position)/0.0508,0.0,1.0);}
 ALBEDO=mix(ALBEDO,vec3(0.754,0.775,0.796)/snow_light_normalization,thin);
 ALBEDO=mix(ALBEDO,mix(vec3(0.902,0.916,0.930),vec3(0.88,0.92,0.96),smoothstep(0.0,1.0,layers.b))/snow_light_normalization,powder);
 float mask=thin+(1.0-thin)*powder;
 ALBEDO*=1.0+snow_fibers(ground_position,mask)*0.10*mask;
 // Snow receives cool sky fill; real shadow maps remove the direct sun.
 // This leaves bare ground and the standard direct/specular lighting intact.
 IRRADIANCE=vec4(snow_ambient_irradiance,mask);
 NORMAL_MAP_DEPTH*=1.0-mask;
 // Displaced snow uses the same sun and sky as tree/actor shadows. No painted blue.
 vec3 view_up_fragment=(VIEW_MATRIX*vec4(0.0,1.0,0.0,0.0)).xyz;
 float lift_scale=source_snow_projection?(35.0/3.5)*(1.5/64.0)/max(0.01,length(view_up_fragment.xy)):0.4921259843;
 vec3 terrain_normal=(INV_VIEW_MATRIX*vec4(NORMAL,0.0)).xyz;
 vec2 gradient=slope/(2.0*sd)*lift_scale;
 vec3 displaced_normal=normalize(vec3(terrain_normal.x-gradient.x*terrain_normal.y,terrain_normal.y,terrain_normal.z-gradient.y*terrain_normal.y));
 NORMAL=normalize(mix(NORMAL,(VIEW_MATRIX*vec4(displaced_normal,0.0)).xyz,mask));
 ROUGHNESS=mix(ROUGHNESS,0.92,mask);
}

