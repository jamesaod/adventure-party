// Both terrain and blade roots sample the same fixed battlefield coordinates.
uniform sampler2D meadow_noise : filter_linear, repeat_disable;
uniform float meadow_amount = 0.;
vec3 meadow_tint(vec2 pos){
 if(meadow_amount<=0.)return vec3(1.);
 float n=textureLod(meadow_noise,pos/128.+.5,0.).r;
 float cool=1.-smoothstep(.24,.52,n);
 float warm=smoothstep(.48,.76,n);
 vec3 tint=vec3(1.)+cool*vec3(-.68,-.17,.85)+warm*vec3(.60,.08,-.24);
 return mix(vec3(1.),tint,meadow_amount);
}
