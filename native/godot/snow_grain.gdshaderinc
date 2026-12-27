// World-anchored powder. Fade the grain before it becomes subpixel.
float powder_hash(vec2 p){
 vec3 q=fract(p.xyx*vec3(.1031,.1030,.0973));
 q+=dot(q,q.yzx+33.33);
 return fract((q.x+q.y)*q.z);
}
float powder_grain(vec2 world){
 vec2 pixel=fwidth(world);
 float visible=1.-smoothstep(.003,.012,max(pixel.x,pixel.y));
 if(visible<=0.)return 0.;
 vec2 p=world*92.;
 vec2 c=floor(p),f=smoothstep(vec2(0.),vec2(1.),fract(p));
 float n=mix(mix(powder_hash(c),powder_hash(c+vec2(1.,0.)),f.x),
             mix(powder_hash(c+vec2(0.,1.)),powder_hash(c+vec2(1.)),f.x),f.y);
 return (n-.5)*.055*visible;
}
