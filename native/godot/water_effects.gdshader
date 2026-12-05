shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec4 stream_bounds=vec4(-64.0,-64.0,128.0,128.0);
uniform sampler2D channel : filter_linear, repeat_disable;
uniform bool droplets=false;
uniform float basin_water=0.0;
uniform sampler2D wear_map: filter_linear, repeat_disable;
varying vec4 state;
varying vec2 world_point;
void vertex(){state=INSTANCE_CUSTOM;world_point=(MODEL_MATRIX*vec4(VERTEX,1.0)).xz;}
void fragment(){
 vec2 p=UV*2.0-1.0;float d=length(p);
 float aa=max(fwidth(d),0.015);
 float coverage;
 if(droplets){coverage=1.0-smoothstep(0.35,1.0,d);}
 else{
  if(max(texture(channel,(world_point-stream_bounds.xy)/stream_bounds.zw).g,basin_water-0.1524+texture(wear_map,(world_point+64.0)/128.0).g*0.1524)<0.002)discard;
  coverage=1.0-smoothstep(0.025,0.025+aa,abs(d-0.85));
 }
 ALBEDO=pow(vec3(0.39,0.48,0.51),vec3(2.2));
 ALPHA=coverage*state.x*(droplets ? 1.0 : 0.65);
}
