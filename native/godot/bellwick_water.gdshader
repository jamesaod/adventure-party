shader_type spatial;
render_mode cull_disabled,unshaded;
uniform sampler2D ripple : repeat_enable, filter_linear_mipmap;
uniform sampler2D mirror : filter_linear, repeat_disable;
uniform bool aerial;
varying vec2 world;
void vertex(){world=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;}
void fragment(){
 vec2 n=texture(ripple,world*vec2(.058,.21)+TIME*vec2(.008,.012)).gb+
 texture(ripple,world.yx*vec2(.086,.054)-TIME*.009).gb-1.;
 float f=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
 vec2 p=vec2(SCREEN_UV.x,1.-SCREEN_UV.y)+n*vec2(.073,.13);
 vec3 water=vec3(.023,.093,.078)+n.x*.055;
 vec3 reflected=texture(mirror,p).rgb;
 ALBEDO=aerial?water:mix(water,reflected*vec3(.32,.48,.45),.19+.44*f);
}
