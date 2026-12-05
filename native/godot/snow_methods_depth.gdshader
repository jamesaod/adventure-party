shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;
varying float height;
void vertex(){height=(MODEL_MATRIX*vec4(VERTEX,1.)).y;}
void fragment(){ALBEDO=vec3(height/4.0);}
