const {Node}=require("godot")
exports.default=class TonicFabric extends Node {
 configure(json,indices){this.sim=make(JSON.parse(json),new Int32Array(indices.to_array_buffer()))}
 evolve(body,xf,dt,initial){return this.sim(new Float32Array(body.to_array_buffer()),new Float32Array(xf.to_array_buffer()),dt,initial)}
};
function make({rest,rows,fixed},tris){
// Rebuild the contact field from this physics tick's equipped, unmasked leggings.
// Rasterize triangle interiors, edges and points in lower-rib space. No gait data.
const step=.014,origin=[-.31,.371,-.34],nx=46,ny=61,nz=70,block=nx*ny*nz;
const field=new Float32Array(2*block);
const M=[null,null]
let hits=0,tick=0,priorBody=null
function raster(v,start){
 const [X,Y,Z]=origin,sz=step,band=.030
 field.fill(.100,start,start+block)
 let top=0
 for(let i=1;i<v.length;i+=3)top=Math.max(top,v[i])
 for(let ti=0;ti<tris.length;ti+=3){
  let i=tris[ti]*3,j=tris[ti+2]*3,k=tris[ti+1]*3
  const ax=v[i],ay=v[i+1],az=v[i+2],bx=v[j],by=v[j+1],bz=v[j+2],cx=v[k],cy=v[k+1],cz=v[k+2]
  if(Math.max(ay,by,cy)<Y+.07)continue
  const ux=bx-ax,uy=by-ay,uz=bz-az,vx=cx-ax,vy=cy-ay,vz=cz-az,wx=cx-bx,wy=cy-by,wz=cz-bz
  const aa=ux*ux+uy*uy+uz*uz,ab=ux*vx+uy*vy+uz*vz,bb=vx*vx+vy*vy+vz*vz,cc=wx*wx+wy*wy+wz*wz,den=aa*bb-ab*ab
  if(den<1e-18)continue
  const rx=uy*vz-uz*vy,ry=uz*vx-ux*vz,rz=ux*vy-uy*vx,inv=1/Math.sqrt(den)
  let x0=Math.max(0,Math.ceil((Math.min(ax,bx,cx)-band-X)/sz)),x1=Math.min(nx-1,Math.floor((Math.max(ax,bx,cx)+band-X)/sz))
  let y0=Math.max(0,Math.ceil((Math.min(ay,by,cy)-band-Y)/sz)),y1=Math.min(ny-1,Math.floor((Math.max(ay,by,cy)+band-Y)/sz))
  let z0=Math.max(0,Math.ceil((Math.min(az,bz,cz)-band-Z)/sz)),z1=Math.min(nz-1,Math.floor((Math.max(az,bz,cz)+band-Z)/sz))
  for(let y=y0;y<=y1;y++)for(let z=z0;z<=z1;z++){
   let yy=Y+y*sz-ay,zz=Z+z*sz-az,pos=start+(y*nz+z)*nx
   for(let x=x0;x<=x1;x++){
    const xx=X+x*sz-ax,d=(rx*xx+ry*yy+rz*zz)*inv,prev=Math.abs(field[pos+x])
    if(Math.abs(d)>prev)continue
    const h=xx*ux+yy*uy+zz*uz,l=xx*vx+yy*vy+zz*vz,r=h*bb-l*ab,s=l*aa-h*ab
    let dist=d
    if(r<0||s<0||r+s>den){
      let a=Math.max(0,Math.min(1,h/aa)),b=Math.max(0,Math.min(1,l/bb)),c=Math.max(0,Math.min(1,(l-h+aa-ab)/cc))
      const w=xx*xx+yy*yy+zz*zz
      let m=Math.min(w+a*(aa*a-2*h),w+b*(bb*b-2*l),w+aa-2*h+c*(cc*c-2*(l-h+aa-ab)))
      if(m>prev*prev)continue
      dist=(d<0?-1:1)*Math.sqrt(Math.max(m,0))
    }
    field[pos+x]=dist
   }
  }
 }
 for(let y=0;y<ny;y++)for(let z=0;z<nz;z++){
  let offset=start+(y*nz+z)*nx
  let inside=false
  for(let k=offset;k<offset+nx;k++){
   let v=field[k]
   if(v>.09){if(inside)field[k]=-.031;else field[k]=.049}
   else inside=v<0
   if(Y+y*sz>top-.008)field[k]=Math.max(field[k],Y+y*sz-top)
  }
 }
}
const S=rest.length*3,F=fixed*3,orig=Float64Array.from(rest.flat()),p=orig.slice(),prev=p.slice(),constraints=[],seen=new Set()
function link(a,b,type){
 let key=Math.min(a,b)*rest.length+Math.max(a,b)
 if(seen.has(key))return;seen.add(key)
 a*=3;b*=3;if(b<F&&a<F)return
 constraints.push([a,b,Math.hypot(orig[a]-orig[b],orig[a+1]-orig[b+1],orig[a+2]-orig[b+2]),type])
}
for(let j=0;j<rows.length;j++)for(let side=0;side<2;side++){
 let r=rows[j][side]
 for(let i=0;i<r.length;i++){
  if(i)link(r[i-1],r[i],0)
  if(j)link(rows[j-1][side][i],r[i],0)
  if(i&&j){link(rows[j-1][side][i-1],r[i],1);link(rows[j-1][side][i],r[i-1],1)}
  if(j>1)link(rows[j-2][side][i],r[i],2)
  if(i>1)link(r[i-2],r[i],3)
 }
}
constraints.sort((a,b)=>a[3]-b[3])
const count=constraints.length,limit=constraints.findIndex(c=>c[3]>1)
const A=Int32Array.from(constraints.map(c=>c[0])),B=Int32Array.from(constraints.map(c=>c[1])),L=Float64Array.from(constraints.map(c=>c[2])),T=Int8Array.from(constraints.map(c=>c[3]))
const w=[1.43,.64,.67,.46],K=Float64Array.from(constraints.map(c=>w[c[3]]/((c[0]<F||c[1]<F)?1:2)))
function project(it,final){
 let max=final?limit:count
 let dir=it%2===0?1:-1
 for(let l=dir===1?0:max-1;l<max&&l>=0;l+=dir){
  let a=A[l],b=B[l],dx=p[b]-p[a],dy=p[b+1]-p[a+1],dz=p[b+2]-p[a+2]
  let sq=dx*dx+dy*dy+dz*dz,goal=L[l]*(final?.99930:1)
  let short=final && sq<=goal*goal;if(short && (it>=390||sq>.993*goal*goal))continue
  let factor=(1-goal/Math.sqrt(sq+1e-23))*(final?((a<F||b<F)?1.46:.73):K[l])
  if(short)factor*=.36*(1-it/390)**2;
  dx*=factor;dy*=factor;dz*=factor
  if(a>=F){p[a]+=dx;p[a+1]+=dy;p[a+2]+=dz}
  if(b>=F){p[b]-=dx;p[b+1]-=dy;p[b+2]-=dz}
 }
}
const isMale=rest[0][1]>1.1
// The trouser mesh is open at the top. Support the transition over the lower
// ribs so an upward-moving thigh cannot push the fabric inside that opening.
function waist(){
 const top=isMale?1.16:1.017
 for(let k=1;k<=5;k++)for(let side=0;side<2;side++){
  let row=rows[k][side],last=rows[k-1][side]
  for(let j=0;j<29;j++){
   let a=row[j]*3,prev=last[j]*3,t=Math.max(0,Math.min(1,(top-p[a+1])/.096))
   let rx=isMale?.143+.020*t:.116+.037*t
   let rear=isMale?.121+.045*t:.125+.051*t
   let front=isMale?.087-.005*t:.064+.005*t
   let off=.5*(front-rear),rz=.5*(front+rear)
   let x=p[a],z=p[a+2]-off,r=(x/rx)**2+(z/rz)**2
   if(r<1){let inc=.8*(1/Math.sqrt(Math.max(.05,r))-1);p[a]+=x*inc;p[a+2]+=z*inc}
   if(k<=3){
    let gap=p[a+1]-p[prev+1]+.006
    if(gap>0){p[a+1]-=gap*(k===1?.95:.47);if(k!==1)p[prev+1]+=.47*gap}
   }
  }
 }
}
function vents(){
 waist()
 for(let j=17;j<rows.length;j++)for(let k of [0,28]){
  let a=3*rows[j][0][k]+2,b=3*rows[j][1][k]+2
  let d=.003*(j-16)-p[a]+p[b]
  if(d>0){p[a]+=.48*d;p[b]-=.48*d}
 }
}
let dx,dy,dz
function sample(pos,x,y,z){
 let off=nx*nz,a=field[pos],b=field[pos+1],c=field[pos+nx],d=field[pos+nx+1]
 pos+=off;let e=field[pos],f=field[pos+1],g=field[pos+nx],h=field[pos+nx+1]
 let u=a+(b-a)*x,v=c+(d-c)*x,j=e+(f-e)*x,k=g+(h-g)*x
 let r=u+(v-u)*z,s=j+(k-j)*z
 dx=((b-a)*(1-z)+(d-c)*z)*(1-y)+((f-e)*(1-z)+(h-g)*z)*y
 dy=s-r;dz=(v-u)*(1-y)+(k-j)*y
 return r+(s-r)*y
}
const ox=origin[0],oy=origin[1],oz=origin[2]
function contact(old,now,s,margin){
 for(let i=F;i<S;i+=3){
  let x=(p[i]-ox)/step,y=(p[i+1]-oy)/step,z=(p[i+2]-oz)/step
  if(x<0||y<0||z<0||x>=nx-1||y>=ny-1||z>=nz-1)continue
  let ix=x|0,iy=y|0,iz=z|0,pos=(iy*nz+iz)*nx+ix
  x-=ix;y-=iy;z-=iz
  let dist=sample(now*block+pos,x,y,z)
  if(s<1){
   let a=dx,b=dy,c=dz
   dist=dist*s+sample(old*block+pos,x,y,z)*(1-s)
   dx=a*s+dx*(1-s);dy=b*s+dy*(1-s);dz=c*s+dz*(1-s)
  }
  if(dist>=margin)continue;hits++
  let h=Math.min(.015,margin-dist)/Math.sqrt(dx*dx+dy*dy+dz*dz+1e-15)
  p[i]+=dx*h;p[i+1]+=dy*h;p[i+2]+=dz*h
 }
}

let sub=6,steps=32,margin=.009,h=1/180
const mix=(a,b,s)=>a+(b-a)*s
function matrix(a,b,s){
 let m=M[a].map((r,i)=>r.map((v,j)=>mix(v,M[b][i][j],s)))
 function dot(a,b){return a.reduce((r,v,i)=>r+v*b[i],0)}
 function unit(a){let l=Math.sqrt(dot(a,a));return a.map(x=>x/l)}
 let x=unit(m[0]),d=dot(x,m[1]),y=unit(m[1].map((v,i)=>v-d*x[i])),z=x.map((v,i)=>x[(i+1)%3]*y[(i+2)%3]-y[(i+1)%3]*x[(i+2)%3])
 return [...x,...y,...z,...m[3]]
}
let prior=p.slice(),ww=new Float64Array(S),before=ww.slice()
function world(m){
 for(let i=F;i<S;i+=3)for(let k=0;k<3;k++)ww[i+k]=p[i]*m[k]+p[i+1]*m[3+k]+p[i+2]*m[6+k]+m[9+k]
}
function stepForward(a,b,s,settle){
 let m=matrix(a,b,s)
 for(let i=F;i<S;i+=3){
  let x=ww[i]+(ww[i]-before[i])*.87-m[9],y=ww[i+1]+(ww[i+1]-before[i+1])*.87-m[10]-9.81*h*h,z=ww[i+2]+(ww[i+2]-before[i+2])*.87-m[11]
  if(settle){x-=p[i]*settle;z-=p[i+2]*settle}
  for(let j=0;j<3;j++){let u=p[i+j],next=x*m[3*j]+y*m[3*j+1]+z*m[3*j+2];p[i+j]=.26*next+.74*(u+.88*(u-prior[i+j])-9.81*h*h*m[3*j+1]);prior[i+j]=u}
 }
 before.set(ww)
 for(let it=0;it<steps;it++){
  project(it,false)
  if(it%4===3){contact(a,b,s,margin);vents()}
 }
 world(m)
}

return function evolve(v,mat,dt,initial){
 let a=tick%2,b=1-a;tick++
 M[b]=[0,3,6,9].map(i=>Array.from(mat.slice(i,i+3)))
 raster(v,b*block)
 hits=0
 if(initial){
  M[a]=M[b]
  field.copyWithin(a*block,b*block,(b+1)*block)
  for(let i=F;i<S;i+=3)p[i+2]+=.002*Math.sin(i*2.37)
  for(let i=0;i<100;i++){project(i,false);contact(b,b,1,margin);vents()}
  world(mat);before.set(ww)
  for(let i=0;i<140;i++)stepForward(b,b,1,.00145*Math.min(1,(140-i)/50))
 }
 sub=Math.max(4,Math.ceil(dt*165));h=dt/sub
 let maxMove=0
 if(priorBody)for(let i=1;i<v.length;i+=3){
  if(v[i]<.545)continue
  maxMove=Math.max(maxMove,Math.abs(v[i-1]-priorBody[i-1]),Math.abs(v[i]-priorBody[i]),Math.abs(v[i+1]-priorBody[i+1]))
 }
 if(maxMove>.074){
  // Swept contact follows the leg even between two widely separated poses.
  let full=M[b],source=M[a]
  sub=Math.max(sub,Math.ceil(maxMove/.031));h=dt/sub
  let q=new Float32Array(v.length)
  for(let j=1;j<=sub;j++){
   let progress=j/sub
   M[b]=source.map((r,k)=>r.map((x,l)=>mix(x,full[k][l],progress)))
   for(let k=0;k<v.length;k++)q[k]=mix(priorBody[k],v[k],progress)
   raster(q,b*block)
   stepForward(a,b,1,0)
   M[a]=M[b]
  }
 }else for(let i=1;i<=sub;i++)stepForward(a,b,i/sub,0)
 priorBody=v
 // Keep the inertial state separate from the zero-extension display projection.
 const raw=p.slice()
 let iter=0
 let fast=hits>12000; for(let it=0;it<(fast?365:80);it++){project(it,false);if(it%5===4){contact(b,b,1,.008);vents()}}
 for(;iter<3700;iter++){
  project(iter,true)
  if(iter%6===5&&iter<2660){contact(b,b,1,.0065);vents()}
  if(iter>=420&&iter%36===0){
   let max=1
   for(let l=0;l<limit;l++){
    let a=A[l],c=B[l],u=p[c]-p[a],v=p[c+1]-p[a+1],w=p[c+2]-p[a+2]
    max=Math.max(max,(u*u+v*v+w*w)/(L[l]*L[l]))
   }
   if(max<1.000000001)break
  }
 }
 let answer=new Float32Array(S+3);answer.set(p);answer[S]=hits;answer[S+1]=iter;answer[S+2]=tick
 p.set(raw)
 return answer.buffer
}
}
