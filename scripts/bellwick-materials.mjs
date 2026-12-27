// Bellwick tileable relief maps. R luminance, GB tangent normal, A mortar.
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
for(const [name,n,m] of [['ashlar',6,12],['lime',0,0],['tile',13,19],['oak',0,0],['setts',16,24],['brick',12,32],['field',0,0],['flags',6,8]]){
 const height=[],base=[],joint=[];
 for(let j=0;j<size;j++)for(let i=0;i<size;i++){
  const x=i/size,y=j/size,grain=noise(x,y,512),cloud=noise(x,y,4)+noise(x,y,8)*.6+noise(x,y,16)*.4;
  const grit=noise(x,y,64)+noise(x,y,128)*.6+noise(x,y,256)*.45;
  let h=0,l=.84+cloud*.18+grit*.1+grain*.11,mask=0;
  if(n){
   const stone=name==='ashlar'||name==='setts',tile=name==='tile';
   const v=y*m+(stone?.06:.014)*(grit+cloud),row=Math.floor(v),dy=v-row;
   const u=x*n+(row&1)*.5+(rand(row,7,m)*.25)+(stone?.05:.01)*grit;
   const col=Math.floor(u),dx=u-col;
   const jitter=stone?.32:tile?.09:.16;
   const delta=c=>(rand(c,row,n,m)-.5)*jitter;
   const id=dx<delta(col)?col-1:dx>1+delta(col+1)?col+1:col;
   const a=Math.min(u-id-delta(id),id+1+delta(id+1)-u),b=Math.min(dy,1-dy);
   const r=rand(id,row+74,n,m);
   const dist=Math.min(a*m/n,b,(a*m/n+b-(stone?.13:.042))*.71);
   const bevel=sat((dist-.016)/(stone?.12:.06));
   mask=1-sat((dist-.016)*35);
   h=bevel*(.65+.32*r+(tile?.55*dy:0))+grit*.09;
   l=(.77+.26*(r-.5)+cloud*.105+grit*.12+grain*.1)*(.62+.38*bevel);
   if(tile)l*=.76+dy*.32;
  }else if(name==='oak'){
   const t=x+.023*noise(x,y,6,3)+.01*noise(x,y,16,4);
   h=noise(t,y,160,8)*.34+noise(t,y,64,5)*.36;
   l=.75+h*.69+noise(t,y,12,2)*.28+grain*.12;
  }else if(name==='field'){l=.73+cloud*.36+grit*.23+grain*.3;h=grit*.22}
  else {h=grit*.16+cloud*.12;l-=Math.max(0,cloud-.22)*.22}
  height.push(h);base.push(l);joint.push(mask);
 }
 const pixels=Buffer.alloc(size*size*4);
 for(let i=0;i<height.length;i++){
  const x=i%size,y=Math.floor(i/size),at=(u,v)=>height[((v+size)%size)*size+(u+size)%size];
  const a=at(x-1,y)-at(x+1,y),b=at(x,y-1)-at(x,y+1),k=114/Math.hypot(1.25,a,b);
  pixels.set([sat(base[i])*255,128+a*k,128+b*k,joint[i]*255],4*i);
 }
 out.push(pixels);
}
// A spray of pointed leaves used by both the climbing vines and tree crowns.
const leaves=Buffer.alloc(size*size*4);
for(let i=0;i<620;i++){
 const r=Math.sqrt(rand(i,71,1009))*220,t=rand(i,89,1009)*6.283;
 const x=256+Math.cos(t)*r,y=256+Math.sin(t)*r;
 const a=t+rand(i,52,1009)*3-1.5,rad=15+rand(i,119,1009)*22;
 for(let j=-38;j<=38;j++)for(let k=-38;k<=38;k++){
  const u=(k*Math.cos(a)+j*Math.sin(a))/rad,v=(j*Math.cos(a)-k*Math.sin(a))/rad;
  if(u*u+Math.abs(v)*2.1<1){
   const c=(.45+rand(i,900,1009)*.44+.1*u+(v>0?.09:0))*255;
   leaves.set([c,c,c,255],(Math.floor(x+k)+Math.floor(y+j)*size)*4);
  }
 }
}
out.push(leaves);
fs.writeFileSync(new URL('../native/godot/bellwick_materials.bin',import.meta.url),Buffer.concat(out));

