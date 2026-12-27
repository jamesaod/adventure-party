shader_type spatial;
render_mode cull_disabled;
#include "res://rain_basin.gdshaderinc"
uniform sampler2D litter : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color;
varying vec2 floor_xz;
void vertex(){floor_xz=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;}
void fragment(){
 vec4 patch=texture(litter,UV)*tint;
 float water=basin_depth(floor_xz);
 float flooded=basin_coverage(water,basin_bank(floor_xz),max(.0055,fwidth(water)*.75));
 ALBEDO=basin_color(patch.rgb,water,flooded);
 ALPHA=patch.a;
 ROUGHNESS=mix(1.,.18,flooded);
 NORMAL=normalize(mix(NORMAL,mat3(VIEW_MATRIX)*vec3(0.,1.,0.),flooded));
 SPECULAR=.18*flooded;
}
