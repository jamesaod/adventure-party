// Stormbloom tileable relief maps. R luminance, GB tangent normal, A mortar.
import fs from 'node:fs';
const size=512, out=[];
function rand(x,y,n=512,m=n){
 x=(x%n+n)%n;y=(y%m+m)%m;
 let k=Math.imul(x+13,73856093)^Math.imul(y+157,19349663);
 k=Math.imul(k^(k>>>16),0x45d9f3b);k=Math.imul(k^(k>>>16),0x45d9f3b);
 return ((k^(k>>>16))>>>0)/4294967296;
}
const lerp=(a,b,t)=>a+t*(b-a),sat=x=>Math.min(1,Math.max(0,x));
function noise(x,y,n,m=n){
 const i=Math.floor(x*=n),j=Math.floor(y*=m),u=x-i,v=y-j;
 return lerp(lerp(rand(i,j,n,m),rand(i+1,j,n,m),u),lerp(rand(i,j+1,n,m),rand(i+1,j+1,n,m),u),v)-.5;
}
// Index order is shared with storm_dressing.gd. Every field wraps in both axes.
const specs=[
 ['coursed',7,13],['rubble',9,17],['limestone',5,10],
 ['kiln',13,32],['salvaged',10,26],['wash',0,0],['render',0,0],
 ['slate',14,20],['oak',0,0],['setts',16,23],['flags',6,8]
];
const frac=x=>x-Math.floor(x);
const byte=x=>Math.round(255*sat(x));
for(const [name,n,m] of specs){
 const image=Buffer.alloc(size*size*4), height=new Float32Array(size*size);
 const rubble=name==='rubble', road=name==='setts', tile=name==='slate', brick=name==='kiln'||name==='salvaged';
 for(let j=0;j<size;j++)for(let i=0;i<size;i++){
  const idx=i+j*size, x=i/size,y=j/size;
  const dust=noise(x,y,512),coarse=noise(x,y,5)+.7*noise(x,y,11)+.4*noise(x,y,23);
  const grit=noise(x,y,54)+.65*noise(x,y,118)+.43*noise(x,y,256);
  let h=0,l=.9+coarse*.14+grit*.11+dust*.1,mask=0;
  if(n){
   const jag=rubble?.136:road?.088:brick?.028:tile?.018:.052;
   const v=y*m+jag*(coarse+grit*.6),row=Math.floor(v),dy=frac(v);
   const u=x*n+(row&1)*.5+(rand(row,7,m)-.5)*.31+jag*(grit+.45*coarse);
   const c=Math.floor(u);
   const edge=k=>k+(rand(k,row,n,m)-.5)*(rubble?.69:brick?.18:tile?.08:.38);
   const id=u<edge(c)?c-1:u>edge(c+1)?c+1:c;
   const a=Math.min(u-edge(id),edge(id+1)-u)*size/n,b=Math.min(dy,1-dy)*size/m;
   const r=rand(id+5,row+4,n,m),tone=rand(id+2,row+9,n,m)-.5;
   const radius=(road?4.4:rubble?6:tile?.65:brick?1.6:3.4)*(.55+r);
   const d=Math.min(a,b)>radius?Math.min(a,b):radius-Math.hypot(Math.min(0,a-radius),Math.min(0,b-radius));
   const chip=Math.max(0,-grit-.14)*(rubble?4:1.65);
   const dist=d-chip;
   const face=sat((dist-.3)/(road?2.35:rubble?2.05:brick?1.1:1.65));
   mask=1-face;
   h=face*(.52+r*.14)+sat(dist/6)*.27+grit*.11+dust*.085+coarse*.17;
   l+=tone*(rubble?.39:brick?.30:.22)+(r-.5)*.10;
   l*=1-(road?.49:brick?.25:.34)*mask-.095*(1-sat(dist/4));
   if(tile){h+=.52*dy;l*=.81+.21*sat(dy*4);}
  }else if(name==='oak'){
   const v=x+.017*noise(x,y,8,3)+.006*noise(x,y,47,7);
   const fibre=noise(v,y,124,9)+.72*noise(v,y,264,19)+.55*noise(v,y,508,33);
   const split=sat((-noise(v,y,177,4)-.32)*7);
   h=.38*fibre-.36*split+grit*.11;
   l+=fibre*.24+noise(v,y,23,3)*.26-split*.25;
   mask=split;
  }else{
   const pits=sat((-grit-.34)*6);
   const lime=coarse+.39*grit+.2*dust;
   mask=sat((-lime-(name==='wash'?.53:.29))*5);
   h=lime*.30+grit*.14+dust*.16-.29*mask-.23*pits;
   l-=.115*mask+.095*pits;
  }
  image[idx*4]=byte(l);image[idx*4+3]=byte(mask);height[idx]=h;
 }
 for(let j=0;j<size;j++)for(let i=0;i<size;i++){
  const z=(i+j*size)*4, at=(x,y)=>height[(x+size)%size+size*((y+size)%size)];
  image[z+1]=byte(.5+.40*(at(i-1,j)-at(i+1,j)));
  image[z+2]=byte(.5+.40*(at(i,j-1)-at(i,j+1)));
 }
 out.push(image);
}
// Decouple stains from the repeat period of the underlying masonry.
const weather=Buffer.alloc(size*size*4);
for(let j=0;j<size;j++)for(let i=0;i<size;i++){
 const x=i/size,y=j/size,k=(i+j*size)*4;
 const f=n=>noise(x,y,n);
 weather[k]=byte(.5+.69*f(4)+.46*f(9)+.3*f(19)+.19*f(39)+.12*f(81)+.09*f(163));
 weather[k+1]=byte(.5+.61*noise(x,y,65,5)+.5*noise(x,y,172,11)+.39*noise(x,y,358,25));
 weather[k+2]=byte(.5+.82*f(35)+.56*f(65)+.28*f(148)+.21*f(365));
 weather[k+3]=byte(.5+.72*f(11)+.52*f(28)+.38*f(93)+.21*f(260));
}
out.push(weather);
fs.writeFileSync(new URL('../native/godot/storm_surfaces.bin',import.meta.url),Buffer.concat(out));
console.log('Stormbloom:',specs.map(s=>s[0]).join(', '),'+ weather');

