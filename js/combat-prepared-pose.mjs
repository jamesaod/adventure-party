// Per-actor, one-frame pose snapshots. Rendering borrows the shared rig only
// synchronously and restores its previous state even when a draw throws.
function capture(root, saved){
 const nodes=[];root.traverse(node=>nodes.push(node));
 if(!saved||saved.nodes.length!==nodes.length||nodes.some((n,i)=>saved.nodes[i]!==n)){
  saved={nodes,data:new Float64Array(nodes.length*44),morphs:nodes.map(n=>n.morphTargetInfluences?new Float64Array(n.morphTargetInfluences.length):null)};
 }
 nodes.forEach((n,i)=>{let k=i*44;const a=saved.data;
  n.position.toArray(a,k);k+=3;n.quaternion.toArray(a,k);k+=4;n.scale.toArray(a,k);k+=3;
  n.matrix.toArray(a,k);k+=16;n.matrixWorld.toArray(a,k);k+=16;
  a[k++]=n.visible?1:0;a[k]=n.matrixWorldNeedsUpdate?1:0;
  if(saved.morphs[i])saved.morphs[i].set(n.morphTargetInfluences);
 });return saved;
}
function swapVector(v,a,k,quaternion=false){
 const x=v.x,y=v.y,z=v.z,w=v.w;
 if(quaternion){if(x!==a[k]||y!==a[k+1]||z!==a[k+2]||w!==a[k+3])v.set(a[k],a[k+1],a[k+2],a[k+3]);}
 else v.set(a[k],a[k+1],a[k+2]);
 a[k]=x;a[k+1]=y;a[k+2]=z;if(quaternion)a[k+3]=w;
}
function swapMatrix(matrix,a,k){for(let j=0;j<16;j++){const old=matrix.elements[j];matrix.elements[j]=a[k+j];a[k+j]=old;}}
function swap(saved){
 const a=saved.data;
 for(let i=0;i<saved.nodes.length;i++){
  const n=saved.nodes[i],k=i*44;
  swapVector(n.position,a,k);swapVector(n.quaternion,a,k+3,true);swapVector(n.scale,a,k+7);
  swapMatrix(n.matrix,a,k+10);swapMatrix(n.matrixWorld,a,k+26);
  const visible=n.visible,dirty=n.matrixWorldNeedsUpdate;n.visible=!!a[k+42];a[k+42]=visible?1:0;n.matrixWorldNeedsUpdate=!!a[k+43];a[k+43]=dirty?1:0;
  const morph=saved.morphs[i];if(morph)for(let j=0;j<morph.length;j++){const old=n.morphTargetInfluences[j];n.morphTargetInfluences[j]=morph[j];morph[j]=old;}
 }
}
export function createPreparedPoseCache(){
 const entries=new WeakMap();
 return {
  save(entity,frame,width,epoch,pose,seconds=entity.walkPresentation?.seconds){
   const prior=entries.get(entity),entry={frame,width,epoch,pose,seconds,
    ammo:entity.missileAmmoQuantity,aim:entity.rangedAim,poseKey:pose.asset.workshopPoseKey,
    saved:capture(pose.asset.group,prior?.saved)};entries.set(entity,entry);
  },
  has(entity,frame,width,epoch,seconds=entity?.walkPresentation?.seconds){
   const e=entity&&entries.get(entity);
   return !!(e&&entity.alive&&e.frame===frame&&e.width===width&&e.epoch===epoch&&e.seconds===seconds&&e.ammo===entity.missileAmmoQuantity&&e.aim===entity.rangedAim);
  },
  use(entity,frame,width,epoch,draw,seconds=entity?.walkPresentation?.seconds){
   const e=entity&&entries.get(entity);
   if(!e||!entity.alive||e.frame!==frame||e.width!==width||e.epoch!==epoch||e.seconds!==seconds||e.ammo!==entity.missileAmmoQuantity||e.aim!==entity.rangedAim)return draw(null);
   const {asset}=e.pose,root=asset.group;
   // A changed attachment hierarchy must use normal sampling.
   const nodes=[];root.traverse(n=>nodes.push(n));
   if(nodes.length!==e.saved.nodes.length||nodes.some((n,i)=>n!==e.saved.nodes[i]))return draw(null);
   const key=asset.workshopPoseKey;
   swap(e.saved);asset.workshopPoseKey=e.poseKey;
   try{return draw(e.pose);}finally{swap(e.saved);asset.workshopPoseKey=key;}
  }
 };
}
