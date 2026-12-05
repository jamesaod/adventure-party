vec3 balanced_canopy_green(vec3 color){
 float green=smoothstep(1.03,1.3,color.g/max(max(color.r,color.b),0.001));
 return color*mix(vec3(1.0),vec3(0.80,0.82,0.90),green);
}
