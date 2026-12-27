uniform vec4 stream_bounds=vec4(-64.0,-64.0,128.0,128.0);
uniform sampler2D channel : filter_linear, repeat_disable;
uniform sampler2D wear_map : filter_linear, repeat_disable;
uniform float basin_water=0.0;
float basin_depth(vec2 pos){
 return max(0.,basin_water-0.1524+textureLod(wear_map,(pos+64.)/128.,0.).g*0.1524);
}
float basin_bank(vec2 pos){
 vec2 state=textureLod(channel,(pos-stream_bounds.xy)/stream_bounds.zw,0.).rg;
 return max(smoothstep(0.,.14,state.r),smoothstep(0.,.02,state.g));
}
float basin_coverage(float water,float bank,float edge){
 return smoothstep(.0065-edge,.0065+edge,water)*smoothstep(0.,.002,water)*(1.-bank);
}

// Keep the bed visible even at the maximum rain depth.
vec3 basin_color(vec3 bed,float depth,float coverage){
 float transmission=exp(-3.2*depth);
 vec3 through_water=bed*vec3(.72,.79,.84)*transmission+vec3(.027,.042,.049)*(1.-transmission);
 return mix(bed,through_water,coverage);
}
