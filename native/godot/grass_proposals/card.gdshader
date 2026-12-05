shader_type spatial;
render_mode cull_disabled;
uniform sampler2D atlas : source_color,filter_linear_mipmap_anisotropic;
void fragment(){
 vec4 c=texture(atlas,UV);ALBEDO=c.rgb*COLOR.rgb;ALPHA=c.a;ALPHA_SCISSOR_THRESHOLD=0.5;
 NORMAL=normalize(mix(FRONT_FACING?NORMAL:-NORMAL,normalize((VIEW_MATRIX*vec4(0,1,0,0)).xyz),0.35));
 ROUGHNESS=0.95;SPECULAR=0.08;
}
