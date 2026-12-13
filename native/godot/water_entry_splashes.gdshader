shader_type spatial;
render_mode cull_back;
uniform sampler2D channel : filter_linear, repeat_disable;
uniform vec4 stream_bounds;
uniform float water_level;
uniform float vertical_scale;
varying float age;
uniform bool refraction_enabled=true;
uniform vec2 refraction_radius=vec2(0.0075,0.0105); // authored metres, calibrated to game droplet sizes
uniform sampler2D background : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
varying vec3 world_position;
varying float droplet_radius;
void vertex(){
 world_position=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
 droplet_radius=0.5*length(MODEL_MATRIX[0].xyz);
 age=INSTANCE_CUSTOM.r;
}
void fragment(){
 vec4 water=texture(channel,(world_position.xz-stream_bounds.xy)/stream_bounds.zw);
 float surface=(water_level-water.b*.0015+.005)*vertical_scale;
 if(water.g<=.001||world_position.y<surface)discard;
 vec3 n=normalize(NORMAL);
 float facing=clamp(abs(dot(n,normalize(VIEW))),0.0,1.0);
 float rim=pow(1.0-facing,3.0);
 // Size-dependent blend: fine mist remains white; larger beads become lenses.
 float large=smoothstep(refraction_radius.x*vertical_scale,refraction_radius.y*vertical_scale,droplet_radius);
 if(!refraction_enabled)large=0.0;
 float denominator=abs(PROJECTION_MATRIX[3][3])>0.5?1.0:max(0.05,-VERTEX.z);
 vec2 radius_uv=abs(vec2(PROJECTION_MATRIX[0][0],PROJECTION_MATRIX[1][1]))*droplet_radius/(2.0*denominator);
 vec2 bend=vec2(n.x,-n.y)*radius_uv*1.25*(1.0-facing)*large;
 vec2 sample_uv=clamp(SCREEN_UV+bend,vec2(0.001),vec2(0.999));
 // Avoid pulling a foreground actor silhouette into a droplet behind it.
 float depth=textureLod(scene_depth,sample_uv,0.0).r;
 vec4 behind=INV_PROJECTION_MATRIX*vec4(sample_uv*2.0-1.0,depth,1.0);
 if(-behind.z/max(behind.w,0.00001)<-VERTEX.z-0.002)sample_uv=SCREEN_UV;
 vec3 transmitted=textureLod(background,sample_uv,0.0).rgb;
 float reflection=0.025+0.7*rim;
 vec3 spray=mix(vec3(.52,.72,.82),vec3(.95,.99,1.0),rim);
 ALBEDO=mix(spray,vec3(.75,.9,1.0)*reflection,large);
 // Screen colour already includes lighting; do not light it a second time.
 EMISSION=mix(vec3(.035,.05,.06),transmitted*(1.0-reflection)+vec3(.10,.14,.17)*rim,large);
 METALLIC=0.0;ROUGHNESS=mix(.14,.07,large);SPECULAR=.8;
 ALPHA=(1.0-smoothstep(.6,1.0,age))*mix(.88,.85,large);
}
