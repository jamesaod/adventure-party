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
uniform sampler2D grass_height_map:filter_linear_mipmap_anisotropic,repeat_enable;
uniform bool grass_base_worn=false;
uniform float grass_layer_a_source=11.;
uniform float grass_layer_b_source=12.;
uniform int terrain_worn_index=-1;
uniform float grass_soil_hue=-7.;
uniform float grass_soil_saturation=70.;
uniform float grass_soil_brightness=87.;

// Orange soil is red-dominant and low in the relief map. Protect yellow blades and raised stones.
vec3 worn_soil(vec3 rgb,float height){
 float worn_mask=smoothstep(.055,.29,(rgb.r-rgb.g)/max(.01,rgb.r))*(1.-smoothstep(.30,.59,height));
 if(worn_mask<=0.)return rgb;
 vec3 c=sqrt(max(rgb,vec3(0.)));
 float chroma=max(.0001,c.r-c.b);
 float hue=(c.g-c.b)/chroma+grass_soil_hue/60.;
 vec3 ramp=clamp(abs(mod(hue+vec3(0.,4.,2.),6.)-3.)-1.,0.,1.);
 vec3 adjusted=max(vec3(0.),c.r-(1.-ramp)*chroma*(grass_soil_saturation*.01))*(grass_soil_brightness*.01);
 return mix(rgb,adjusted*adjusted,worn_mask);
}
vec3 grass_base_color(sampler2D tex,vec2 uv){
 vec3 c=grass_sample(tex,uv).rgb;
 if(grass_base_worn)c=worn_soil(c,grass_sample(grass_height_map,uv).r);
 return c;
}
vec3 grass_color_sample(sampler2D tex,vec2 uv){
 vec3 color=grass_base_color(tex,uv);
 if(grass_rotated){
  vec2 a,b,c;vec3 w;grass_cells(uv,a,b,c,w);
  // Approximate variance preservation, not a brightness overlay or histogram LUT.
  color=grass_color_mean+(color-grass_color_mean)/sqrt(dot(w,w));
 }
 if(grass_micro_amount>0.){
  float mask=grass_variation_noise(uv*10./grass_micro_feet);
  color=mix(color,grass_base_color(tex,uv*grass_micro_ratio+vec2(7.3,13.7)),mask*grass_micro_amount);
 }
 if(grass_macro_amount>0.){
  vec2 p=uv*10./grass_macro_feet;
  float broad=grass_variation_noise(p)*.65+grass_variation_noise(p*.3+vec2(11.7,4.2))*.35;
  color*=1.+grass_macro_amount*(2.*broad-1.);
 }
 return clamp(color,vec3(0.),vec3(1.));
}
// Optional user-supplied grass material. Scalar/normal maps are linear data.
uniform bool grass_pbr_enabled=false;
uniform bool single_ground_material=false;
uniform float terrain_base_feet=10.;
const float GRASS_TEXTURE_REPEAT=2.0;
varying vec3 grass_camera_position;
uniform sampler2D grass_normal_map:filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D grass_roughness_map:filter_linear_mipmap_anisotropic,repeat_enable;

