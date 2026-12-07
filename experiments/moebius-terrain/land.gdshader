shader_type spatial;
render_mode unshaded, cull_disabled;
uniform bool water=false;
uniform float ink=.7;
uniform float grass_density=.24;
uniform float view_size=39.;
varying vec3 point;
varying vec3 facing;
float river(float z){return sin(z*.19)*3.+sin(z*.41)*.65;}
float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float stroke(vec2 p,vec2 a,vec2 b,float width){vec2 d=b-a;float t=clamp(dot(p-a,d)/dot(d,d),0.,1.);return 1.-smoothstep(width,width+max(fwidth(p.x),fwidth(p.y)),length(p-a-d*t));}
void vertex(){point=VERTEX;facing=NORMAL;}
void fragment(){
 float bank_distance=abs(point.x-river(point.z));
 vec3 color;
 if(water){
  float depth=clamp((2.1-bank_distance)/1.8,0.,1.);
  color=mix(vec3(.59,.85,.79),vec3(.22,.65,.72),smoothstep(0.,1.,depth));
  float streak=sin(point.z*5.+sin(point.x*8.)*.35);
  float glint=smoothstep(.985,1.,streak)*smoothstep(.8,.95,sin(point.x*4.+point.z*.6));
  color=mix(color,vec3(.92,.96,.83),glint*.5);
  color=mix(color,vec3(.15,.32,.35),(1.-smoothstep(.035,.10,abs(bank_distance-1.99)))*ink);
 }else{
  float inland=smoothstep(2.3,4.7,bank_distance);
  float patch=sin(point.x*.32+sin(point.z*.19))+sin(point.z*.27);
  color=mix(vec3(.86,.78,.59),mix(vec3(.44,.66,.29),vec3(.66,.78,.39),smoothstep(-1.8,1.8,patch)),inland);
  float shade=dot(normalize(facing),normalize(vec3(-.6,1.,.45)));
  color=mix(color*vec3(.69,.84,.94),color,smoothstep(.35,.87,shade));
  float path_offset=point.x-river(point.z)+5.6+sin(point.z*.34)*.5;
  float path=1.-smoothstep(.48,.95,abs(path_offset)+sin(point.z*2.1+point.x)*.09);
  color=mix(color,vec3(.72,.68,.50),path*.93);
  // Stable world-space cells; each occupied cell contains a loose 2–5 blade group.
  vec2 cell=floor(point.xz/.48),local=fract(point.xz/.48);
  float seed=hash(cell),band=.5+.5*sin(point.y*12.+sin(point.z*.7)*1.3);
  float density=grass_density*(.45+band*.95)+.15*(1.-smoothstep(.1,.45,abs(abs(path_offset)-.85)));
  float grass=0.;
  if(seed<density&&inland>.6&&path<.65){
   for(int i=0;i<5;i++){
    float r=hash(cell+vec2(float(i)*17.,8.));
    if(float(i)<2.+floor(hash(cell+2.)*4.)){
     vec2 base=vec2(.18+float(i)*.13,.28+r*.17);
     vec2 mid=base+vec2(.015+r*.045,.12+r*.09);
     vec2 tip=mid+vec2(.02+r*.04,.07+r*.05);
     grass=max(grass,max(stroke(local,base,mid,.009),stroke(local,mid,tip,.006)));
    }
   }
  }
  float fade=1.-smoothstep(38.,65.,view_size);
  color=mix(color,vec3(.18,.35,.23),grass*ink*.78*fade);
  color=mix(color,vec3(.24,.31,.32),(1.-smoothstep(.025,.09,abs(bank_distance-2.03)))*ink*.7);
 }
 ALBEDO=color;
}
