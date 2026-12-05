global uniform sampler2D snow_track_bank : filter_linear, repeat_disable;
global uniform sampler2D ground_snow : filter_linear, repeat_disable;
global uniform vec4 snow_bounds;
global uniform sampler2D snow_constraints : filter_linear, repeat_disable;
global uniform bool snow_baseline_trial;
global uniform float snow_uniform_baseline;
global uniform sampler2D snow_local_history : filter_nearest, repeat_disable;
vec2 snow_local_value(ivec2 q){q=clamp(q,ivec2(0),textureSize(snow_local_history,0)-ivec2(1));vec4 h=texelFetch(snow_local_history,q,0);float d=snow_uniform_baseline-h.b;return h.a<0.0?vec2(snow_uniform_baseline,0.0):vec2(clamp(h.r+d*h.a,0.0,0.4572),max(0.0,h.g-max(0.0,d)*h.a));}
vec2 snow_local_at(vec2 uv){vec2 p=uv*vec2(textureSize(snow_local_history,0))-vec2(0.5);ivec2 q=ivec2(floor(p));vec2 f=fract(p);return mix(mix(snow_local_value(q),snow_local_value(q+ivec2(1,0)),f.x),mix(snow_local_value(q+ivec2(0,1)),snow_local_value(q+ivec2(1,1)),f.x),f.y);}
vec2 snow_uv(vec2 world){return (world-snow_bounds.xy)/snow_bounds.zw;}
vec4 snow_at(vec2 world){if(snow_baseline_trial){vec2 s=snow_local_at(snow_uv(world));return vec4(s.x/0.4572,0.0,0.0,s.y/0.4572);}return texture(ground_snow,snow_uv(world));}
float snow_depth(vec4 s){if(snow_baseline_trial)return s.r*0.4572;return 0.1524*(smoothstep(0.015,0.34,s.r)+smoothstep(0.015,0.34,s.g)+clamp(s.b,0.0,1.0));}
float snow_effective_depth(vec2 world){vec4 mask=texture(snow_constraints,snow_uv(world));return mask.b*clamp(snow_depth(snow_at(world)),0.0,mask.r*0.4572);}
float snow_cover_at(vec2 world){return clamp(snow_effective_depth(world)/0.1524,0.0,1.0);}
// Source five-tap bevel filters physical depth, not nonlinear coat thresholds.
float snow_base(vec2 world){vec2 d=snow_bounds.zw/vec2(textureSize(ground_snow,0));return snow_effective_depth(world)*0.5+(snow_effective_depth(world+vec2(d.x,0))+snow_effective_depth(world-vec2(d.x,0))+snow_effective_depth(world+vec2(0,d.y))+snow_effective_depth(world-vec2(0,d.y)))*0.125;}
// Positive cubic B-spline reconstruction of the original cut/bank field.
// Four bilinear fetches replace the five-tap cross; never overshoots stored values.
vec2 snow_bank_smooth(vec2 uv){
 vec2 size=vec2(textureSize(snow_track_bank,0));vec2 p=uv*size-0.5;
 vec2 cell=floor(p),f=fract(p),f2=f*f,f3=f2*f;
 vec2 w0=(1.0-3.0*f+3.0*f2-f3)/6.0;
 vec2 w1=(4.0-6.0*f2+3.0*f3)/6.0;
 vec2 w2=(1.0+3.0*f+3.0*f2-3.0*f3)/6.0;
 vec2 w3=f3/6.0;vec2 g0=w0+w1,g1=w2+w3;
 vec2 a=(cell-0.5+w1/g0)/size,b=(cell+1.5+w3/g1)/size;
 return mix(mix(texture(snow_track_bank,a).rg,texture(snow_track_bank,vec2(b.x,a.y)).rg,g1.x),mix(texture(snow_track_bank,vec2(a.x,b.y)).rg,texture(snow_track_bank,b).rg,g1.x),g1.y);
}
float snow_height(vec2 world){float base=snow_base(world);vec2 cr=snow_bank_smooth(snow_uv(world));return min(0.4572,max(0.0,base-cr.r*0.4572)+min(base,cr.g*0.4572)*0.16*(1.0-cr.r));}
float snow_cover(vec4 s){if(snow_baseline_trial)return clamp(s.r*0.4572/0.0508,0.0,1.0);return max(smoothstep(0.015,0.34,s.r),smoothstep(0.015,0.34,s.g));}
// Footprint cuts do not unload compressed grass.
float snow_grass_scale(vec2 world){return 1.0-smoothstep(0.008,0.16,snow_base(world));}
vec3 snow_press(vec3 local,vec2 root,float tip){float press=1.0-snow_grass_scale(root);float full_height=max(0.02,local.y/max(0.05,tip));float scale_y=mix(1.0,min(1.0,0.006/full_height),press);float angle=dot(root,vec2(2.31,1.73))+1.7;local.xz+=vec2(cos(angle),sin(angle))*local.y*press*(0.35+0.25*tip);local.y*=scale_y;return local;}

float snow_detail_height(vec2 world){vec4 s=snow_at(world);return max(0.0,snow_effective_depth(world)-s.a*0.4572);}
