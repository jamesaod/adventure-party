shader_type spatial;
// Shared stable sampling for color and all PBR maps.
uniform bool grass_stochastic=false;
uniform bool grass_rotated=false;
uniform vec3 grass_color_mean=vec3(.1);
vec2 grass_cell_offset(vec2 cell){
 vec2 n=mod(vec2(cell.x*127.+cell.y*311.,cell.x*269.+cell.y*183.),4093.);
 return mod(n*n+7.*n+23.,4093.)/4093.;
}
mat2 grass_rotation(vec2 cell){
 if(!grass_rotated)return mat2(1.);
 int turn=int(floor(grass_cell_offset(cell).x*4.));
 if(turn==1)return mat2(vec2(0.,1.),vec2(-1.,0.));
 if(turn==2)return mat2(-1.);
 if(turn==3)return mat2(vec2(0.,-1.),vec2(1.,0.));
 return mat2(1.);
}
void grass_cells(vec2 uv,out vec2 a,out vec2 b,out vec2 c,out vec3 w){
 vec2 cell=floor(uv),f=fract(uv);a=cell;
 if(f.x+f.y<1.){b=cell+vec2(1.,0.);c=cell+vec2(0.,1.);w=vec3(1.-f.x-f.y,f.x,f.y);}
 else{a=cell+vec2(1.);b=cell+vec2(0.,1.);c=cell+vec2(1.,0.);w=vec3(f.x+f.y-1.,1.-f.x,1.-f.y);}
 w=w*w*w*w;w/=dot(w,vec3(1.));
}
vec4 grass_one(sampler2D tex,vec2 uv,vec2 cell,bool is_normal){
 mat2 r=grass_rotation(cell);
 vec4 v=textureGrad(tex,r*uv+grass_cell_offset(cell),r*dFdx(uv),r*dFdy(uv));
 if(is_normal)v.xy=(transpose(r)*(v.xy*2.-1.))*.5+.5;
 return v;
}
vec4 grass_samples(sampler2D tex,vec2 uv,bool is_normal){
 if(!grass_stochastic)return texture(tex,uv);
 vec2 a,b,c;vec3 w;grass_cells(uv,a,b,c,w);
 return grass_one(tex,uv,a,is_normal)*w.x+grass_one(tex,uv,b,is_normal)*w.y+grass_one(tex,uv,c,is_normal)*w.z;
}
vec4 grass_sample(sampler2D tex,vec2 uv){return grass_samples(tex,uv,false);}
uniform float grass_micro_amount=0.;
uniform float grass_micro_ratio=1.37;
uniform float grass_micro_feet=30.;
uniform float grass_macro_amount=0.;
uniform float grass_macro_feet=80.;
float grass_variation_noise(vec2 p){
 vec2 c=floor(p),f=fract(p);f=f*f*(3.-2.*f);
 return mix(mix(grass_cell_offset(c).x,grass_cell_offset(c+vec2(1.,0.)).x,f.x),mix(grass_cell_offset(c+vec2(0.,1.)).x,grass_cell_offset(c+vec2(1.)).x,f.x),f.y);
}
vec3 grass_color_sample(sampler2D tex,vec2 uv){
 vec3 color=grass_sample(tex,uv).rgb;
 if(grass_rotated){
  vec2 a,b,c;vec3 w;grass_cells(uv,a,b,c,w);
  // Approximate variance preservation, not a brightness overlay or histogram LUT.
  color=grass_color_mean+(color-grass_color_mean)/sqrt(dot(w,w));
 }
 if(grass_micro_amount>0.){
  float mask=grass_variation_noise(uv*10./grass_micro_feet);
  color=mix(color,grass_sample(tex,uv*grass_micro_ratio+vec2(7.3,13.7)).rgb,mask*grass_micro_amount);
 }
 if(grass_macro_amount>0.){
  vec2 p=uv*10./grass_macro_feet;
  float broad=grass_variation_noise(p)*.65+grass_variation_noise(p*.3+vec2(11.7,4.2))*.35;
  color*=1.+grass_macro_amount*(2.*broad-1.);
 }
 return clamp(color,vec3(0.),vec3(1.));
}
uniform bool grass_luminance_flatten=false;
uniform sampler2D grass_luminance_gain:filter_linear,repeat_enable;
float grass_brightness_gain(vec2 uv){return grass_luminance_flatten?texture(grass_luminance_gain,uv).r:1.;}


