float grass_grain(vec2 uv){
 return mix(.099999994,.699999928,source_remap(source_fbm(vec3(uv.x,-uv.y,0.)*30.69999886*grass_detail_scale,2.299999952,.920000017,2.),.299999982,.799999952));
}
TypeAResult surface_grass(vec2 uv,vec3 generated,vec3 n){
 vec3 color=source_overlay(vec3(grass_grain(uv)),grass_color.rgb);
 float v=source_remap(source_fbm(generated*5.,3.,.5,2.),.299999982,.900000095);
 color=mix(color,type_a_curve(color,.25),v);
 vec3 weights=abs(n);weights/=max(dot(weights,vec3(1.)),.00001);
 color=clamp(mix(type_a_curve(color,.75),color,source_remap(weights.z,.299999982,.599999905)),vec3(0.),vec3(1.));
 TypeAResult result;result.color=color;result.roughness=.800000072;return result;
}
