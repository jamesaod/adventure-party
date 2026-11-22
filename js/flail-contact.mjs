import {findHumanoidBone} from './humanoid-rig.mjs';
// Conservative bone capsules, sampled in the same metre space as the bake.
export function createFlailBodyContacts(T,root,{toPoint=p=>p,height=null}={}){
 const roles=['hips','chest','neck','head',...['left','right'].flatMap(s=>['UpperArm','ForeArm','Hand','UpperLeg','LowerLeg','Foot'].map(r=>s+r))];
 const bones=Object.fromEntries(roles.map(role=>[role,findHumanoidBone(root,role)]));
 root.updateWorldMatrix(true,true);
 const point=bone=>toPoint(bone.getWorldPosition(new T.Vector3())).toArray();
 if(!height){const head=bones.head&&point(bones.head),foot=bones.leftFoot&&point(bones.leftFoot);height=head&&foot?Math.abs(head[1]-foot[1])*1.12:1.8;}
 const links=[['hips','chest',.105],['chest','neck',.12],['head','head',.085],...['left','right'].flatMap(s=>[[s+'UpperArm',s+'ForeArm',.045],[s+'ForeArm',s+'Hand',.035],[s+'UpperLeg',s+'LowerLeg',.065],[s+'LowerLeg',s+'Foot',.045]])].filter(([a,b])=>bones[a]&&bones[b]);
 return ()=>links.map(([a,b,r])=>({a:point(bones[a]),b:point(bones[b]),radius:height*r}));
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