uniform sampler2D grass_ao_map:filter_linear_mipmap_anisotropic,repeat_enable;
uniform float grass_normal_strength=1.0;
uniform float grass_ao_strength=0.35;
// One inch of relief, represented only by parallax (no geometry displacement).
uniform float grass_height_world=0.0125;
// Material patches use continuous terrain UVs, with shared weights for all maps.
uniform float grass_layers_enabled=1.;
uniform float grass_dry_coverage=.2;
uniform float grass_worn_coverage=.1;
uniform float grass_patch_feet=45.;
uniform float grass_edge_irregularity=.5;
uniform float grass_transition=.12;
uniform float grass_patch_seed=17.;
uniform sampler2D grass_dry_albedo:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D grass_dry_normal:filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D grass_dry_roughness:filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D grass_dry_height:filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D grass_dry_ao:filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D grass_worn_albedo:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D grass_worn_normal:filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D grass_worn_roughness:filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D grass_worn_height:filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D grass_worn_ao:filter_linear_mipmap_anisotropic,repeat_enable;
float grass_patch_mask(vec2 p,float coverage){
 if(coverage<=0.)return 0.;
 if(coverage>=1.)return 1.;
 float broad=grass_variation_noise(p);
 float detail=grass_variation_noise(p*3.7+vec2(12.,7.))-.5;
 float value=broad+detail*grass_edge_irregularity*.4;
 // Coverage is a nominal target, not a precise area measurement on each finite map.
 float threshold=mix(.8,.2,coverage);
 return smoothstep(threshold-grass_transition,threshold+grass_transition,value);
}
uniform float grass_dissolve_enabled=1.;
uniform float grass_cluster_inches=8.;
float grass_dissolve_select(float coverage,vec2 p,float height_bias){
 if(coverage<=0.)return 0.;
 if(coverage>=1.)return 1.;
 // World-anchored clusters, never frame-random pixel dithering.
 float threshold=grass_variation_noise(p)*.75+grass_variation_noise(p*2.3+vec2(9.,31.))*.25;
 float score=coverage-threshold+height_bias*4.*coverage*(1.-coverage);
 float aa=max(fwidth(score)*.5,.0001);
 return smoothstep(-aa,aa,score);
}
uniform sampler2D grass_paint_mask:filter_linear,repeat_disable;
uniform vec4 grass_paint_bounds=vec4(-64.,-64.,128.,128.);
varying vec3 grass_paint_position;
uniform float grass_blend_mode=2.;
vec3 grass_layer_weights(vec2 uv){

 vec2 p=uv*10./grass_patch_feet+vec2(grass_patch_seed*.73,grass_patch_seed*1.31);
 float dry=grass_patch_mask(p,grass_dry_coverage);
 float worn=grass_patch_mask(p+vec2(43.,19.),grass_worn_coverage);
 if(grass_layers_enabled<.5){dry=0.;worn=0.;}
 vec3 w=vec3((1.-dry)*(1.-worn),dry*(1.-worn),worn);
 vec2 paint_uv=(grass_paint_position.xz-grass_paint_bounds.xy)/grass_paint_bounds.zw;
 vec4 painted=texture(grass_paint_mask,paint_uv);
 w=w*(1.-painted.a)+painted.rgb;
 w/=max(dot(w,vec3(1.)),.00001);
 dry=w.y/max(1.-w.z,.00001);worn=w.z;
 vec3 h=vec3(grass_sample(grass_height_map,uv).r,texture(grass_dry_height,uv).r,texture(grass_worn_height,uv).r);
 if(grass_blend_mode<.5)return w;
 if(grass_blend_mode>1.5 && grass_dissolve_enabled>.5){
  vec2 clusters=uv*120./grass_cluster_inches+vec2(grass_patch_seed*3.1,grass_patch_seed*.91);
  float select_worn=grass_dissolve_select(worn,clusters+vec2(51.,23.),(h.z-h.x)*.22);
  float select_dry=grass_dissolve_select(dry,clusters,(h.y-h.x)*.22);
  return vec3((1.-select_dry)*(1.-select_worn),select_dry*(1.-select_worn),select_worn);
 }
 vec3 score=w+h*.18;
 float peak=max(score.x,max(score.y,score.z));
 w*=max(score-vec3(peak-.22),vec3(0.));
 return w/max(dot(w,vec3(1.)),.00001);
}
float grass_layer_height(vec2 uv){
 if(single_ground_material)return grass_sample(grass_height_map,uv).r;
 vec3 w=grass_layer_weights(uv);
 return dot(w,vec3(grass_sample(grass_height_map,uv).r,texture(grass_dry_height,uv).r,texture(grass_worn_height,uv).r));
}
float grass_layer_ao(vec2 uv){
 if(single_ground_material)return grass_sample(grass_ao_map,uv).r;
 vec3 w=grass_layer_weights(uv);
 return dot(w,vec3(grass_sample(grass_ao_map,uv).r,texture(grass_dry_ao,uv).r,texture(grass_worn_ao,uv).r));
}
mat3 grass_uv_frame(vec2 uv,vec3 position,vec3 normal){
 vec3 n=normalize(normal),dx=dFdx(position),dy=dFdy(position);
 vec2 ux=dFdx(uv),uy=dFdy(uv);float det=ux.x*uy.y-ux.y*uy.x;
 vec3 t=vec3(1.,0.,0.),b=vec3(0.,0.,1.);
 if(abs(det)>1e-12){t=(dx*uy.y-dy*ux.y)/det;b=(dy*ux.x-dx*uy.x)/det;}
 t=normalize(t-n*dot(t,n));b=normalize(b-n*dot(b,n));
 return mat3(t,b,n);
}
vec2 grass_relief_uv(vec2 uv,vec3 position,vec3 normal){
 if(!grass_pbr_enabled)return uv;
 uv*=GRASS_TEXTURE_REPEAT*10./terrain_base_feet;
 mat3 frame=grass_uv_frame(uv,position,normal);
 vec3 view=normalize(grass_camera_position-position);
 vec2 lateral=vec2(dot(view,frame[0]),dot(view,frame[1]))/max(abs(dot(view,frame[2])),.25);
 float h=grass_layer_height(uv)-.5;
 return uv-lateral*h*grass_height_world*GRASS_TEXTURE_REPEAT/3.*10./terrain_base_feet;
}
// Reconstruct the outward hemisphere from RG; supplied blue channels contain
// negative Z values and cannot be trusted as tangent-space surface normals.
vec3 grass_decode_normal(vec2 encoded){
 vec2 xy=encoded*2.-1.;
 float length_squared=dot(xy,xy);
 if(length_squared>.999)xy*=sqrt(.999/length_squared);
 return vec3(xy,sqrt(max(1.-dot(xy,xy),.001)));
}
vec3 grass_mapped_normal(vec2 base_uv,vec2 sample_uv,vec3 position,vec3 normal){
 if(grass_normal_strength<=0.)return normalize(normal);
 vec3 mapped=grass_decode_normal(grass_samples(grass_normal_map,sample_uv,true).rg);
 if(!single_ground_material){
 vec3 w=grass_layer_weights(sample_uv);
 mapped=mapped*w.x+grass_decode_normal(texture(grass_dry_normal,sample_uv).rg)*w.y+grass_decode_normal(texture(grass_worn_normal,sample_uv).rg)*w.z;
 }
 mapped.xy*=grass_normal_strength;
 return normalize(grass_uv_frame(base_uv,position,normal)*normalize(mapped));
}

