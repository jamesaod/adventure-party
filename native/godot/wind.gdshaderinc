global uniform float weather_wind;
vec3 grass_wind(vec3 world,float height,float clock){
 float gust=sin(clock*0.8+world.x*0.009+world.z*0.007)*0.6+sin(clock*1.7+world.x*0.031-world.z*0.012)*0.25;
 return vec3(0.075,0.0,0.035)*gust*height*height*weather_wind;
}
