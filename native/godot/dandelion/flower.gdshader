shader_type spatial;
render_mode cull_disabled;
uniform sampler2D diffuse_map : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D mask_map : filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap;
uniform sampler2D arm : filter_linear_mipmap;
uniform bool sorrel=false;
void fragment(){
 ALPHA=texture(mask_map,UV).r;
 ALPHA_SCISSOR_THRESHOLD=.36;
 ALBEDO=texture(diffuse_map,UV).rgb;
 vec2 surface=texture(arm,UV).rg;
 AO=surface.r;
 ROUGHNESS=max(.7,surface.g);
 SPECULAR=.12;
 NORMAL=FRONT_FACING?NORMAL:-NORMAL;
 NORMAL_MAP=texture(normal_tex,UV).rgb;
 NORMAL_MAP_DEPTH=.45;
 // Each atlas stores its leaves in a different region.
 if(sorrel ? (UV.y<.40 || UV.x<.44 || UV.y>.83) : UV.x<.18){
  vec3 up=(VIEW_MATRIX*vec4(0.,1.,0.,0.)).xyz;
  NORMAL=normalize(mix(NORMAL,up,.65));
  NORMAL_MAP_DEPTH=.16;
  AO=mix(1.,surface.r,.28);
  // Keep the green midtones when distant mip levels include black atlas padding.
  ALBEDO=ALBEDO*vec3(.51,.61,.54)+vec3(.013,.032,.006);

 }
}