// Preserve map variation within a matte range, rather than treating dark pixels as polish.
uniform float grass_roughness_floor:hint_range(0.0,1.0)=0.85;
float grass_surface_roughness(vec2 uv){
 if(single_ground_material)return mix(grass_roughness_floor,1.,grass_sample(grass_roughness_map,uv).r);
 vec3 w=grass_layer_weights(uv);
 return mix(grass_roughness_floor,1.0,dot(w,vec3(grass_sample(grass_roughness_map,uv).r,texture(grass_dry_roughness,uv).r,texture(grass_worn_roughness,uv).r)));
}

uniform bool grass_luminance_flatten=false;
uniform bool grass_dry_flatten=false;
uniform bool grass_worn_flatten=false;
uniform sampler2D grass_luminance_gain:filter_linear,repeat_enable;
float grass_brightness_gain(vec2 uv){return grass_luminance_flatten?texture(grass_luminance_gain,uv).r:1.;}

vec3 grass_layer_color(sampler2D base,vec2 uv){
 if(single_ground_material)return grass_color_sample(base,uv)*grass_brightness_gain(uv);
 vec3 w=grass_layer_weights(uv);
 vec3 first=texture(grass_dry_albedo,uv).rgb;
 vec3 second=texture(grass_worn_albedo,uv).rgb;
 if(grass_layer_a_source==12.)first=worn_soil(first,texture(grass_dry_height,uv).r);
 if(grass_layer_b_source==12.)second=worn_soil(second,texture(grass_worn_height,uv).r);
 return grass_color_sample(base,uv)*grass_brightness_gain(uv)*w.x+first*(grass_dry_flatten?texture(grass_luminance_gain,uv).r:1.)*w.y+second*(grass_worn_flatten?texture(grass_luminance_gain,uv).r:1.)*w.z;
}

