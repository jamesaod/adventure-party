import fs from 'node:fs';
const out='native/godot/generated/branch-pillow';fs.mkdirSync(out,{recursive:true});
const segments=[{a:[-1.8,1,0],b:[0,1.12,0],r0:.22,r1:.18},{a:[0,1.12,0],b:[1.65,1.36,-.8],r0:.18,r1:.085},{a:[0,1.12,0],b:[1.35,1.3,1.05],r0:.16,r1:.065}];
fs.writeFileSync(out+'/fixture.json',JSON.stringify(segments));
const dot=(a,b)=>a.reduce((v,x,i)=>v+x*b[i],0),sub=(a,b)=>a.map((x,i)=>x-b[i]),cross=(a,b)=>[a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]],norm=a=>{let l=Math.hypot(...a);return a.map(x=>x/l)};
const mix=(a,b,t)=>a.map((x,i)=>x+(b[i]-x)*t);
const smooth=(a,b,k)=>{let h=Math.max(k-Math.abs(a-b),0)/k;return Math.min(a,b)-h*h*k*.25;};
const rows=[];
for(const depth of [.015,.04,.08,.14]){
 const field=p=>{let d=100;for(const s of segments){let axis=sub(s.b,s.a);let t=Math.max(0,Math.min(1,dot(sub(p,s.a),axis)/dot(axis,axis)));let c=mix(s.a,s.b,t),r=s.r0+(s.r1-s.r0)*t;let h=Math.min(depth,r*.85);let rx=r*.94+h*.3,ry=r*.27+h*.75;c[1]+=r*.8+h*.2;let q=sub(p,c);let e=(Math.sqrt((q[0]*q[0]+q[2]*q[2])/(rx*rx)+q[1]*q[1]/(ry*ry))-1)*Math.min(rx,ry);d=smooth(d,e,.035);}return d;};
 const grad=p=>norm([0,1,2].map(i=>{let a=[...p],b=[...p];a[i]+=.0001;b[i]-=.0001;return field(a)-field(b)}));
 const lo=[-2.15,.85,-1.15],hi=[2,1.85,1.4],step=.025;
 const count=hi.map((v,i)=>Math.ceil((v-lo[i])/step)+1),[nx,ny,nz]=count;
 const vals=new Float32Array(nx*ny*nz);const idx=(x,y,z)=>(z*ny+y)*nx+x;const point=(x,y,z)=>[lo[0]+x*step,lo[1]+y*step,lo[2]+z*step];
 for(let z=0;z<nz;z++)for(let y=0;y<ny;y++)for(let x=0;x<nx;x++)vals[idx(x,y,z)]=field(point(x,y,z));
 const corners=[[0,0,0],[1,0,0],[1,1,0],[0,1,0],[0,0,1],[1,0,1],[1,1,1],[0,1,1]],tets=[[0,5,1,6],[0,1,2,6],[0,2,3,6],[0,3,7,6],[0,7,4,6],[0,4,5,6]],edges=[[0,1],[0,2],[0,3],[1,2],[1,3],[2,3]],data=[];
 for(let z=0;z<nz-1;z++)for(let y=0;y<ny-1;y++)for(let x=0;x<nx-1;x++){
  let vs=corners.map(c=>vals[idx(x+c[0],y+c[1],z+c[2])]);if(vs.every(v=>v>0)||vs.every(v=>v<0))continue;
  let ps=corners.map(c=>point(x+c[0],y+c[1],z+c[2]));
  for(const tet of tets){let poly=[];for(const [i,j] of edges){let a=tet[i],b=tet[j];if((vs[a]<0)!=(vs[b]<0))poly.push(mix(ps[a],ps[b],vs[a]/(vs[a]-vs[b])));}if(poly.length<3)continue;
   let center=poly.reduce((a,p)=>a.map((v,i)=>v+p[i]/poly.length),[0,0,0]),n=grad(center),u=norm(sub(poly[0],center)),v=cross(n,u);
   poly.sort((a,b)=>Math.atan2(dot(sub(a,center),v),dot(sub(a,center),u))-Math.atan2(dot(sub(b,center),v),dot(sub(b,center),u)));
   for(let i=1;i<poly.length-1;i++)for(const p of [poly[0],poly[i+1],poly[i]])data.push(...p,...grad(p));
  }
 }
 const name='cap-'+Math.round(depth*1000)+'.bin';fs.writeFileSync(out+'/'+name,Buffer.from(new Float32Array(data).buffer));rows.push({depth,file:name,triangles:data.length/18});
}
fs.writeFileSync(out+'/manifest.json',JSON.stringify(rows,null,2));console.log(rows);
