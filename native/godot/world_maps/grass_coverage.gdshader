shader_type spatial;
render_mode cull_disabled, diffuse_burley, alpha_to_coverage;
uniform sampler2D grass_texture:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform bool cards_only=false;
void fragment(){
 vec4 tex=texture(grass_texture,UV);
 ALBEDO=cards_only?vec3(.35):tex.rgb*.5;
 ROUGHNESS=.5;
 SPECULAR=.5;
 ALPHA=cards_only?1.:tex.a;
 ALPHA_SCISSOR_THRESHOLD=.5;
 ALPHA_ANTIALIASING_EDGE=.2;
 ALPHA_TEXTURE_COORDINATE=UV*vec2(textureSize(grass_texture,0));
 if(!FRONT_FACING){NORMAL=-NORMAL;}
}