varying vec2 snow_position;
render_mode cull_disabled, diffuse_burley;
#include "combat_wind.gdshaderinc"
uniform float grass_height=1.0;
uniform int texture_style=0;
uniform sampler2D style_grass_texture:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform float view_span=18.0;

// Original placement seed and coverage field, uploaded once per clump.
uniform int profile=0;
varying vec2 clump_style;
// Original grass instances are orthogonal yaw + independent axis scale (no shear).
vec3 grass_world_direction_to_local(mat4 model,vec3 direction){
 vec3 x=model[0].xyz,y=model[1].xyz,z=model[2].xyz;
 return vec3(dot(x,direction)/dot(x,x),dot(y,direction)/dot(y,y),dot(z,direction)/dot(z,z));
}
void vertex(){snow_position=MODEL_MATRIX[3].xz;
 clump_style=INSTANCE_CUSTOM.rg;
 vec3 world=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;


 // Stable gradual withdrawal into the ground, without alpha dithering.
 float withdraw=smoothstep(24.0+INSTANCE_CUSTOM.b*10.0,34.0+INSTANCE_CUSTOM.b*10.0,view_span);
 float retained=step(0.5,INSTANCE_CUSTOM.b);
 float visibility=mix(1.0,retained,withdraw);
 VERTEX.y*=grass_height*visibility;


 vec3 wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
 VERTEX+=grass_world_direction_to_local(MODEL_MATRIX,grass_wind(wp,clamp(VERTEX.y/0.72,0.0,2.0),TIME));
}
void fragment(){

 float seed=clump_style.x;
 float field=clamp(clump_style.y,0.0,1.0);
 vec3 green=mix(vec3(0.27,0.36,0.10),vec3(0.40,0.50,0.16),field);
 vec3 color=mix(green,vec3(0.48,0.42,0.21),smoothstep(0.60,0.90,seed)*0.82*0.4);
 color*=vec3(235.0/255.0,254.0/255.0,1.0);
 color*=mix(0.82,1.06,smoothstep(0.0,0.9,UV.y));
 color*=mix(0.92,1.12,smoothstep(0.0,0.85,UV.y));
 float ridge=1.0-smoothstep(0.025,0.23,abs(UV.x-0.5));
 color*=0.96+0.08*ridge;
 color+=vec3(0.018,0.020,0.006)*smoothstep(0.72,1.0,UV.y);
 if(profile>0)color=mix(color,vec3(0.34,0.42,0.18),0.25);
 // Browser palette is display-referred; native albedo is linear.
 ALBEDO=pow(max(color,vec3(0.0)),vec3(2.2));
 if(texture_style>0){
  vec3 base=grass_color_sample(style_grass_texture,snow_position/3.*(texture_style==3?2.0:1.0));
  float tone=texture_style==2?(UV.y<.65?.90:1.04):mix(.86,1.06,UV.y);
  ALBEDO=base*tone*grass_brightness_gain(snow_position/3.*(texture_style==3?2.0:1.0));
 }
 // Thin blades are lit on their visible side; roots remain visually anchored.
 vec3 face_normal=FRONT_FACING?NORMAL:-NORMAL;
 // Broad upward leaf response avoids near-black vertical faces.
 vec3 up_normal=normalize((VIEW_MATRIX*vec4(0.0,1.0,0.0,0.0)).xyz);
 NORMAL=normalize(mix(face_normal,up_normal,0.45));
 ROUGHNESS=1.0;
 SPECULAR=0.0;
 AO=mix(0.9,1.0,smoothstep(0.0,0.65,UV.y));

}
