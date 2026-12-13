uniform sampler3D density_volume : filter_linear, repeat_enable;
uniform vec2 weather_origin=vec2(0.0);
uniform vec3 pattern_offset=vec3(0.0);
uniform float coverage=0.5;
uniform float cloud_opacity=1.0;
uniform float cloud_sharpness=0.5;
uniform float cloud_size=50.0;
uniform vec3 sun_direction=vec3(0.4,0.8,0.3);
float weather_hash(vec2 p){
 uvec2 q=uvec2(ivec2(p));uint n=q.x*2246822519u ^ q.y*3266489917u;
 n=(n^(n>>16u))*2146121005u;n=(n^(n>>15u))*2221713035u;n=n^(n>>16u);
 return float(n)/4294967295.0;
}
float weather_noise(vec2 p){
 vec2 i=floor(p);vec2 f=fract(p);f=f*f*(3.0-2.0*f);
 return mix(mix(weather_hash(i),weather_hash(i+vec2(1,0)),f.x),mix(weather_hash(i+vec2(0,1)),weather_hash(i+vec2(1,1)),f.x),f.y);
}
float density_at(vec3 world){
 float h=(world.y-24.0)/32.0;
 if(h<=0.0||h>=1.0||coverage<=0.0)return 0.0;
 vec2 horizontal=world.xz/cloud_size+pattern_offset.xz;
 vec3 warp=texture(density_volume,vec3(horizontal*.21,h*.6+pattern_offset.y)).rgb-.5;
 vec3 first=texture(density_volume,vec3(horizontal.x+warp.r*.45,h+pattern_offset.y,horizontal.y+warp.b*.45)).rgb;
 vec2 rotated=mat2(vec2(.8,-.6),vec2(.6,.8))*horizontal*1.371;
 vec3 second=texture(density_volume,vec3(rotated.x+.37,h*.83+pattern_offset.y+.29,rotated.y+.61)).rgb;
 vec3 n=first*.65+second*.35;
 float weather=weather_noise(horizontal*.43)+.35*(weather_noise(horizontal*1.17+11.3)-.5);
 float profile=smoothstep(0.0,0.12,h)*(1.0-smoothstep(0.55,1.0,h));
 float threshold=mix(0.72,0.13,coverage)+(0.5-weather)*0.40;
 // Keep the contour midpoint fixed: sharpness changes edge width, not coverage threshold.
 float edge_width=cloud_sharpness<=.5?mix(.34,.18,cloud_sharpness*2.):mix(.18,.02,(cloud_sharpness-.5)*2.);
 float center=threshold+.09;
 float shape=smoothstep(center-edge_width*.5,center+edge_width*.5,n.r);
 float erosion=(1.0-n.g)*0.15*(1.0-shape);
 // Optical density is local: thick cloud cores and thin edges transmit differently.
 return max(0.0,shape-erosion)*profile*cloud_opacity;
}
float sunlight_at(vec3 world){
 vec3 dir=normalize(sun_direction);
 float start=max(0.0,(24.0-world.y)/max(dir.y,0.15));
 float distance=(56.0-max(world.y,24.0))/max(dir.y,0.15);
 // Sharper volume boundaries need finer integration to avoid layered banding.
 int samples=int(mix(32.,96.,max(0.,cloud_sharpness-.5)*2.));
 float step_size=max(distance,0.0)/float(samples);
 float thickness=0.0;
 for(int i=0;i<96;i++){if(i>=samples)break;thickness+=density_at(world+dir*(start+(float(i)+0.5)*step_size))*step_size;}
 return exp(-thickness*0.13);
}
