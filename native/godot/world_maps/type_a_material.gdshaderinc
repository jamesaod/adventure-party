// Type A Rock graph. All coordinates/normals in Blender Z-up space.
uniform sampler2D author_curves:filter_linear,repeat_disable;
uniform vec4 stone_color=vec4(.2445042133,.2065543234,.1833566576,1.);
uniform vec4 moss_color=vec4(.1233240217,.061420083,.0279999841,1.);
uniform vec4 grass_color=vec4(.1466145962,.2082217783,.0145597644,1.);
vec4 type_a_curve_sample(float x,float row){
 return textureLod(author_curves,vec2((clamp(x,0.,1.)*256.+.5)/257.,row),0.);
}
vec3 type_a_curve(vec3 c,float row){
 vec3 q=vec3(type_a_curve_sample(c.r,row).a,type_a_curve_sample(c.g,row).a,type_a_curve_sample(c.b,row).a);
 return vec3(type_a_curve_sample(q.r,row).r,type_a_curve_sample(q.g,row).g,type_a_curve_sample(q.b,row).b);
}
// Test-rig isolation of Blender Mix.003; affects grass color only.
uniform bool bypass_grass_stone_overlay=true;
uniform bool use_material_cache=false;
uniform vec4 cache_bounds_0=vec4(-3.,-3.,6.,6.);
uniform sampler2D cache_0_0:filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D cache_0_1:filter_linear_mipmap_anisotropic,repeat_disable;
uniform vec4 cache_bounds_1=vec4(-3.,-3.,6.,6.);
uniform sampler2D cache_1_0:filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D cache_1_1:filter_linear_mipmap_anisotropic,repeat_disable;
uniform vec4 cache_bounds_2=vec4(-3.,-3.,6.,6.);
uniform sampler2D cache_2_0:filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D cache_2_1:filter_linear_mipmap_anisotropic,repeat_disable;
vec4 type_a_cached(vec2 uv,int plane,int channel,bool height_only){
 vec4 bounds=plane==0?cache_bounds_0:(plane==1?cache_bounds_1:cache_bounds_2);
 vec2 q=(uv-bounds.xy)/bounds.zw;
 vec2 dx=dFdx(uv)/bounds.zw,dy=dFdy(uv)/bounds.zw;
 if(plane==0){if(channel==0)return textureGrad(cache_0_0,q,dx,dy);return height_only?textureLod(cache_0_1,q,0.):textureGrad(cache_0_1,q,dx,dy);}
 if(plane==1){if(channel==0)return textureGrad(cache_1_0,q,dx,dy);return height_only?textureLod(cache_1_1,q,0.):textureGrad(cache_1_1,q,dx,dy);}
 if(channel==0)return textureGrad(cache_2_0,q,dx,dy);return height_only?textureLod(cache_2_1,q,0.):textureGrad(cache_2_1,q,dx,dy);
}
float type_a_cached_roughness(vec2 uv,int plane){
 vec4 b=plane==0?cache_bounds_0:(plane==1?cache_bounds_1:cache_bounds_2);vec2 q=(uv-b.xy)/b.zw;
 if(plane==0)return textureLod(cache_0_0,q,0.).a;
 if(plane==1)return textureLod(cache_1_0,q,0.).a;
 return textureLod(cache_2_0,q,0.).a;
}
StoneResult type_a_planar(vec2 uv,int plane){
 if(!use_material_cache)return source_stone(uv,stone_color.rgb,moss_color.rgb);
 vec4 c=type_a_cached(uv,plane,0,false),h=type_a_cached(uv,plane,1,false);
 StoneResult s;s.color=c.rgb;s.roughness=type_a_cached_roughness(uv,plane);s.height=h.r+h.b/1024.;s.moss=h.g;return s;
}
float type_a_planar_height(vec2 uv,int plane){
 if(use_material_cache){vec4 h=type_a_cached(uv,plane,1,true);return h.r+h.b/1024.;}
 vec3 p=vec3(uv,0.);
 float noise=source_fbm(p*2.700000048,4.099999905,.779999971,2.099999905);
 vec3 c=vec3(mix(.149685964,.676166534,source_remap(noise,.299999982,.799999952)));
 float ridged=source_ridged(p*1.600000143);
 c=mix(c,c*vec3(.538088262,.543628037,.495890379),source_remap(ridged,.199999988,.499999911));
 // MULTIFRACTAL detail=0 outputs 1+snoise, not normalized fBM.
 float low=smoothstep(.699999928,1.,1.+sn3(p*.500000238));
 float g=source_gabor(uv*1.700000286);
 c=mix(c,c*.570938826,clamp(low+g,0.,1.));
 float vor=source_remap(source_voronoi(uv*.400000185),.099999994,.300000012);
 c=mix(c,source_overlay(c,vec3(.625622034)),clamp(1.-low-vor,0.,1.));
 return dot(c,vec3(1./3.));
}
float type_a_height(vec3 p,vec3 n){
 vec3 w=abs(n);w/=max(dot(w,vec3(1.)),1e-10);
 float h=0.;
 if(w.z>0.)h+=type_a_planar_height(p.xy,0)*w.z;
 if(w.y>0.)h+=type_a_planar_height(p.xz,1)*w.y;
 if(w.x>0.)h+=type_a_planar_height(p.yz,2)*w.x;
 return h;
}
struct TypeAResult {vec3 color;float roughness;};
TypeAResult type_a_material(vec3 p,vec3 generated,vec3 n,vec3 local_n,bool grass_enabled){
 vec3 w=abs(n);w/=max(dot(w,vec3(1.)),1e-10);
 vec3 rock=vec3(0.);float moss=0.;float rough=0.;
 if(w.z>0.){StoneResult s=type_a_planar(p.xy,0);rock+=s.color*w.z;moss+=s.moss*w.z;rough+=s.roughness*w.z;}
 if(w.y>0.){StoneResult s=type_a_planar(p.xz,1);rock+=s.color*w.y;moss+=s.moss*w.y;rough+=s.roughness*w.y;}
 if(w.x>0.){StoneResult s=type_a_planar(p.yz,2);rock+=s.color*w.x;moss+=s.moss*w.x;rough+=s.roughness*w.x;}
 // Original evaluated Rock material: no hand-tuned meadow or edge substitute.
 vec3 grass=source_overlay(vec3(moss),grass_color.rgb);
 if(!bypass_grass_stone_overlay)grass=source_overlay(grass,vec3(2.*max(rock.r,max(rock.g,rock.b))));
 float v=source_remap(source_fbm(generated*5.,3.,.5,2.),.299999982,.900000095);
 grass=mix(grass,type_a_curve(grass,.25),v);
 grass=clamp(mix(type_a_curve(grass,.75),grass,source_remap(w.z,.299999982,.599999905)),vec3(0.),vec3(1.));
 float mask=grass_enabled?source_remap(local_n.z,.449999988,.560000062):0.;
 TypeAResult result;result.color=mix(rock,grass,mask);result.roughness=mix(rough,.800000072,mask);return result;
}
// Offset evaluation + authored .1-pixel width, .201 distance, .675 strength.
// Surface-gradient formulation, independently expressed from the Cycles Apache-2.0 reference.
vec3 type_a_bump(vec3 p,vec3 n,vec3 dx,vec3 dy,vec3 ndx,vec3 ndy){
 float h=type_a_height(p,n);
 float hx=type_a_height(p+dx*.1,normalize(n+ndx*.1));
 float hy=type_a_height(p+dy*.1,normalize(n+ndy*.1));
 vec3 rx=cross(dy,n),ry=cross(n,dx);float det=dot(dx,rx);
 if(abs(det)<1e-18)return n;
 vec3 b=.1*abs(det)*n-.200999990*sign(det)*((hx-h)*rx+(hy-h)*ry);
 if(dot(b,b)<1e-30)return n;
 return normalize(mix(n,normalize(b),.675000012));
}

