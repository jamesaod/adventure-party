// Radial direction and analytic surface derivatives: GPU Gems chapter 1.
// Local extension: finite travelling packet, smooth onset and lifetime decay.
uniform vec4 impulses[24]; // world x/z, age seconds, amplitude multiplier
uniform float impulse_sizes[24];
uniform int impulse_count=0;
uniform float impulse_scale=1.0;
vec2 impulse_gradient(vec2 point){
 vec2 gradient=vec2(0.0);
 for(int i=0;i<24;i++){
  if(i>=impulse_count)break;
  vec4 pulse=impulses[i];
  vec2 offset=(point-pulse.xy)/max(impulse_scale*max(impulse_sizes[i],0.01),0.0001);
  float radius=length(offset);
  float q=radius-0.85*pulse.z;
  if(abs(q)>0.42||radius<0.001)continue;
  float width=0.14;
  float k=31.4159265;
  float envelope=exp(-q*q/(2.0*width*width));
  float decay=pow(max(0.0,1.0-pulse.z/1.65),2.0)*smoothstep(0.0,0.06,pulse.z);
  float slope=0.012*pulse.w*decay*envelope*(k*cos(k*q)-q/(width*width)*sin(k*q));
  gradient+=offset/radius*slope;
 }
 return clamp(gradient,vec2(-0.55),vec2(0.55));
}
