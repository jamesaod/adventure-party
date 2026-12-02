shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// Original placement seed and coverage field, uploaded once per clump.
uniform sampler2D unit_clearance : filter_linear, repeat_disable;
varying vec2 clump_style;
varying float clearance;
void vertex(){
 clump_style=INSTANCE_CUSTOM.rg;
 vec3 world=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
 clearance=texture(unit_clearance,(world.xz+64.0)/128.0).r;
 VERTEX.y*=1.0-clearance;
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
 // Browser palette is display-referred; native albedo is linear.
 ALBEDO=pow(max(color,vec3(0.0)),vec3(2.2));
 // Thin blades are lit on their visible side; roots remain visually anchored.
 vec3 face_normal=FRONT_FACING?NORMAL:-NORMAL;
 // Broad upward leaf response avoids near-black vertical faces.
 vec3 up_normal=normalize((VIEW_MATRIX*vec4(0.0,1.0,0.0,0.0)).xyz);
 NORMAL=normalize(mix(face_normal,up_normal,0.45));
 ROUGHNESS=1.0;
 SPECULAR=0.0;
 AO=mix(0.9,1.0,smoothstep(0.0,0.65,UV.y));
}
