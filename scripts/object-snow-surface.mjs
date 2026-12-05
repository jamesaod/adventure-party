// Presentation reconstruction only: the solvers retain independent mass accounting.
// Weld samples, relax the open contour, then preserve each vertex's supplied wood or connected-snow support anchor.
export function reconstructSnow(tris, support, {passes=5, edgeWeight=.42, interiorWeight=.15}={}) {
 const vertices=[], faces=[], lookup=new Map();
 for(const tri of tris){const face=[];for(const p of tri){const key=p.slice(0,3).map(v=>Math.round(v*1e6)).join(',');let i=lookup.get(key);if(i===undefined){i=vertices.length;lookup.set(key,i);vertices.push({p:[...p],neighbors:new Set(),boundary:new Set()});}face.push(i);}faces.push(face);}
 const edges=new Map();for(const f of faces)for(let k=0;k<3;k++){const a=f[k],b=f[(k+1)%3],key=a<b?a+','+b:b+','+a;edges.set(key,(edges.get(key)||0)+1);vertices[a].neighbors.add(b);vertices[b].neighbors.add(a);}
 for(const [key,count] of edges)if(count===1){const [a,b]=key.split(',').map(Number);vertices[a].boundary.add(b);vertices[b].boundary.add(a);}
 for(let pass=0;pass<passes;pass++){
  const next=vertices.map(v=>{const ids=[...(v.boundary.size===2?v.boundary:v.neighbors)],w=v.boundary.size===2?edgeWeight:interiorWeight;if(!ids.length)return v.p;const p=[...v.p];for(let k=0;k<3;k++)p[k]+=(ids.reduce((sum,i)=>sum+vertices[i].p[k],0)/ids.length-p[k])*w;const base=support(p[0],p[2],v.p[6]);if(base===null)return v.p;p[6]=base;p[1]=Math.max(base,p[1]);p[7]=p[1]-base;return p;});vertices.forEach((v,i)=>v.p=next[i]);
 }
 let unsupported=0;for(const v of vertices){const p=v.p,base=support(p[0],p[2],p[6]);v.valid=base!==null;if(v.valid){p[6]=base;p[1]=Math.max(base,p[1]);p[7]=p[1]-base;}else unsupported++;v.normal=[0,0,0];}
 const valid=faces.filter(f=>f.every(i=>vertices[i].valid));
 for(const f of valid){const [a,b,c]=f.map(i=>vertices[i].p),u=b.map((v,k)=>v-a[k]),v=c.map((v,k)=>v-a[k]);let n=[u[1]*v[2]-u[2]*v[1],u[2]*v[0]-u[0]*v[2],u[0]*v[1]-u[1]*v[0]];const original=f.reduce((sum,i)=>sum+vertices[i].p[3]*n[0]+vertices[i].p[4]*n[1]+vertices[i].p[5]*n[2],0);if(original<0)n=n.map(v=>-v);for(const i of f)for(let k=0;k<3;k++)vertices[i].normal[k]+=n[k];}
 for(const v of vertices){const l=Math.hypot(...v.normal);if(l>1e-12)for(let k=0;k<3;k++)v.p[k+3]=v.normal[k]/l;}
 return {tris:valid.map(f=>f.map(i=>vertices[i].p)),unsupported,vertices:vertices.length};
}

// Collapse tetrahedron subdivisions to a bounded spatial grid before smoothing.
// This changes presentation only; deposited volume remains in the solver field.
export function compactSnow(tris,cell){
 const map=new Map(),vertices=[],faces=[];
 for(const tri of tris){const face=[];for(const p of tri){const key=p.slice(0,3).map(v=>Math.floor(v/cell)).join(',');let id=map.get(key);if(id===undefined){id=vertices.length;map.set(key,id);vertices.push({sum:Array(8).fill(0),count:0});}const v=vertices[id];for(let k=0;k<8;k++)v.sum[k]+=p[k];v.count++;face.push(id);}if(new Set(face).size===3)faces.push(face);}
 const points=vertices.map(v=>{const p=v.sum.map(a=>a/v.count),n=Math.hypot(...p.slice(3,6));for(let k=3;k<6;k++)p[k]/=Math.max(n,1e-12);p[6]=Math.min(p[1],p[6]);p[7]=p[1]-p[6];return p;});
 const seen=new Set(),out=[];for(const f of faces){const key=[...f].sort((a,b)=>a-b).join(',');if(seen.has(key))continue;seen.add(key);out.push(f.map(i=>points[i]));}return out;
}
