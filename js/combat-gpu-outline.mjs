import * as THREE from '../assets/vendor/three/three.module.min.js';
import {combatPerformance as perf} from './combat-performance.mjs';
export function createGpuOutline(renderer,flush,getView,onPaint,materialFactory=parameters=>new THREE.ShaderMaterial(parameters)){
 const target=new THREE.WebGLRenderTarget(1,1,{depthBuffer:true}),occlusion=new THREE.CanvasTexture(null);
 occlusion.generateMipmaps=false;occlusion.minFilter=occlusion.magFilter=THREE.LinearFilter;
 const masks=new Map();
 function maskTexture(mask){let entry=masks.get(mask);if(entry&&(entry.width!==mask.width||entry.height!==mask.height)){entry.texture.dispose();entry.target.dispose();masks.delete(mask);entry=null;}
 if(!entry){const texture=new THREE.CanvasTexture(mask);texture.generateMipmaps=false;texture.minFilter=texture.magFilter=THREE.LinearFilter;entry={texture,target:new THREE.WebGLRenderTarget(mask.width,mask.height,{depthBuffer:true}),width:mask.width,height:mask.height,revision:undefined};}
 masks.delete(mask);masks.set(mask,entry);if(entry.revision!==mask._combatOutlineRevision||mask._combatOutlineRevision===undefined){entry.texture.needsUpdate=true;entry.revision=mask._combatOutlineRevision;perf.count('outlineMaskUploads');}
 while(masks.size>32){const key=masks.keys().next().value;masks.get(key).texture.dispose();masks.get(key).target.dispose();masks.delete(key);}return entry;}

 const scene=new THREE.Scene(),camera=new THREE.OrthographicCamera(-1,1,1,-1,0,1),material=materialFactory({transparent:true,depthTest:false,depthWrite:false,toneMapped:false,
 uniforms:{shape:{value:target.texture},occlusion:{value:occlusion},texel:{value:new THREE.Vector2()},radius:{value:1},color:{value:new THREE.Color()},alpha:{value:new THREE.Vector2()},rect:{value:new THREE.Vector4()},viewport:{value:new THREE.Vector2()}},
 vertexShader:'uniform vec4 rect;uniform vec2 viewport;varying vec2 vUv;void main(){vUv=uv;vec2 p=rect.xy+vec2(uv.x,1.-uv.y)*rect.zw;gl_Position=vec4(p.x/viewport.x*2.-1.,1.-p.y/viewport.y*2.,0.,1.);}',
 fragmentShader:`uniform sampler2D shape,occlusion;uniform vec2 texel,alpha;uniform float radius;uniform vec3 color;varying vec2 vUv;
 void main(){float coverage=texture2D(occlusion,vUv).a;if(coverage<=0.)discard;float center=texture2D(shape,vUv).a,nearby=0.;for(int i=0;i<12;i++){float angle=float(i)*.5235987756;vec2 delta=vec2(cos(angle),sin(angle))*texel*radius;nearby=max(nearby,texture2D(shape,vUv+delta).a);}float opacity=max(0.,nearby-center)*alpha.y*coverage;if(opacity<.001)discard;gl_FragColor=vec4(color,opacity);}`});
 const mesh=new THREE.Mesh(new THREE.PlaneGeometry(2,2),material);mesh.frustumCulled=false;scene.add(mesh);
 return {draw(callback,{mask,left,top,color,active,daylight,shapeCache=null}){
  flush();const view=getView(),old=renderer.getRenderTarget(),clear=renderer.getClearColor(new THREE.Color()),clearAlpha=renderer.getClearAlpha();
  const entry=maskTexture(mask),target=entry.target;material.uniforms.shape.value=target.texture;
  try{
   const reusable=shapeCache&&entry.shapeOwner===shapeCache.owner&&entry.shapeKey===shapeCache.key;
   if(reusable)perf.count('outlineShapeCacheHits');
   else{renderer.setRenderTarget(target);renderer.setClearColor(0,0);renderer.clear(true,true,false);callback(renderer);entry.shapeOwner=shapeCache?.owner;entry.shapeKey=shapeCache?.key;perf.count('outlineShapeBuilds');}
   renderer.setRenderTarget(old);
   // WebGL2 storage is immutable. Poses/zoom change mask sizes, even on reused canvases.
   material.uniforms.occlusion.value=entry.texture;
   const u=material.uniforms;u.texel.value.set(1/mask.width,1/mask.height);u.radius.value=.5/view.zoom;u.color.value.setStyle(color,THREE.SRGBColorSpace).convertLinearToSRGB();u.alpha.value.set(.45+.4*daylight,Math.min(1,(active?.92:.78)+daylight*.1));
   u.rect.value.set(view.anchor.x+(left-view.anchor.x)*view.zoom,view.anchor.y+(top-view.anchor.y)*view.zoom,mask.width*view.zoom,mask.height*view.zoom);u.viewport.value.set(view.width,view.height);
   renderer.render(scene,camera);perf.count('gpuOutlinePasses');onPaint();return true;
  }finally{renderer.setRenderTarget(old);renderer.setClearColor(clear,clearAlpha);}
 },dispose(){target.dispose();occlusion.dispose();for(const entry of masks.values()){entry.texture.dispose();entry.target.dispose();}masks.clear();mesh.geometry.dispose();material.dispose();}};
}
