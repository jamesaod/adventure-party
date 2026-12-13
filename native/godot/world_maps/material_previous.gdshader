shader_type spatial;
render_mode diffuse_burley;
uniform vec4 stone_color=vec4(.244504,.206554,.183357,1.);
uniform vec4 moss_color=vec4(.123324,.061420,.028,1.);
uniform vec4 grass_color=vec4(.146615,.208222,.014560,1.);
uniform bool grass_enabled=true;
uniform bool soil_enabled=true;
uniform bool gray_mode=false;
varying vec3 wp;
varying vec3 wn;
varying float surface_height;
void vertex(){
 wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 wn=normalize(MODEL_NORMAL_MATRIX*NORMAL);
 surface_height=UV2.x;
}
float hash3(vec3 p){p=fract(p*.1031);p+=dot(p,p.yzx+33.33);return fract((p.x+p.y)*p.z);}
float noise3(vec3 p){
 vec3 i=floor(p);vec3 f=fract(p);f=f*f*f*(f*(f*6.-15.)+10.);
 return mix(mix(mix(hash3(i),hash3(i+vec3(1,0,0)),f.x),mix(hash3(i+vec3(0,1,0)),hash3(i+vec3(1,1,0)),f.x),f.y),
 mix(mix(hash3(i+vec3(0,0,1)),hash3(i+vec3(1,0,1)),f.x),mix(hash3(i+vec3(0,1,1)),hash3(i+vec3(1,1,1)),f.x),f.y),f.z);
}
float fbm(vec3 p,float rough,float lac){
 float value=0.;float amplitude=1.;float total=0.;
 for(int i=0;i<5;i++){value+=noise3(p)*amplitude;total+=amplitude;amplitude*=rough;p*=lac;}
 return value/total;
}
float remap(float v,float a,float b){return clamp((v-a)/(b-a),0.,1.);}
vec3 overlay(vec3 a,vec3 b){a=clamp(a,vec3(0.),vec3(1.));b=clamp(b,vec3(0.),vec3(1.));return mix(2.*a*b,1.-2.*(1.-a)*(1.-b),step(vec3(.5),a));}
float voronoi(vec2 p){
 vec2 cell=floor(p);vec2 f=fract(p);float d=10.;
 for(int x=-1;x<=1;x++){for(int y=-1;y<=1;y++){
  vec2 k=vec2(float(x),float(y));
  vec2 jitter=vec2(hash3(vec3(cell+k,1.)),hash3(vec3(cell+k,2.)));
  d=min(d,length(k+jitter-f));
 }}return d;
}
float gabor_phase(vec2 p){
 // Finite local Gaussian-windowed oscillators, evaluated in the shader.
 vec2 cell=floor(p);float real=0.;float imaginary=0.;
 vec2 direction=vec2(cos(.9738937),sin(.9738937));
 for(int x=-1;x<=1;x++){for(int y=-1;y<=1;y++){
  vec2 k=cell+vec2(float(x),float(y));
  vec2 q=p-k-vec2(hash3(vec3(k,7.)),hash3(vec3(k,13.)));
  float envelope=exp(-3.14159265*dot(q,q));
  float phase=6.2831853*(1.1*dot(q,direction)+hash3(vec3(k,19.)));
  real+=envelope*cos(phase);imaginary+=envelope*sin(phase);
 }}return atan(imaginary,real)/6.2831853+.5;
}
vec4 stone_plane(vec2 uv){
 vec3 p=vec3(uv,0.);
 float n=fbm(p*2.7,.78,2.1);
 vec3 c=vec3(mix(.149686,.676167,remap(n,.3,.8)));
 float warp=noise3(p*1.6+vec3(noise3(p)*4.7));
 c=mix(c,c*vec3(.538,.544,.496),remap(warp,.2,.5));
 float low=remap(noise3(p*.5),.7,1.);
 float g=gabor_phase(uv*1.7);
 c=mix(c,c*.571,clamp(g+low,0.,1.));
 float v=remap(voronoi(uv*.4),.1,.3);
 c=mix(c,overlay(c,vec3(.626)),clamp(1.-low-v,0.,1.));
 c=overlay(c,stone_color.rgb);
 float moss=mix(.1,.7,remap(fbm(p*30.7,.92,2.),.3,.8));
 c=mix(c,overlay(vec3(moss),moss_color.rgb),remap(fbm(p*2.6,.464,3.6),.5,.3));
 return vec4(c,mix(.4,.9,remap(n,.4,.7)));
}
float channel_curve(float x,float px,float py,float end){
 if(x<px)return mix(0.,py,smoothstep(0.,px,x));
 return mix(py,end,smoothstep(px,1.,x));
}
vec3 grass_curve(vec3 c,bool second){
 vec3 k;
 k.r=channel_curve(c.r,.35,.5875,1.);
 k.g=channel_curve(c.g,.42727,.49375,1.);
 k.b=channel_curve(c.b,second?.39545:.39091,second?.66875:.6875,1.);
 for(int i=0;i<3;i++){k[i]=channel_curve(k[i],second?.51818:.52273,second?.21875:.24375,second?.56875:.675);}
 return k;
}
void fragment(){
 vec3 n=normalize(wn);vec3 weights=abs(n);weights/=max(dot(weights,vec3(1.)),.00001);
 vec4 rock=stone_plane(wp.zy)*weights.x+stone_plane(wp.xz)*weights.y+stone_plane(wp.xy)*weights.z;
 float moss=mix(.1,.7,remap(fbm(vec3(wp.zy,0.)*30.7,.92,2.),.3,.8))*weights.x+mix(.1,.7,remap(fbm(vec3(wp.xz,0.)*30.7,.92,2.),.3,.8))*weights.y+mix(.1,.7,remap(fbm(vec3(wp.xy,0.)*30.7,.92,2.),.3,.8))*weights.z;
 vec3 grass=overlay(vec3(moss),grass_color.rgb);
 grass=overlay(grass,vec3(max(rock.r,max(rock.g,rock.b))*2.));
 float variation=remap(fbm(wp*.55,.5,2.),.3,.9);
 grass=mix(grass,grass_curve(grass,false),variation);
 grass=mix(grass_curve(grass,true),grass,remap(weights.y,.3,.6));
 float depth=surface_height-wp.y+(noise3(wp*7.)-.5)*.10;
 float slope=remap(n.y,.45,.56);
 float cover=1.-smoothstep(.025,.15,depth);
 float soil=soil_enabled?1.-smoothstep(.12,.32,depth):0.;
 float mask=grass_enabled?max(slope,cover):0.;
 vec3 ground=mix(rock.rgb,rock.rgb*vec3(.40,.27,.13),soil);
 ALBEDO=gray_mode?vec3(.196):mix(ground,grass,mask);
 ROUGHNESS=gray_mode?.95:mix(max(rock.a,soil*.9),.8,mask);
 // Derivative bump: no mesh displacement, texture bake, or extra texture samples.
 float detail=fbm(wp*18.,.65,2.);
 vec3 view_n=normalize((VIEW_MATRIX*vec4(n,0.)).xyz);
 vec3 dx=dFdx(VERTEX),dy=dFdy(VERTEX);
 vec3 r1=cross(dy,view_n),r2=cross(view_n,dx);
 float determinant=dot(dx,r1);
 vec3 gradient=(dFdx(detail)*r1+dFdy(detail)*r2)/max(abs(determinant),.000001)*sign(determinant);
 NORMAL=normalize(view_n-gradient*(gray_mode?0.:.002));
}





