// Opaque height-selected trail fringe. All non-albedo textures are linear data.
uniform bool trails_enabled=false;
uniform sampler2D trail_coverage:filter_linear,repeat_disable;
uniform vec4 trail_bounds=vec4(0.,0.,1.,1.);
uniform sampler2D trail_albedo:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D trail_normal:filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D trail_height:filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D trail_ao:filter_linear_mipmap_anisotropic,repeat_enable;
float trail_weight(vec3 position,vec2 surface_uv){
 vec2 mask_uv=(position.xz-trail_bounds.xy)/trail_bounds.zw;
 if(any(lessThan(mask_uv,vec2(0.))) || any(greaterThan(mask_uv,vec2(1.))))return 0.;
 float coverage=texture(trail_coverage,mask_uv).r;
 float hg=grass_pbr_enabled?grass_layer_height(surface_uv/1.5):.5;
 float hd=texture(trail_height,surface_uv/1.5).r;
 float score=2.*(coverage-.5)+(hd-hg)*2.8*4.*coverage*(1.-coverage);
 float edge=max(.04,fwidth(score)*.75);
 float result=smoothstep(-edge,edge,score);
 if(coverage<=.001)return 0.;
 if(coverage>=.999)return 1.;
 return result;
}
