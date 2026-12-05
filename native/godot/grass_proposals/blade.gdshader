shader_type spatial;
render_mode cull_disabled;
void fragment(){
 ALBEDO=COLOR.rgb*mix(0.65,1.12,UV.y);
 NORMAL=normalize(mix(FRONT_FACING?NORMAL:-NORMAL,normalize((VIEW_MATRIX*vec4(0,1,0,0)).xyz),0.35));
 ROUGHNESS=0.95;SPECULAR=0.08;
}
