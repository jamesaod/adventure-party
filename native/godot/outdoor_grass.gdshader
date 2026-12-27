shader_type spatial;
#include "res://meadow_tint.gdshaderinc"
#include "res://rain_basin.gdshaderinc"
#include "res://snow_surface.gdshaderinc"
varying vec2 snow_position;
varying float submerged;
render_mode cull_disabled, diffuse_burley;
#include "res://wind.gdshaderinc"
uniform float grass_height=1.0;
global uniform bool grass_snow_empty;
// Original placement seed and coverage field, uploaded once per clump.
uniform int profile=0;
varying vec2 clump_style;
uniform sampler2D turf_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D turf_gain : filter_linear, repeat_enable;
varying flat vec3 clump_tint;
// Original grass instances are orthogonal yaw + independent axis scale (no shear).
vec3 grass_world_direction_to_local(mat4 model,vec3 direction){
 vec3 x=model[0].xyz,y=model[1].xyz,z=model[2].xyz;
 return vec3(dot(x,direction)/dot(x,x),dot(y,direction)/dot(y,y),dot(z,direction)/dot(z,z));
}
void vertex(){snow_position=MODEL_MATRIX[3].xz;
 clump_style=INSTANCE_CUSTOM.rg;
 // Match the ground repeat and average a 64-texel patch around the root.
 vec2 turf_uv=snow_position/3.0;
 clump_tint=textureLod(turf_albedo,turf_uv,6.0).rgb*textureLod(turf_gain,turf_uv,0.0).r*meadow_tint(snow_position);
 vec3 world=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;


 VERTEX.y*=grass_height;
 submerged=0.;
 if(basin_water>0.){
  float water=basin_depth(snow_position);
  if(water>0.){
   float height=VERTEX.y*length(MODEL_MATRIX[1].xyz);
   submerged=max(0.,water-height/.4921259843)*(1.-basin_bank(snow_position));
  }
 }

 if(!grass_snow_empty)VERTEX=snow_press(VERTEX,snow_position,UV.y);
 vec3 wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
 VERTEX+=grass_world_direction_to_local(MODEL_MATRIX,grass_wind(wp,clamp(VERTEX.y/0.72,0.0,2.0),TIME));
}
void fragment(){

 float seed=clump_style.x;
 float field=clamp(clump_style.y,0.0,1.0);
 vec3 green=mix(vec3(0.27,0.36,0.10),vec3(0.40,0.50,0.16),field);
 vec3 color=mix(green,vec3(0.48,0.42,0.21),smoothstep(0.60,0.90,seed)*0.82*0.4);
 color*=vec3(235.0/255.0,254.0/255.0,1.0);
 color*=mix(0.82,1.06,smoothstep(0.0,0.9,UV.y));
 color*=mix(0.92,1.12,smoothstep(0.0,0.85,UV.y));
 float ridge=1.0-smoothstep(0.025,0.23,abs(UV.x-0.5));
 color*=0.96+0.08*ridge;
 color+=vec3(0.018,0.020,0.006)*smoothstep(0.72,1.0,UV.y);
 if(profile>0)color=mix(color,vec3(0.34,0.42,0.18),0.25);
 // Browser palette is display-referred; native albedo is linear.
 ALBEDO=pow(max(color,vec3(0.0)),vec3(2.2));
 if(profile==0){
  float tone=mix(.84,1.16,smoothstep(0.,1.,UV.y))*(.96+.08*seed);
  ALBEDO=clump_tint*tone;
 }
 ALBEDO=basin_color(ALBEDO,submerged,smoothstep(.0,.012,submerged));
 // Thin blades are lit on their visible side; roots remain visually anchored.
 vec3 face_normal=FRONT_FACING?NORMAL:-NORMAL;
 // Broad upward leaf response avoids near-black vertical faces.
 vec3 up_normal=normalize((VIEW_MATRIX*vec4(0.0,1.0,0.0,0.0)).xyz);
 NORMAL=normalize(mix(face_normal,up_normal,0.84));
 ROUGHNESS=1.0;
 SPECULAR=0.0;
 AO=mix(0.9,1.0,smoothstep(0.0,0.65,UV.y));
 if(!grass_snow_empty){float coat=snow_cover_at(snow_position);ALBEDO=mix(ALBEDO,vec3(0.78,0.83,0.88),coat*0.85);}
}
