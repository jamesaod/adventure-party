shader_type spatial;
render_mode cull_disabled;
uniform sampler2D positions : filter_nearest, repeat_disable;
uniform sampler2D normals : filter_nearest, repeat_disable;
uniform vec2 texture_size=vec2(1024.0,224.0);
uniform float rows=7.0;
uniform sampler2D channel : filter_linear, repeat_disable;
uniform vec4 stream_bounds;
uniform float water_level;
uniform float vertical_scale;
varying vec3 world_position;
varying float fade;
void vertex(){
 float index=UV2.x;
 vec2 pixel=vec2(mod(index,texture_size.x),floor(index/texture_size.x)+floor(INSTANCE_CUSTOM.x)*rows);
 vec2 uv=(pixel+vec2(0.5))/texture_size;
 VERTEX=texture(positions,uv).xyz;
 VERTEX.xz-=INSTANCE_CUSTOM.zw;
 NORMAL=normalize(texture(normals,uv).xyz);
 world_position=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
 fade=INSTANCE_CUSTOM.y;
}
void fragment(){
 vec4 water=texture(channel,(world_position.xz-stream_bounds.xy)/stream_bounds.zw);
 float surface=(water_level-water.b*0.0015+0.005)*vertical_scale;
 if(water.g<0.003||world_position.y<surface)discard;
 float fresnel=pow(1.0-clamp(abs(dot(normalize(NORMAL),normalize(VIEW))),0.0,1.0),5.0);
 ALBEDO=vec3(0.095,0.16,0.19);
 METALLIC=0.0;ROUGHNESS=0.15;SPECULAR=0.65;
 ALPHA=(0.26+0.64*fresnel)*fade;
}
