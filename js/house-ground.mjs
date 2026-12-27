// Runtime translation of IRCSS GenerateHouse frames 079–091, 112–115.
// One unit is a metre in the renderer. The source storey is 2.353889 units.
import {upperFloors} from './house-upper.mjs';
import shapes from './ircss-stones.mjs';
const bounds=shapes.map(([vertices])=>{
 const xs=[],ys=[];
 for(let i=0;i<vertices.length;i+=3){xs.push(vertices[i]);ys.push(vertices[i+1]);}
 return [Math.min(...xs),Math.max(...xs),Math.min(...ys),Math.max(...ys)];
});
const H=3.5,S=H/2.353889;
// Paired pointed lights with stone tracery, recessed glass and stepped reveals.
function lancets(parts,gap,low,high){
 const spring=high-gap*1.13;
 function bar(x,y,u,v,w=.045,z=.115,d=.095,tone=9){
  parts.push([tone,(x+u)/2,(y+v)/2,z,Math.hypot(u-x,v-y)+.014,w,d,0,0,Math.atan2(v-y,u-x)]);
 }
 const arch=(r,t)=>r*1.13*Math.sqrt(Math.max(0,1-.43*t*t-.57*t));
 function light(center,r,thick,outer){
  for(const sign of [-1,1]){
   const x=center+sign*r;
   bar(x,low,x,spring,thick);
   for(let j=0;j<10;j++){
    const t=j/10,u=(j+1)/10,a=center+sign*r*t,b=center+sign*r*u;
    const y=spring+arch(r,t),v=spring+arch(r,u);
    bar(a,y,b,v,thick,outer?.14:.11);
    if(outer&&high>y)parts.push([8,(a+b)/2,(high+y)/2,0,r/10+.002,high-y,.18,0]);
   }
  }
 }
 parts.push([5,0,(low+high)/2,0,2*gap,high-low,.016,0]);
 light(0,gap,.105,true);
 for(const sign of [-1,1]){
  const x=sign*gap*.5;
  light(x,gap*.47,.046,false);
  const step=(spring-low)/4;
  for(let j=0;j<4;j++)for(const s of [-1,1]){
   const y=low+step*j;
   bar(x,y,x+s*.44*gap,y+step/2,.021,.055,.025,8);
   bar(x+s*.44*gap,y+step/2,x,y+step,.021,.055,.025,8);
  }
 }
 for(let j=0;j<12;j++){
  const p=k=>[gap*.183*Math.cos(k*Math.PI/6),spring+gap*(.73+.183*Math.sin(k*Math.PI/6))];
  bar(...p(j),...p(j+1),.038);
 }
 parts.push([9,0,low,.09,2*gap+.32,.105,.34,0]);
}
export function groundFloor(bays){
 if(!Array.isArray(bays)||bays.length>512)throw Error('Invalid facade request');
 return bays.map(bay=>{
  if(bay.kind==='upper'){
   const plan=upperFloors(bay);
   if(bay.stone&&!bay.cathedral&&!bay.brick&&bay.roofType!=='aged'){
    const {roof,levels}=plan,base=levels.at(-1);
    const swap=bay.front==='e'||bay.front==='w';
    const X=swap?bay.depth:bay.width,Y=swap?bay.width:bay.depth;
    roof.rocks=[];
    // Clip foundation stone samples against the two sloping eaves and attic window.
    for(const sign of [-1,1])for(let j=0;j<X;j++){
     const [panel]=groundFloor([{kind:'wall',lip:0,x:bay.x+j,z:bay.z+sign*97}]);
     for(const [shape,u,y,z,size] of panel.stones){
      const x=2*j+1-X+u/1.5,h=y/S,r=size/S;
      const [l,right,b,t]=bounds[shape];
      const outer=Math.max(Math.abs(x+l*r),Math.abs(x+right*r));
      if(roof.mantle&&h+t*r>.1+(roof.ridge-base-.1)*(1-roof.mantle.hip))continue;
      if(h+t*r>.1+(roof.ridge-base-.1)*(1-outer/X)**(bay.roofType==='curved'?1.66:1))continue;
      if(Math.abs(x)<.85+r&&h+b*r<1.15)continue;
      roof.rocks.push([shape,x,sign*(Y+.09/1.5+(z-.09)/S),base+h,r]);
     }
    }
   }
   return plan;
  }
  const {kind,x,z,width,inside}=bay;
  if(!['wall','window','door'].includes(kind)||![x,z].every(Number.isFinite))throw Error('Invalid bay');
  const door=kind==='door',window=kind==='window',gap=kind==='wall'?0:width*1.5;
  if(!(gap>=0&&gap<=1.5))throw Error('Invalid opening');
  let state=(Math.imul(2*x+1,73856093)^Math.imul(2*z+1,19349663)^101)>>>0;
  const random=()=>((state=(Math.imul(state,1664525)+1013904223)>>>0)/4294967296);
  const parts=[],leaf=[],stones=[];
  // Each record is a centered solid with a local cross-section and material.
  function box(mat,x,y,z,w,h,d,profile=0,target=parts){
   if(w>0&&h>0)target.push([mat,x,y,z,w,h,d,profile]);
  }
  const center=(1.5+random()*.05-.025)*S;
  const half=(.4+.15*random())*S;
  const low=window?(bay.cathedral?.85:center-half):0,high=bay.cathedral&&window?3.19:door?2.0575*S:window?center+half:0;
  // Rectangular difference, including jamb thickness and interior reveals.
  if(!gap)box(0,0,H/2,0,3,H,.18);
  else{
   for(const sign of [-1,1])box(0,sign*(1.5+gap)/2,H/2,0,1.5-gap,H,.18);
   box(0,0,low/2,0,2*gap,low,.18);
   box(0,0,(H+high)/2,0,2*gap,H-high,.18);
  }
  if(door){
   // GenerateHouse: vertical boards with triangular-profile door rails.
   const count=8;
   const widths=Array.from({length:count},()=>.7+random());
   const total=widths.reduce((a,b)=>a+b,0);
   let cursor=-gap;
   for(let i=0;i<count;i++){
    const w=widths[i]/total*2*gap;
    box(1+i%3,cursor+w/2,high/2,(random()-.5)*.018,w-.006,high-.018,.085,0,leaf);
    cursor+=w;
   }
   for(const t of [.25,.6,1])box(4,0,Math.min(t*high,high-.13),.044,2*gap,.16*S,.12*S,3,leaf);
   for(const sign of [-1,1])box(4,sign*(gap+.05),high/2,0,.1,high,.255);
   box(4,0,high+.08,0,2*gap+.32,.16,.27);
  }
  if(window&&bay.cathedral)lancets(parts,gap,low,high);
  else if(window){
   const mid=(low+high)/2,r=.04*S;
   box(5,0,mid,0,gap*2,high-low,.016);
   for(const u of [-gap,0,gap])box(4,u,mid,.035,2*r,high-low+.1,2*r,4);
   for(let i=0;i<=3;i++)box(4,0,low+i*(high-low)/3,.04,2*gap+.11,2*r,2*r,4);
   for(const y of [low,high])box(2,0,y,.09,2*gap+.19,.13,.25);
   if(!inside&&random()>.21666662){
    // Skip former flower-box samples to preserve the rest of the seeded layout.
    for(let i=0;i<18*5;i++)random();
   }
  }
  if(bay.cathedral&&!inside){
   for(const side of [-1,1]){
    const x=side*1.43;
    box(9,x,H/2,.12,.14,H,.30);
    for(const y of [.14,1.13,2.34,3.35])box(8,x,y,.145,.16,.13,.35);
   }
   box(9,0,H-.06,.08,3,.12,.25);
   if(!door)box(9,0,.17,.08,3,.22,.25);
  }
  // Frame 029. Both ends of the seven-sided strut penetrate their
  // bearing surfaces. The sill is 120 mm deep, centered at H.
  if(!inside)for(const u of [-1,0,1]){
   const diameter=.1*S*(.96+.08*random());
   const projection=(bay.lip??.25/Math.sqrt(3))*1.5;
   if(projection<=.09)continue;
   const foot=.055,head=projection-.045,rise=.26,run=head-foot;
   const bottom=H-.03-rise;
   const trimWidth=gap+(door?.16:.095),trimTop=high+(door?.16:.065);
   if(gap&&Math.abs(u)<=trimWidth+diameter/2&&bottom-diameter/2<=trimTop)continue;
   parts.push([4,u,bottom+rise/2,(foot+head)/2,diameter,Math.hypot(run,rise),diameter,7,Math.atan2(run,rise)]);
  }
  // Distribute Points on Faces.004, window proximity, three size bands,
  // normal offsets and the Set collection's local -0.1 inset.
  const attempts=Math.round(10*3*H/(S*S));
  for(let i=0;!inside&&!bay.brick&&!bay.oak&&i<attempts;i++){
   const u=(random()-.5)*3,y=random()*H;
   const size=(1+Math.floor(random()*3))*.1*(.8+.4*random())*S;
   const shape=Math.floor(random()*shapes.length),offset=random()*.01*S;
   const [left,right,bottom,top]=bounds[shape];
   if(y+top*size>H||y+bottom*size<0||u+left*size< -1.5||u+right*size>1.5)continue;
   if(gap&&u+left*size<gap+.1*S&&u+right*size> -gap-.1*S&&y+top*size>low-.1*S&&y+bottom*size<high+.1*S)continue;
   stones.push([shape,u,y,.09+offset-.1*size,size]);
  }
  return {parts,leaf,stones};
 });
}
// Resample the foundation every 1.1 source units. The map represents
// one opening per edge, so candidates on the same edge share a slot.
export function openings(sides){
 const candidates=[];
 for(const [index,side] of sides.entries()){
  const length=side.length*3/S;
  for(let p=1.1;p<=length-.8;p+=1.1){
   const e=side[Math.floor(p*S/3)];
   if(e?.clear)candidates.push({e,index,p});
  }
 }
 const first=sides[0][0],seed=Math.imul(first.x+1,73856093)^Math.imul(first.z+1,19349663);
 function hash(n){
  n=Math.imul(n^n>>>16,0x7feb352d);n=Math.imul(n^n>>>15,0x846ca68b);
  return ((n^n>>>16)>>>0)/4294967296;
 }
 const doors=candidates.filter(c=>c.index===0);
 if(!doors.length)throw Error('No clear approach. Change the front direction or move the house.');
 const door=doors[Math.floor(hash(seed^664)*doors.length)].e;
 const windows=new Set();
 candidates.forEach(({e},i)=>{
  if(e!==door&&hash(seed^138^Math.imul(i+1,0x9e3779b9))>=.55833)windows.add(e);
 });
 // Keep an available street-facing window on small playable homes.
 if(!doors.some(c=>windows.has(c.e))){
  const spare=doors.find(c=>c.e!==door);
  if(spare)windows.add(spare.e);
 }
 return {door,windows};
}

