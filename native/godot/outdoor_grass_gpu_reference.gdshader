shader_type spatial;
#include "res://grass_contact_uv.gdshaderinc"
varying float trail_pressure;
#include "res://grass_trail_gpu_reference.gdshaderinc"
#include "res://snow_surface.gdshaderinc"
varying vec2 snow_position;
render_mode cull_disabled, diffuse_burley;
#include "res://wind.gdshaderinc"
uniform float grass_height=1.0;
// Original placement seed and coverage field, uploaded once per clump.
uniform sampler2D unit_clearance : filter_linear, repeat_disable;
uniform int profile=0;
varying vec2 clump_style;
varying float clearance;
void vertex(){snow_position=MODEL_MATRIX[3].xz;
 clump_style=INSTANCE_CUSTOM.rg;
 vec3 world=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
 vec4 trail=texture(unit_clearance,grass_contact_uv((MODEL_MATRIX[3].xz+64.0)/128.0));
 clearance=trail.r;trail_pressure=trail.g;
 VERTEX.y*=grass_height*(1.0-clearance);
 VERTEX=grass_trail_bend(VERTEX,MODEL_MATRIX,trail);
 VERTEX=snow_press(VERTEX,snow_position,UV.y);
 vec3 wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
 VERTEX+=(inverse(MODEL_MATRIX)*vec4(grass_wind(wp,clamp(VERTEX.y/0.72,0.0,2.0),TIME),0.0)).xyz;
}
void fragment(){
 if(clearance>0.95)discard;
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
 // Thin blades are lit on their visible side; roots remain visually anchored.
 vec3 face_normal=FRONT_FACING?NORMAL:-NORMAL;
 // Broad upward leaf response avoids near-black vertical faces.
 vec3 up_normal=normalize((VIEW_MATRIX*vec4(0.0,1.0,0.0,0.0)).xyz);
 NORMAL=normalize(mix(face_normal,up_normal,0.45));
 ALBEDO*=1.0-trail_pressure*.22;ROUGHNESS=1.0;
 SPECULAR=0.0;
 AO=mix(0.9,1.0,smoothstep(0.0,0.65,UV.y));
 vec4 snow_state=snow_at(snow_position);float coat=snow_cover_at(snow_position);ALBEDO=mix(ALBEDO,vec3(0.78,0.83,0.88),coat*0.85);
}
