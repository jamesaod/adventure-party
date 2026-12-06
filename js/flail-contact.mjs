import {findHumanoidBone} from './humanoid-rig.mjs';
// Mesh-fitted bone capsules, sampled in the same metre space as the bake.
export function createFlailBodyContacts(T,root,{toPoint=p=>p,height=null,radiusScales={}}={}){
 const roles=['hips','chest','neck','head',...['left','right'].flatMap(s=>['UpperArm','ForeArm','Hand','UpperLeg','LowerLeg','Foot'].map(r=>s+r))];
 const bones=Object.fromEntries(roles.map(role=>[role,findHumanoidBone(root,role)]));
 // SkinnedMesh.updateMatrixWorld refreshes bindMatrixInverse after cloning or reparenting.
 root.updateWorldMatrix(true,false);
 root.updateMatrixWorld(true);
 const point=bone=>toPoint(bone.getWorldPosition(new T.Vector3())).toArray();
 if(!height){const head=bones.head&&point(bones.head),foot=bones.leftFoot&&point(bones.leftFoot);height=head&&foot?Math.abs(head[1]-foot[1])*1.12:1.8;}
 const links=[['hips','chest',.105],['chest','neck',.12],['head','head',.085],...['left','right'].flatMap(s=>[['chest',s+'UpperArm',.045],[s+'Hand',s+'Hand',.025],[s+'Foot',s+'Foot',.04],[s+'UpperArm',s+'ForeArm',.045],[s+'ForeArm',s+'Hand',.035],[s+'UpperLeg',s+'LowerLeg',.065],[s+'LowerLeg',s+'Foot',.045]])].filter(([a,b])=>bones[a]&&bones[b]);
 // Fit once, using the skinned surface (including modeled clothing/armor).
 // Dominant-weight bone ancestry keeps a bent arm from being fitted to the torso.
 const segments=links.map(([a,b,r])=>({a:point(bones[a]),b:point(bones[b]),radius:height*r}));
 const v=new T.Vector3();
 root.traverse(mesh=>{
  if(!mesh.isSkinnedMesh||!mesh.visible)return;
  const geometry=mesh.geometry,weights=geometry.attributes.skinWeight,indices=geometry.attributes.skinIndex;
  if(!weights||!indices)return;
  mesh.skeleton.update();
  for(let i=0;i<geometry.attributes.position.count;i++){
   let strongest=0;for(let k=1;k<4;k++)if(weights.getComponent(i,k)>weights.getComponent(i,strongest))strongest=k;
   let bone=mesh.skeleton.bones[indices.getComponent(i,strongest)],candidates=[];
   while(bone&&!candidates.length){candidates=links.flatMap(([a,b],j)=>bones[a]===bone||bones[b]===bone?[j]:[]);bone=bone.parent;}
   if(!candidates.length)continue;
   const p=toPoint(mesh.localToWorld(mesh.getVertexPosition(i,v))).toArray();
   let best=candidates[0],distance=Infinity;
   for(const j of candidates){const c=segments[j],d=distanceToSegment(p,c.a,c.b);if(d<distance){distance=d;best=j;}}
   segments[best].radius=Math.max(segments[best].radius,distance+height*.003);
  }
 });
 return ()=>links.map(([a,b,r],index)=>({id:a+":"+b,a:point(bones[a]),b:point(bones[b]),radius:segments[index].radius*(radiusScales[a+":"+b]??1)}));
}
export function resolveFlailContacts(ball,tip,length,{groundY=null,ballRadius=.15,capsules=[]}={}){
 const p=[...ball],normals=[];
 for(let pass=0;pass<24;pass++){
  const d=p.map((v,i)=>v-tip[i]),distance=Math.hypot(...d);
  if(distance>length)for(let i=0;i<3;i++)p[i]=tip[i]+d[i]*length/distance;
  let hit=false;
  for(const c of capsules){
   const ab=c.b.map((v,i)=>v-c.a[i]),den=ab.reduce((s,v)=>s+v*v,0),u=den?Math.max(0,Math.min(1,p.reduce((s,v,i)=>s+(v-c.a[i])*ab[i],0)/den)):0;
   const nearest=c.a.map((v,i)=>v+u*ab[i]),delta=p.map((v,i)=>v-nearest[i]),dist=Math.hypot(...delta),radius=c.radius+ballRadius;
   if(dist<radius){const n=dist>1e-10?delta.map(v=>v/dist):[1,0,0];for(let i=0;i<3;i++)p[i]=nearest[i]+n[i]*radius;normals.push(n);hit=true;}
  }
  if(groundY!==null&&p[1]<groundY+ballRadius){p[1]=groundY+ballRadius;normals.push([0,1,0]);hit=true;}
  if(!hit)break;
 }
 return {ball:p,normals};
}

function distanceToSegment(p,a,b){
 const ab=b.map((v,i)=>v-a[i]),den=ab.reduce((s,v)=>s+v*v,0),u=den?Math.max(0,Math.min(1,p.reduce((s,v,i)=>s+(v-a[i])*ab[i],0)/den)):0;
 return Math.hypot(...p.map((v,i)=>v-a[i]-u*ab[i]));
}
