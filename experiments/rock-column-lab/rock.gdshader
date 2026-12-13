shader_type spatial;
uniform sampler2D granite : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D crevices : filter_linear_mipmap, repeat_disable;
uniform float crevice_darkness : hint_range(0.0,1.0) = 0.6;
uniform bool force_grass = false;
uniform bool explicit_top_mask = false;
uniform bool geometric_projection = false;
uniform bool use_baked_crevices = true;
uniform bool grass_enabled = true;
varying vec3 world_pos;
varying vec3 world_normal;
void vertex() {
 world_pos=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
 world_normal=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment() {
 vec3 n=normalize(world_normal);
 vec3 face_n=normalize(cross(dFdx(world_pos),dFdy(world_pos)));
 face_n*=dot(face_n,n)<0.0?-1.0:1.0;
 vec3 projection_n=geometric_projection?face_n:n;
 vec3 weights=pow(abs(projection_n),vec3(4.0)); weights/=max(dot(weights,vec3(1.0)),0.001);
 vec3 stone=texture(granite,world_pos.zy/1.8).rgb*weights.x+texture(granite,world_pos.xz/1.8).rgb*weights.y+texture(granite,world_pos.xy/1.8).rgb*weights.z;
 // Use actual face slope for material coverage.
 if(force_grass) { NORMAL=normalize((VIEW_MATRIX*vec4(n,0.0)).xyz); }
 float top=grass_enabled?(force_grass?1.0:(explicit_top_mask?UV2.x:smoothstep(0.65,0.9,face_n.y))):0.0;
 vec2 baked_crevices=use_baked_crevices?texture(crevices,UV).rg:vec2(0.0);
 float recess=clamp(baked_crevices.r*0.65+baked_crevices.g*0.55+COLOR.r*0.4,0.0,1.0);
 stone*=1.0-crevice_darkness*recess*0.85;
 ALBEDO=mix(stone,texture(grass,world_pos.xz/3.0).rgb,top);
 ROUGHNESS=0.95;
}
