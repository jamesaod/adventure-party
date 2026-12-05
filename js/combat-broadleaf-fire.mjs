import * as T from '../assets/vendor/three/three.module.min.js';
import {createBranchPlumes} from './tree-fire-plumes.mjs';
import {createSmokeAtlas} from './tree-fire-smoke-atlas.mjs';

export async function createBroadleafFire(){
 const atlas=await new T.TextureLoader().loadAsync(new URL('../assets/effects/tree-fire/ground-fire-02.png',import.meta.url).href);
 atlas.minFilter=atlas.magFilter=T.LinearFilter;atlas.generateMipmaps=false;
 const smokeAtlas=createSmokeAtlas(),cache=new Map();
 const quad=new T.PlaneGeometry(1,1);quad.translate(0,.5,0);
 const uniforms={atlas:{value:atlas},clock:{value:0},phase:{value:0}};
 const material=new T.ShaderMaterial({uniforms,transparent:true,depthWrite:false,side:T.DoubleSide,forceSinglePass:true,
 vertexShader:'varying vec2 vUv;void main(){vUv=uv;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',
 fragmentShader:`uniform sampler2D atlas;uniform float clock,phase;varying vec2 vUv;
 vec3 frame(float f){return texture2D(atlas,(vec2(mod(f,8.),11.-floor(f/8.))+clamp(vUv,.005,.995))/vec2(8.,12.)).rgb;}
 vec3 seq(float f){return mix(frame(floor(f)),frame(min(95.,floor(f)+1.)),fract(f));}
 void main(){float t=mod(clock+phase,3.75);vec3 c=seq(t*24.);
 if(t>3.5)c=mix(c,seq((t-3.5)*24.),smoothstep(3.5,3.75,t));
 float peak=max(c.r,max(c.g,c.b)),hot=smoothstep(.02,.15,c.r-c.b),base=smoothstep(.006,.16,peak);
 float width=mix(.055,.5,smoothstep(0.,.28,vUv.y));
 float a=base*hot*(1.-smoothstep(width*.65,width,abs(vUv.x-.5)));
 if(a<.003)discard;gl_FragColor=vec4(mix(c*.7,c*1.4,hot)/max(.15,base),a);}`});
 material.userData.combatTreeFire='atlas';
 function prepare(model){
  model.updateMatrixWorld(true);const bounds=new T.Box3().setFromObject(model),scale=bounds.getSize(new T.Vector3()).y/25;
  const box=new T.Box3(bounds.min.clone().divideScalar(scale),bounds.max.clone().divideScalar(scale)),wood=[],crown=[];
  model.traverse(mesh=>{if(!mesh.isMesh||mesh.userData.fallingLeaf)return;const foliage=mesh.material.alphaTest>0,p=mesh.geometry.attributes.position;
   for(let i=0;i<p.count;i+=foliage?19:7){const v=new T.Vector3().fromBufferAttribute(p,i).applyMatrix4(mesh.matrixWorld).divideScalar(scale);if(v.y>=0)(foliage?crown:wood).push(v);}
  });
  const low=wood.filter(p=>p.y<2),center=new T.Vector3();for(const p of low)center.add(p);if(low.length)center.divideScalar(low.length);else box.getCenter(center);
  const size=box.getSize(new T.Vector3()),clearance=Math.max(2,Math.min(size.x,size.z)*.23),anchors=[];
  for(const p of wood){if(p.y<=7||p.y>=22||Math.hypot(p.x-center.x,p.z-center.z)<=clearance)continue;if(anchors.every(a=>a.distanceTo(p)>3))anchors.push(p);if(anchors.length===12)break;}
  const group=new T.Group();group.scale.setScalar(scale);const cards=[];
  anchors.forEach((p,i)=>{const card=new T.Mesh(quad,material);card.position.copy(p);card.userData.phase=((i*37+13)%90)/24;
   card.onBeforeRender=()=>{uniforms.phase.value=card.userData.phase+group.userData.phase;material.uniformsNeedUpdate=true;};
   card.frustumCulled=false;group.add(card);cards.push(card);
  });
  const plumes=createBranchPlumes(group,anchors,smokeAtlas,[{crownSamples:crown.filter(p=>p.y>7),samples:wood}]);
  const record={group,cards,plumes,box,scale};cache.set(model,record);return record;
 }
 const relative=new T.Quaternion(),yawRotation=new T.Quaternion(),stepRotation=new T.Quaternion(),up=new T.Vector3(0,1,0),direction=new T.Vector3(),windDirection=new T.Vector2();
 return {
  prepare,
  update(model,camera,{time,phase=0,yaw=0,viewRotation=0,wind=0,count=192}){
   const r=cache.get(model)||prepare(model);r.group.rotation.y=yaw;r.group.userData.phase=phase*3.75;
   uniforms.clock.value=time;relative.setFromAxisAngle(up,-yaw).multiply(camera.quaternion);
   const budget=Math.max(0,Math.min(1,count/192));let cardIndex=0;for(const card of r.cards){card.visible=cardIndex++<Math.ceil(r.cards.length*budget);
    card.quaternion.copy(relative);let h=6*(1676/2160);
    // Whole-card fitting across six views preserves tips and fixed branch pivots.
    for(let step=0;step<6;step++){yawRotation.setFromAxisAngle(up,step*Math.PI/3);stepRotation.copy(yawRotation).multiply(relative);
     for(const x of [-.5,.5])for(const y of [0,1]){
      direction.set(x*(3336/1676),y,0).applyQuaternion(stepRotation);
      for(const axis of ['x','y','z']){const d=direction[axis];if(Math.abs(d)>1e-6)h=Math.min(h,((d>0?r.box.max[axis]:r.box.min[axis])-card.position[axis])/d);}
     }
    }
    card.scale.set(Math.max(0,h)*(3336/1676),Math.max(0,h),1);
   }
   // Weather direction is world-fixed; only the view rotation changes its projection.
   const a=viewRotation*Math.PI/3+yaw,c=Math.cos(a),s=Math.sin(a);
   windDirection.set(c*.8-s*.6,s*.8+c*.6);
   r.plumes.update({mode:'library',onBranches:true,time:time+phase*7,wind:wind*1.2,density:1.8,intensity:1,smoke:true,embers:true,scale:r.scale,windDirection});
   r.plumes.smoke.geometry.instanceCount=Math.ceil(r.cards.length*8*budget);r.plumes.embers.geometry.instanceCount=Math.ceil(144*budget);r.group.visible=count>0;
   return r.group;
  },
  // Includes highest smoke, strongest wind and billboard radius; excludes game logic.
  padding(model){return (cache.get(model)?.scale||8)*40;},
  diagnostics(){return [...cache.values()].map(r=>({cards:r.cards.length,smoke:r.plumes.smoke.geometry.instanceCount,embers:r.plumes.embers.geometry.instanceCount,scale:r.scale}));},
  dispose(){for(const r of cache.values()){r.group.removeFromParent();r.plumes.group.traverse(m=>{if(m.isMesh){m.geometry.dispose();m.material.dispose();}});}cache.clear();quad.dispose();material.dispose();atlas.dispose();smokeAtlas.dispose();}
 };
}


