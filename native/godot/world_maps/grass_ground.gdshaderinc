// Exact Cliff2Top color / roughness / bump-height graph from IRCSS, MIT.
// Coordinates correspond to Blender Generated coordinates, not world-scale stone UVs.
uniform sampler2D ground_curves:filter_linear,repeat_disable;
vec4 ground_curve_sample(float x,float row){
 return textureLod(ground_curves,vec2((clamp(x,0.,1.)*256.+.5)/257.,row),0.);
}
vec3 ground_curve(vec3 c,float row){
 vec3 q=vec3(ground_curve_sample(c.r,row).a,ground_curve_sample(c.g,row).a,ground_curve_sample(c.b,row).a);
 return vec3(ground_curve_sample(q.r,row).r,ground_curve_sample(q.g,row).g,ground_curve_sample(q.b,row).b);
}
struct GroundResult {vec3 color;float roughness;float height;};
GroundResult source_ground(vec3 p,vec3 grass){
 float n=source_fbm(p*16.099998474,2.,.787999988,2.);
 float multiply_factor=1.-source_remap(n,.199999988,1.);
 vec3 c=mix(grass,grass*.475392103,multiply_factor);
 float broad=source_remap(source_fbm(p*2.899999619,2.,.5,2.),.299999982,.799999952);
 c=mix(c,ground_curve(c,.25),broad);
 float fine=source_remap(source_fbm(p*11.499999046,5.5,.988000035,2.),.299999982,.799999952);
 c=mix(c,source_overlay(c,ground_curve(c,.75)),fine);
 GroundResult g;g.color=c;g.roughness=mix(.699999988,1.,source_remap(n,.300000012,.600000024));g.height=broad+fine;return g;
}