// Ordered overlays. Each mask page has a one-texel gutter for bilinear filtering.
uniform int terrain_count=0;
uniform sampler2DArray terrain_masks:filter_linear,repeat_disable;
uniform sampler2DArray terrain_albedo:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2DArray terrain_normal:filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2DArray terrain_height:filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2DArray terrain_ao:filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2DArray terrain_roughness:filter_linear_mipmap_anisotropic,repeat_enable;
uniform vec4 terrain_rules[8]; // material, placement strength, blend, repeat feet
uniform vec4 terrain_pbr[8]; // normal, roughness floor, AO, specular
uniform vec4 terrain_edge[8]; // cluster inches, height bias, flatten, relief inches

float terrain_alpha(float c,float mode,float dh,vec2 cell,float bias){
 if(c<=0.||c>=1.||mode==1.)return c;
 if(mode==0.)return step(.5,c);
 if(mode==2.)return smoothstep(-.055,.055,c-.5+dh*bias*4.*c*(1.-c));
 return grass_dissolve_select(c,cell,mode==4.?dh*bias:0.);
}
void terrain_stack(vec2 surface,vec3 pos,vec3 wn,mat4 vm,float dry_share,inout vec3 rgb,inout vec3 norm,inout float rough,inout float ao,inout float spec){
 if(terrain_count==0||dry_share<=0.)return;
 vec2 grid=(pos.xz+64.)/16.;
 if(any(lessThan(grid,vec2(0.)))||any(greaterThanEqual(grid,vec2(8.))))return;
 vec2 page=(fract(grid)*128.+1.)/130.;
 float slot=floor(grid.x)+8.*floor(grid.y);
 vec2 dx=dFdx(surface),dy=dFdy(surface);
 mat3 frame=grass_uv_frame(surface,pos,wn);
 vec3 eye=normalize(grass_camera_position-pos);
 vec2 lateral=vec2(dot(eye,frame[0]),dot(eye,frame[1]))/max(abs(dot(eye,frame[2])),.25);
 float below=grass_layer_height(surface/(.15*terrain_base_feet));
 for(int i=0;i<terrain_count;i++){
  vec4 rule=terrain_rules[i],params=terrain_pbr[i],edge=terrain_edge[i];
  float c=textureLod(terrain_masks,vec3(page,slot+float(i)*64.),0.).r*rule.y;
  if(c<=0.)continue;
  float scale=1./(.15*rule.w);
  vec3 uv=vec3(surface*scale,rule.x);
  vec2 x=dx*scale,y=dy*scale;
  float h=textureGrad(terrain_height,uv,x,y).r;
  uv.xy-=lateral*(h-.5)*edge.w/(12.*rule.w);
  float a=terrain_alpha(c,rule.z,h-below,pos.xz*80./edge.x,edge.y)*dry_share;
  if(a<=0.)continue;
  vec3 col=textureGrad(terrain_albedo,uv,x,y).rgb;
  if(int(rule.x)==terrain_worn_index)col=worn_soil(col,textureGrad(terrain_height,uv,x,y).r);
  if(edge.z>.5)col*=textureGrad(grass_luminance_gain,uv.xy,x,y).r;
  vec3 n=grass_decode_normal(textureGrad(terrain_normal,uv,x,y).rg);
  n.xy*=params.x;
  norm=normalize(mix(norm,normalize((vm*vec4(frame*n,0.)).xyz),a));
  rgb=mix(rgb,col,a);
  rough=mix(rough,mix(params.y,1.,textureGrad(terrain_roughness,uv,x,y).r),a);
  ao=mix(ao,mix(1.,textureGrad(terrain_ao,uv,x,y).r,params.z),a);
  spec=mix(spec,params.w,a);
  below=mix(below,h,a);
 }
}
