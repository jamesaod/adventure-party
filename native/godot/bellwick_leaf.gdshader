shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
uniform sampler2D leaves : filter_linear_mipmap;
varying vec3 wp;
void vertex(){wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
 vec4 leaf=texture(leaves,UV);
 if(leaf.a<.41) discard;
 ALBEDO=pow(COLOR.rgb,vec3(2.2))*leaf.r;
 NORMAL=normalize((VIEW_MATRIX*vec4(0.,1.,0.,0.)).xyz*.68+NORMAL*(FRONT_FACING?.4:-.4));
 ROUGHNESS=1.;
 SPECULAR=.12;
}
