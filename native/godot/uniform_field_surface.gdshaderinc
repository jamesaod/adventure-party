 float turf=0.;
 if(profile==0 && !textured_grass){
  turf=(1.-wear)*(1.-pool);
  vec3 field_n=normalize((INV_VIEW_MATRIX*vec4(NORMAL,0.)).xyz);
  vec2 base_uv=ground_position/3.;
  vec2 detail_uv=grass_relief_uv(base_uv,grass_paint_position,field_n);
  vec3 field_rgb=grass_layer_color(combat_grass_texture,detail_uv)*meadow_tint(ground_position);

  vec3 mapped=grass_mapped_normal(base_uv,detail_uv,grass_paint_position,field_n);
  float rough=grass_surface_roughness(detail_uv);
  float occlusion=grass_layer_ao(detail_uv);
  float coverage=texture(tree_wear_map,(ground_position+64.)/128.).r;
  mat3 frame=grass_uv_frame(base_uv,grass_paint_position,field_n);
  vec2 dx=dFdx(detail_uv),dy=dFdy(detail_uv);
  if(coverage>0.){
   float fringe=4.*coverage*(1.-coverage);
   coverage=clamp(coverage+fringe*.72*(grass_variation_noise(ground_position/.85)-.5),0.,1.);
   float h=textureGrad(grass_worn_height,detail_uv,dx,dy).r;
   float worn=grass_dissolve_select(coverage,ground_position/.13,(h-.4)*.2);
   field_rgb=mix(field_rgb,worn_soil(textureGrad(grass_worn_albedo,detail_uv,dx,dy).rgb,h),worn);
   vec3 wn=grass_decode_normal(textureGrad(grass_worn_normal,detail_uv,dx,dy).rg);
   wn.xy*=grass_normal_strength;
   mapped=normalize(mix(mapped,normalize(frame*wn),worn));
   rough=mix(rough,mix(grass_roughness_floor,1.,textureGrad(grass_worn_roughness,detail_uv,dx,dy).r),worn);
   occlusion=mix(occlusion,textureGrad(grass_worn_ao,detail_uv,dx,dy).r,worn);
  }
  ALBEDO=mix(mix(field_rgb,wet_soil,wear),wet_bed,pool);
  NORMAL=normalize(mix(NORMAL,(VIEW_MATRIX*vec4(mapped,0.)).xyz,turf));
  NORMAL_MAP=vec3(.5,.5,1.);
  ROUGHNESS=mix(.95,rough,turf);
  AO=mix(1.,occlusion,grass_ao_strength*turf);
 }
