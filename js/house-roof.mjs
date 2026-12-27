// IRCSS GenerateHouse frames 005â€“021, 030â€“036, 055â€“076, 095â€“103.
// Coordinates here follow Blender (Z up). Only construction data crosses the host.
export function roofPlan(width,depth,base,seed,random,cuts=[[],[],[],[]],stone=false,straight=stone,roofType,oak=false){
 const lip=stone?0:.25/Math.sqrt(3),X=width+lip,Y=depth+lip;
 const r=random(0,Math.trunc(seed)),rise=1.6+.8*r,pad=.25+.1*r;
 // The wall panels are .18 m thick at 1.5 metres per roof unit.
 const gableFace=Y+(stone?.09/1.5:0);
 const ridge=base+.1+rise,parts=[],faces=[],windows=[];
 let serial=0;
 const sample=()=>random(0,serial++);
 const box=(tone,x,y,z,w,d,h,yaw=0,angle=0)=>parts.push([tone,x,y,z,w,d,h,yaw,angle]);
 // Local X runs across the face, Y points out of it.
 function frame(x,y,z,yaw){
  const c=Math.cos(yaw),s=Math.sin(yaw);
  const point=(u,v,h)=>[x+c*u+s*v,y-s*u+c*v,z+h];
  function solid(t,u,v,h,w,d,b,a=0){box(t,...point(u,v,h),w,d,b,yaw,a)}
  function quad(t,a,b,c,d){faces.push([t,...point(...a),...point(...b),...point(...c),...point(...d)])}
  return {point,solid,quad};
 }
 // Area-weighted face sampling, minimum-distance rejection in surface space.
 function scatter(strips,min,density){
  const grid=new Map(),out=[];
  for(const [u,v,a,b,y0,y1] of strips){
   const length=Math.hypot(v-u,b-a),angle=Math.atan2(b-a,v-u);
   for(let n=Math.ceil(length*(y1-y0)*density);n>0;n--){
    const t=sample(),x=u+t*(v-u),z=a+t*(b-a),y=y0+sample()*(y1-y0);
    const ix=Math.floor(x/min),iy=Math.floor(y/min);
    let ok=true;
    for(let i=ix-1;i<=ix+1&&ok;i++)for(let j=iy-1;j<=iy+1;j++){
     const near=grid.get(i+','+j);
     if(near?.some(p=>(p[0]-x)**2+(p[1]-y)**2+(p[2]-z)**2<min*min)){ok=false;break}
    }
    if(!ok)continue;
    const key=ix+','+iy,p=[x,y,z,angle];
    if(!grid.has(key))grid.set(key,[]);
    grid.get(key).push(p);out.push(p);
   }
  }
  return out;
 }
 function slopes(f,half,length,height,power,small){
  const strips=[],thick=small?.04:.08;
  const end=length+(small?.035:pad);
  const atCourse=i=>[(half*Math.min(i,8)/8+(i===9?(small?.035:pad):0)),straight?height*(1-Math.min(i,8)/8-(i===9?(small?.035:pad)/half:0)):height*(1-Math.min(i,8)/8)**power];
  for(const sign of [-1,1]){
   const at=i=>{const [u,h]=atCourse(i);return [sign*u,h]};
   for(let i=0;i<9;i++){
    const [u,a]=at(i),[v,b]=at(i+1);
    if(i<8&&(!oak||small))for(const y of small?[0,-.8]:[-gableFace,gableFace]){
     f.quad(stone&&!small?16:stone?0:11,[u,y,-.1],[v,y,-.1],[v,y,b],[u,y,a]);
     if(!small&&!stone)f.solid(4,u,y+Math.sign(y)*.015,(a-.1)/2,.045,.045,a+.1);
    }
    const low=small?-.8:-end,high=small?.035:end;
    f.quad(13,[u,low,a],[v,low,b],[v,high,b],[u,high,a]);
    f.quad(13,[u,low,a+thick],[v,low,b+thick],[v,high,b+thick],[u,high,a+thick]);
    for(const y of [low,high])f.quad(13,[u,y,a],[v,y,b],[v,y,b+thick],[u,y,a+thick]);
    if(i===8)f.quad(13,[v,low,b],[v,high,b],[v,high,b+thick],[v,low,b+thick]);
    strips.push(sign>0?[u,v,a+thick,b+thick,low,high]:[v,u,b+thick,a+thick,low,high]);
   }
  }
  // Follow each straight section of the curved deck. Overlap at every
  // bend, including the flat eave. Stagger seams by half a tile.
  const low=small?-.8:-end,high=small?.035:end;
  const pitch=(high-low)/Math.ceil((high-low)/(small?.19:.26));
  const gauge=small?.024:.045,lap=small?.026:.055;
  let tile=0;
  const vary=()=>random(Math.trunc(seed)+73,tile++);
  function course(row,emit){
   // Share each irregular seam with its neighbour so widths cannot open gaps.
   let left=low;
   const phase=(row%2)*.5;
   for(let y=low-phase*pitch;y<high-1e-6;y+=pitch){
    const right=y+pitch>=high-1e-6?high:y+pitch+pitch*(vary()-.5)*.32;
    const overlap=pitch*(.085+.045*vary());
    const shade=vary();
    emit((left+right)/2,right-left+overlap,shade<.24?14:shade>.76?15:13);
    left=right;
   }
  }
  for(const sign of [-1,1]){
   let row=0;
   for(let i=0;i<9;i++){
    const [u,a]=atCourse(i),[v,b]=atCourse(i+1);
    const run=Math.hypot(v-u,b-a),count=Math.ceil(run/(small?.15:.36));
    const angle=sign*Math.atan2(b-a,v-u);
    for(let k=0;k<count;k++){
     const t=(k+.5)/count;
     course(row++,(y,d,tone)=>{
      const lift=gauge*(.64+.42*vary());
      // Vary the downhill edge while retaining the uphill lap.
      const extension=lap*(vary()-.35)*1.1;
      const tilt=.035+.078*vary();
      // Let the final course project past the fascia like GenerateHouse.
      const lip=i===8&&k===count-1&&!small?.19:0;
      const along=sign*(lip+extension)/2+lap*(vary()-.5)*.38;
      const x=sign*(u+(v-u)*t)+Math.cos(angle)*along-Math.sin(angle)*lift;
      const z=a+(b-a)*t+thick+Math.cos(angle)*lift+Math.sin(angle)*along;
      f.solid(tone,x,y,z,run/count+2*lap+lip+extension,d,gauge,angle-sign*tilt);
     });
    }
   }
  }
  // Paired cap wings cover the joint on both sides of the peak.
  const slope=Math.atan2(height*(1-(7/8)**power),half/8);
  const wing=small?.09:.18;
  course(0,(y,d,tone)=>{
   const top=height+thick+gauge*(1.7+.12*vary())/Math.cos(slope);
   for(const sign of [-1,1])f.solid(tone,sign*wing*.45*Math.cos(slope),y,
    top-wing*.45*Math.sin(slope),wing,d,gauge*1.15,-sign*slope);
  });
  return strips;
 }
 if(stone)box(8,0,0,base+.05,2*X+.14,2*Y-.02,.11);
 const thatch=['straw','reed','aged'].includes(roofType);
 let mantle;
 if(thatch){
  const hip=roofType==='aged'?1:roofType==='reed'?.48:0;
  const inset=Math.min(Y*.68,X*.72)*hip;
  mantle={X,Y,base:base+.1,rise,hip,inset,pad,seed,roofType};
  // The truncated gable terminates at the underside of the end slope.
  const top=rise*(1-hip);
  if(!oak)for(const y of [-gableFace,gableFace])for(const sign of [-1,1]){
   const u=X*sign,v=u*hip;
   if(!top){
    faces.push([stone?16:11,0,y,base,u,y,base,u,y,base+.1,0,y,base+.1]);
    continue;
   }
   faces.push([stone?16:11,0,y,base,u,y,base,u,y,base+.1,v,y,base+.1+top]);
   faces.push([stone?16:11,0,y,base,v,y,base+.1+top,0,y,base+.1+top,0,y,base+.1+top]);
  }
 }
 if(oak){
  const high=rise*(1-(mantle?.hip??0));
  const half=h=>X*(1-(Math.max(0,h)/rise)**(thatch||straight?1:1/1.66));
  for(const sign of [-1,1]){
   const y=sign*gableFace;
   for(let h=-.1,k=0;h<high;h+=.168,k++){
    const b=Math.min(high,h+.168),l=half(h),r=half(b);
    const a=base+.1+h,t=base+.1+b;
    faces.push([18+k%4,-l,y,a,l,y,a,r,y,t,-r,y,t]);
    box(17,0,y+sign*.006,a,2*l,.018,.009);
   }
   if(high>0)box(17,0,y+sign*.01,base+(.1+high)/2,.08,.05,high+.1);
  }
 }
 const strips=thatch?[]:slopes(frame(0,0,base+.1,0),X,Y,rise,straight?1:1.66,false);
 function windowAt(x,y,z,yaw,id,scale,dormer){
  const f=frame(x,y,z,yaw),j=dormer?id+3:Math.trunc(seed+17.6)+id;
  const jitter=dormer?.2:1;
  const u=(random(159,j)*.4-.2)*jitter,h=(random(18,j)*.05-.025)*jitter;
  const cols=dormer?2:Math.round(random(j,21)*4294967295)%3===2?4:2;
  const w=.33*scale*(cols+(random(57,j)*.2-.1)*jitter);
  const b=scale*(.8+.3*random(60,Math.max(0,id-(yaw===Math.PI?1:0))));
  const center=f.point(u,.02,h);
  windows.push(center);box(12,...center,w,.018,b,yaw);
  const post=dormer?.07:.07*scale;
  for(let k=0;k<=cols;k++)if(!dormer||k===0||k===cols)f.solid(4,u+w*(k/cols-.5),.04,h,post,.065,b+post);
  const rows=dormer?1:3;
  for(let k=0;k<=rows;k++)f.solid(4,u,.04,h+b*(k/rows-.5),w+post,.075,post);
  if(random(id,75)>.21667&&(!dormer||random(id,3)>.55)){
   // Skip former flower-box samples to preserve the rest of the seeded layout.
   serial+=14*3;
  }
 }
 for(const s of [1,-1])if(!thatch&&!cuts[s>0?0:2].some(([a,b])=>a<.9&&b>-.9))windowAt(0,s*(gableFace+.05),base+.32*rise,s===1?0:Math.PI,s===1?0:1,.7,false);
 const n=thatch?0:Math.floor(2*Y/1.2),z=base+.6+rise*.1**(straight?1:1.66);
 let index=0;
 for(const s of [1,-1])for(let i=1;i<n;i++){
  const id=(s===1?i-1:n+i-2);
  if(random(Math.trunc(seed+2.7+id),22)<=.35)continue;
  const x=s*.9*X,y=s*Y*(2*i/n-1),yaw=s*Math.PI/2;
  if(cuts[s>0?3:1].some(([a,b])=>s*y+.65>a&&s*y-.65<b))continue;
  const f=frame(x,y,z,yaw);
  f.solid(oak?18:stone?0:11,0,-.4,-.28,.64,.8,.32);
  slopes(frame(x,y,z-.02,yaw),.32,0,.5+.1*random(0,Math.trunc(seed)),straight?1:.5,true);
  windowAt(x,y,z,yaw,index++,.5,true);
 }
 // The last solids and quads form the chimney, independent of the house finish.
 const chimney={firstPart:parts.length,firstFace:faces.length};
 // Select one of the original roof samples, clear of openings and edges.
 const sites=scatter(strips,.9,1.3).filter(([x,y])=>
  Math.abs(x)>=.5&&Math.abs(x)<=X-.5&&Math.abs(y)<=Y-.45&&
  windows.every(([a,b])=>Math.hypot(a-x,b-y)>=.8));
 {
  // The third course boundary is clear of dormers even on a 2x2 roof.
  const [x,y,h]=sites[Math.floor(sample()*sites.length)]??
   [X*3/8,0,.08+rise*(5/8)**(straight||thatch?1:1.66)];
  const height=1+.5*sample(),top=base+.1+h+height-.3;
  const w=.45*(.8+.4*sample()),d=.3*(.8+.4*sample());
  // Taper the stack to 70% below its extruded lip.
  const bottom=top-height;
  for(const sign of [-1,1]){
   const f=frame(x,y,bottom,sign>0?0:Math.PI);
   f.quad(0,[-w/2,d/2,0],[w/2,d/2,0],[w*.35,d*.35,height],[-w*.35,d*.35,height]);
   f.quad(0,[w/2,d/2,0],[w/2,-d/2,0],[w*.35,-d*.35,height],[w*.35,d*.35,height]);
  }
  box(8,x,y,top,.85*w,.85*d,.15);
  for(const k of [-1,1])box(4,x+k*.09,y,top+.16,.085,.085,.28);
 }
 const limits=cuts.map((c,i)=>c.length?(i%2?width:depth):null);
 return {ridge,windows,parts,faces,limits,mantle,chimney};
}
