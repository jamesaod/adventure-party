global uniform float weather_wind;
instance uniform vec3 wind_origin=vec3(0.0);
instance uniform float wind_height=0.0;
vec3 tree_wind(vec3 world,float clock){
 if(wind_height<=0.0||weather_wind<=0.0)return world;
 // Normalize new tree assets into the source tree-motion coordinate system.
 float unit=wind_height/1000.0;
 vec3 p=(world-wind_origin)/unit;
 float h=clamp((p.y-21.7)/978.3,0.0,1.0),bend=h*h;
 float radial=smoothstep(18.0,230.0,length(p.xz))*h;
 float seed=mod(wind_origin.x*0.013+wind_origin.z*0.021,37.0);
 float gust=0.58+0.24*sin(clock*1.17+seed)+0.18*sin(clock*0.49+seed*1.7);
 p.xz+=vec2(0.8,0.6)*weather_wind*(18.0*gust*bend+7.0*radial*sin(clock*1.9+p.y*0.008+seed));
 p.y+=weather_wind*radial*radial*(2.1*sin(clock*3.1+p.x*0.013+p.z*0.011+seed)+0.7*sin(clock*8.0+p.y*0.06));
 return wind_origin+p*unit;
}

vec3 tree_wind_normal(vec3 p,vec3 n,float clock){
 if(wind_height<=0.0||weather_wind<=0.0)return n;
 vec3 t=normalize(cross(abs(n.y)<0.9?vec3(0,1,0):vec3(1,0,0),n)),b=cross(n,t);
 float step_size=max(0.00001,wind_height*0.0002);
 vec3 c=tree_wind(p,clock);
 return normalize(cross(tree_wind(p+t*step_size,clock)-c,tree_wind(p+b*step_size,clock)-c));
}
