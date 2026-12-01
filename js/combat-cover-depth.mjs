import * as THREE from '../assets/vendor/three/three.module.min.js';

export function coverDepthRequested(search=globalThis.location?.search||''){
 return new URLSearchParams(search).get('coverRenderer')!=='legacy';
}
// A painter-depth mask: retain the established foot/corpse ordering, not the
// incompatible local Z ranges of the separately rendered model cameras.
export function createCoverDepthMask(renderer){
 const target=new THREE.WebGLRenderTarget(1,1,{depthBuffer:false,stencilBuffer:false,minFilter:THREE.NearestFilter,magFilter:THREE.NearestFilter});
 const scene=new THREE.Scene(),materials=new Map(),clearColor=new THREE.Color();
 const uniforms={coverDepthMask:{value:target.texture},coverDepthEnabled:{value:false},coverDepthRange:{value:new THREE.Vector2()},coverDepthSize:{value:new THREE.Vector2(1,1)}};
 let actor=null,draws=0;
 const actorDepth={value:0};
 return {uniforms,get active(){return uniforms.coverDepthEnabled.value;},
  begin(width,height,actors){
   actor=null;draws=0;uniforms.coverDepthEnabled.value=actors.length>0;
   const depths=actors.map(a=>a.sortY).filter(Number.isFinite);
   if(depths.length!==actors.length){uniforms.coverDepthEnabled.value=false;return;}
   const min=Math.min(...depths)-1,max=Math.max(...depths)+1;
   uniforms.coverDepthRange.value.set(min,max-min);uniforms.coverDepthSize.value.set(width,height);
   target.setSize(width,height);
   const previous=renderer.getRenderTarget(),alpha=renderer.getClearAlpha();renderer.getClearColor(clearColor);
   try{renderer.setRenderTarget(target);renderer.setClearColor(0,0);renderer.clear(true,false,false);}
   finally{renderer.setRenderTarget(previous);renderer.setClearColor(clearColor,alpha);}
  },
  actor(sortY){actor=Number.isFinite(sortY)?sortY:null;actorDepth.value=actor===null?0:(actor-uniforms.coverDepthRange.value.x)/uniforms.coverDepthRange.value.y;},
  capture(mesh,camera){
   if(actor===null||!uniforms.coverDepthEnabled.value)return;
   const original=mesh.material;
   let material=materials.get(original);
   if(!material){
    // Reuse the original vertex placement and alpha/discard rules. Only the
    // final color is replaced; no second model render or GPU readback occurs.
    material=renderer.combatMaterials?.coverDepth?renderer.combatMaterials.coverDepth(original,actorDepth):new THREE.ShaderMaterial({defines:{...original.defines},uniforms:{...original.uniforms,coverActorDepth:actorDepth},vertexShader:original.vertexShader,
     fragmentShader:'uniform float coverActorDepth;\n'+original.fragmentShader.replace(/void\s+main\s*\(\s*\)/,'void coverOriginalMain()')+`\nvoid main(){coverOriginalMain();if(gl_FragColor.a<.05)discard;float n=floor(clamp(coverActorDepth,0.,1.)*16777215.+.5);gl_FragColor=vec4(floor(n/65536.),mod(floor(n/256.),256.),mod(n,256.),255.)/255.;}`,
     side:original.side,depthTest:false,depthWrite:false,blending:THREE.NoBlending,toneMapped:false});
    materials.set(original,material);
   }
   const previous=renderer.getRenderTarget();
   try{mesh.material=material;scene.add(mesh);renderer.setRenderTarget(target);renderer.render(scene,camera);draws++;}
   finally{scene.remove(mesh);mesh.material=original;renderer.setRenderTarget(previous);}
  },
  reset(){actor=null;uniforms.coverDepthEnabled.value=false;},
  diagnostics(){return {mode:'depth',active:uniforms.coverDepthEnabled.value,maskDraws:draws,maskBytes:target.width*target.height*4};},
  dispose(){target.dispose();for(const m of materials.values())m.dispose();materials.clear();}
 };
}
