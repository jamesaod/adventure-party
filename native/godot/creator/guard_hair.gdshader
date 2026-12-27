shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
uniform vec3 tint : source_color;
uniform bool rigid_cut = true;
void fragment() {
 float t=UV.y;
 float u=UV.x+.021*sin(t*9.+UV.x*4.)+.008*sin(14.*t+UV.x*9.);
 float band=sin(46.*u+3.*t)+.48*sin(103.*u);
 float fine=(sin(149.*u+6.*t)+.7*sin(278.*u-8.*t))*(1.-smoothstep(.003,.024,fwidth(u)));
 float variation=clamp(.87+.24*band+.17*fine+.13*sin(8.*u),.41,1.4);
 if(UV2.y<.5 && t>.82 && t>.975+.022*sin(139.*u)+.007*sin(41.*u))discard;
 float rim=pow(1.-max(0.,dot(NORMAL,VIEW)),3.);
 ALBEDO=tint*mix(vec3(.33,.39,.40),vec3(1.12,1.03,.90),t)*UV2.x*variation*(1.+.2*rim);
 ROUGHNESS=.721+.028*sin(12.*u)-.021*band;
 SPECULAR=.075;
 ANISOTROPY=.12;
 ANISOTROPY_FLOW=vec2(0.,1.);
 NORMAL_MAP=vec3(.50+.022*band+.02*fine,.5,1.);
}
