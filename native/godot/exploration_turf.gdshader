shader_type spatial;
#include "res://uniform_field_maps.gdshaderinc"
uniform vec2 map_origin;
void vertex(){
 grass_camera_position=CAMERA_POSITION_WORLD;
 grass_paint_position=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
 vec2 p=grass_paint_position.xz+map_origin;
 vec3 n=normalize((INV_VIEW_MATRIX*vec4(NORMAL,0.)).xyz);
 vec2 uv=grass_relief_uv(p/3.,grass_paint_position,n);
 ALBEDO=grass_layer_color(combat_grass_texture,uv)*meadow_tint(p);
 NORMAL=normalize((VIEW_MATRIX*vec4(grass_mapped_normal(p/3.,uv,grass_paint_position,n),0.)).xyz);
 ROUGHNESS=grass_surface_roughness(uv);
 AO=mix(1.,grass_layer_ao(uv),grass_ao_strength);
 SPECULAR=grass_specular;
}
