const states=new Map();
// Volumetric package reconstruction: separate static and dynamic implicit fields.
// Reuses the approved prototype's stable-normal, tangent-circle retreat and
// parabolic/linear package equations; calibrates added volume instead of count.
export function volumeSnow({sites,columns,triangles,lo,nx,nz,step,target,scale,seed}) {
 if(!states.has(seed))states.clear();
 const ny=Math.ceil((Math.max(...sites.map(s=>s.y))-lo[1]+.4)/step),idx=(x,y,z)=>(z*ny+y)*nx+x;
 const clamp=(x,a,b)=>Math.max(a,Math.min(b,x)),dot=(a,b)=>a.reduce((s,v,i)=>s+v*b[i],0),sub=(a,b)=>a.map((v,i)=>v-b[i]),add=(a,b)=>a.map((v,i)=>v+b[i]),mul=(a,s)=>a.map(v=>v*s),cross=(a,b)=>[a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]],norm=a=>mul(a,1/Math.max(1e-12,Math.hypot(...a)));
 const point=(x,y,z)=>[lo[0]+x*step,lo[1]+y*step,lo[2]+z*step];

 // Nearest-triangle signed distance in a narrow band. Corrected outward face
 // normals supply the sign; this preserves sloping and rounded branch surfaces.
 function closest(p,a,b,c){let ab=sub(b,a),ac=sub(c,a),ap=sub(p,a),d1=dot(ab,ap),d2=dot(ac,ap);if(d1<=0&&d2<=0)return a;let bp=sub(p,b),d3=dot(ab,bp),d4=dot(ac,bp);if(d3>=0&&d4<=d3)return b;let vc=d1*d4-d3*d2;if(vc<=0&&d1>=0&&d3<=0)return add(a,mul(ab,d1/(d1-d3)));let cp=sub(p,c),d5=dot(ab,cp),d6=dot(ac,cp);if(d6>=0&&d5<=d6)return c;let vb=d5*d2-d1*d6;if(vb<=0&&d2>=0&&d6<=0)return add(a,mul(ac,d2/(d2-d6)));let va=d3*d6-d5*d4;if(va<=0&&d4-d3>=0&&d5-d6>=0)return add(b,mul(sub(c,b),(d4-d3)/(d4-d3+d5-d6)));let den=1/(va+vb+vc);return add(a,add(mul(ab,vb*den),mul(ac,vc*den)));}
 let state=states.get(seed);
 let wood=state?.wood??new Float32Array(nx*ny*nz).fill(.3);
 if(!state)
 for(let tri of triangles){if(tri.foliage)continue;let low=[0,1,2].map(k=>Math.max(0,Math.floor((Math.min(...tri.p.map(p=>p[k]))-.09-lo[k])/step))),high=[0,1,2].map(k=>Math.min([nx,ny,nz][k]-1,Math.ceil((Math.max(...tri.p.map(p=>p[k]))+.09-lo[k])/step)));
  for(let z=low[2];z<=high[2];z++)for(let y=low[1];y<=high[1];y++)for(let x=low[0];x<=high[0];x++){let p=point(x,y,z),q=closest(p,...tri.p),v=sub(p,q),d=Math.hypot(...v),i=idx(x,y,z);if(d<Math.abs(wood[i]))wood[i]=d*(dot(v,tri.n)>=0?1:-1);}
 }
 // Alpha-covered needle samples have finite support thickness. Transparent
 // card pixels never contribute support; each covered sample represents a cluster.
 if(!state)for(let z=0;z<nz;z++)for(let x=0;x<nx;x++)for(const hit of columns[z*nx+x]){
  if(!hit.triangle?.foliage||hit.underside)continue;
  const cy=hit.y-step*.75;
  for(let zz=Math.max(0,z-3);zz<=Math.min(nz-1,z+3);zz++)for(let xx=Math.max(0,x-3);xx<=Math.min(nx-1,x+3);xx++)for(let y=Math.max(0,Math.floor((cy-lo[1])/step)-4);y<=Math.min(ny-1,Math.ceil((cy-lo[1])/step)+4);y++){
   const q=[Math.abs(xx-x)*step-step*.5,Math.abs(lo[1]+y*step-cy)-step*.75,Math.abs(zz-z)*step-step*.5];
   const d=Math.hypot(...q.map(v=>Math.max(0,v)))+Math.min(0,Math.max(...q)),i=idx(xx,y,zz);
   if(Math.abs(d)<Math.abs(wood[i]))wood[i]=d;
  }
 }
 // Determine inside/outside from complete vertical intersection intervals.
 // A nearest triangle normal gives the wrong sign beside sharp edges and forks.
 if(!state)for(let z=0;z<nz;z++)for(let x=0;x<nx;x++){
  const col=columns[z*nx+x];let hit=0,winding=0;
  for(let y=0;y<ny;y++){const py=lo[1]+y*step;while(hit<col.length&&col[hit].y<py){winding+=col[hit].n[1]<0?1:-1;hit++;}const i=idx(x,y,z);wood[i]=Math.abs(wood[i])*(winding>0?-1:1);}
 }
 let field=state?.field??wood.slice(),changed=state?.changed??new Set(),anchors=state?.anchors??new Map();
 function sample(f,p){let q=p.map((v,i)=>(v-lo[i])/step),a=q.map(Math.floor),t=q.map((v,i)=>v-a[i]);if(a.some((v,i)=>v<0||v>=[nx,ny,nz][i]-1))return .3;let v=0;for(let z=0;z<2;z++)for(let y=0;y<2;y++)for(let x=0;x<2;x++)v+=f[idx(a[0]+x,a[1]+y,a[2]+z)]*(x?t[0]:1-t[0])*(y?t[1]:1-t[1])*(z?t[2]:1-t[2]);return v;}
 const grad=(p)=>norm([0,1,2].map(i=>{let a=[...p],b=[...p];a[i]+=step*.5;b[i]-=step*.5;return sample(field,a)-sample(field,b)}));
 let rng=state?.rng??seed,rand=()=>{rng=(Math.imul(rng,1664525)+1013904223)>>>0;return rng/4294967296;},volume=state?.volume??0,accepted=0,attempts=0;
 const rejects={miss:0,unstable:0,thin:0,retreat:0,noGain:0};
 let candidates=sites.filter(s=>s.exposure>0&&s.n[1]>.35),occ=v=>clamp(.5-v/step,0,1),cell=step**3,AOR=26.1418/8.5*5*Math.PI/180;
 for(let s of candidates)s.volumeRejects=0;
 while(volume<target-1e-9&&attempts++<90000){
  let choice=Math.floor(rand()*candidates.length),s=candidates[choice];if(!s)break;let reject=()=>{s.volumeRejects=(s.volumeRejects||0)+1;if(s.volumeRejects>=24){candidates[choice]=candidates.at(-1);candidates.pop();}};
  let p=[lo[0]+(s.x+rand()-.5)*step,s.y+.3,lo[2]+(s.z+rand()-.5)*step],hit=false;
  let previousY=p[1];
  for(let k=0;k<200&&p[1]>s.y-.05;k++){
   let d=sample(field,p);
   if(d<=0){let low=p[1],high=previousY;for(let j=0;j<16;j++){p[1]=(low+high)/2;if(sample(field,p)<=0)low=p[1];else high=p[1];}p[1]=(low+high)/2;hit=true;break;}
   previousY=p[1];p[1]-=Math.max(step*.04,Math.min(.025,d*.65));
  }
  if(!hit){rejects.miss++;reject();continue;}
  let n=grad(p);for(let k=0;k<24&&n[1]<Math.sin(AOR);k++){let t=sub([0,-1,0],mul(n,-n[1]));p=add(p,mul(norm(t),.01));p=sub(p,mul(n,sample(field,p)));n=grad(p);}if(n[1]<Math.sin(AOR)){rejects.unstable++;reject();continue;}
  // Adapt the support circle to narrow branches instead of discarding every
  // package whose first radius crosses a branch edge. A buried center and
  // at least four rim contacts permit bounded cohesive overhangs. This is a
  // game-scale contact adaptation, not the paper's full physical solver.
  // Test actual field values;
  // the union of package fields is not a reinitialized distance field.
  let r=clamp((s.thickness+Math.max(0,p[1]-s.y))*.5,step*2, .09),alpha=.8,h=0,center=null;
  const u=norm(cross(n,Math.abs(n[0])<.8?[1,0,0]:[0,0,1])),v=cross(n,u);
  for(let trial=0;trial<5;trial++,r*=.72){
   h=Math.min(r,r*Math.tan(Math.asin(clamp(n[1],0,1))-AOR));if(h<step*.08)break;
   const supported=distance=>{const c=sub(p,mul(n,distance));if(sample(field,c)>0)return false;let contacts=0;for(let a=0;a<12;a++)if(sample(field,add(c,add(mul(u,r*Math.cos(a*Math.PI/6)),mul(v,r*Math.sin(a*Math.PI/6)))))<=0)contacts++;return contacts>=4;};
   const limit=h*(1-alpha/2)*.9;
   if(!supported(limit))continue;
   let low=0,high=limit;for(let k=0;k<10;k++){const mid=(low+high)/2;if(supported(mid))high=mid;else low=mid;}
   center=sub(p,mul(n,high));break;
  }
  if(!center){rejects.retreat++;reject();continue;}
  let low=center.map((v,i)=>Math.max(0,Math.floor((v-r*1.6-lo[i])/step))),high=center.map((v,i)=>Math.min([nx,ny,nz][i]-1,Math.ceil((v+r*1.6-lo[i])/step))),updates=[];
  for(let z=low[2];z<=high[2];z++)for(let y=low[1];y<=high[1];y++)for(let x=low[0];x<=high[0];x++){let q=sub(point(x,y,z),center),along=dot(q,n),rad=Math.sqrt(Math.max(0,dot(q,q)-along*along));if(rad>r)continue;let shape=rad<alpha*r?-h/(2*alpha*r*r)*rad*rad+h*(1-alpha/2):h*(1-rad/r);let i=idx(x,y,z),phi=Math.max(along-shape,-along-r*.25,rad-r);if(phi<field[i])updates.push({i,x,y,z,phi});}
  const gain=t=>updates.reduce((v,a)=>v+(occ(field[a.i]+(a.phi-field[a.i])*t)-occ(field[a.i]))*cell,0);
  let amount=gain(1);if(amount<1e-9){rejects.noGain++;reject();continue;}let t=1;if(volume+amount>target){let l=0,r=1;for(let k=0;k<30;k++){let m=(l+r)/2;if(gain(m)>target-volume)r=m;else l=m;}t=(l+r)/2;amount=gain(t);}
  for(let a of updates){field[a.i]+=(a.phi-field[a.i])*t;for(let dz=-1;dz<=0;dz++)for(let dy=-1;dy<=0;dy++)for(let dx=-1;dx<=0;dx++){let x=a.x+dx,y=a.y+dy,z=a.z+dz;if(x>=0&&y>=0&&z>=0&&x<nx-1&&y<ny-1&&z<nz-1)changed.add(idx(x,y,z));}}
  for(const a of updates)anchors.set(a.i,s.y);
  s.volumeRejects=0;volume+=amount;accepted++;
 }
 const corners=[[0,0,0],[1,0,0],[1,1,0],[0,1,0],[0,0,1],[1,0,1],[1,1,1],[0,1,1]],tetra=[[0,5,1,6],[0,1,2,6],[0,2,3,6],[0,3,7,6],[0,7,4,6],[0,4,5,6]],edges=[[0,1],[0,2],[0,3],[1,2],[1,3],[2,3]];let tris=[];
 for(let key of changed){let x=key%nx,y=Math.floor(key/nx)%ny,z=Math.floor(key/(nx*ny)),ps=corners.map(a=>point(x+a[0],y+a[1],z+a[2])),vs=corners.map(a=>field[idx(x+a[0],y+a[1],z+a[2])]);if(vs.every(v=>v>=0)||vs.every(v=>v<0))continue;
  for(let t of tetra){let poly=[];for(let [i,j]of edges){let a=t[i],b=t[j];if((vs[a]<0)!=(vs[b]<0)){let f=vs[a]/(vs[a]-vs[b]);poly.push(ps[a].map((v,k)=>v+(ps[b][k]-v)*f));}}if(poly.length<3)continue;let m=poly.reduce((v,p)=>add(v,mul(p,1/poly.length)),[0,0,0]);if(sample(wood,m)<.001)continue;let n=grad(m),u=norm(sub(poly[0],m)),v=cross(n,u);poly.sort((a,b)=>Math.atan2(dot(sub(a,m),v),dot(sub(a,m),u))-Math.atan2(dot(sub(b,m),v),dot(sub(b,m),u)));
   for(let k=1;k<poly.length-1;k++)tris.push([poly[0],poly[k+1],poly[k]].map(p=>{let x=clamp(Math.round((p[0]-lo[0])/step),0,nx-1),z=clamp(Math.round((p[2]-lo[2])/step),0,nz-1),col=columns[z*nx+x],below=col.filter(a=>a.site&&a.y<=p[1]+step).at(-1),base=anchors.get(idx(x,clamp(Math.round((p[1]-lo[1])/step),0,ny-1),z))??below?.y??p[1];return [...p.map(q=>q/scale),...grad(p),base/scale,Math.max(0,p[1]-base)/scale];}));
  }
 }
 states.set(seed,{wood,field,changed,anchors,rng,volume});
 console.log("PACKAGE_DIAGNOSTICS",JSON.stringify({target,volume,accepted,attempts,remaining:candidates.length,rejects}));
 return {tris,volume,accepted,attempts,rejects};
}
