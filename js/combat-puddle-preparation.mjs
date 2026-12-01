// Pure preparation shared by the renderer and the worker evaluation fixture.
export function createPuddleParticleBuffers(limit=384){return {positions:new Float32Array(limit*3),alpha:new Float32Array(limit),sizes:new Float32Array(limit),mist:new Float32Array(limit)};}
// Only share identical queries within this synchronous preparation call. Visibility,
// water level and terrain may change before the next frame, even at the same point.
export function puddleEligibility(effects){
 const faces=new Map();
 return p=>{
  let xs=faces.get(p.face);if(!xs)faces.set(p.face,xs=new Map());
  let ys=xs.get(p.x);if(!ys)xs.set(p.x,ys=new Map());
  if(!ys.has(p.y))ys.set(p.y,!!effects.sampleFace(p.face,p.x,p.y));
  return ys.get(p.y);
 };
}
export function preparePuddleParticles(particles,eligible,buffers){
 const {positions,alpha,sizes,mist}=buffers;let count=0;
 for(const p of particles){
  const t=p.age,h=p.mist?p.vz*t-.2*t*t:p.vz*t-1.8*t*t;
  if(h<0||!eligible(p))continue;
  if(count>=alpha.length)throw new RangeError('Puddle particle buffer capacity exceeded');
  const offset=count*3;positions[offset]=p.x+p.vx*t*p.unit;positions[offset+1]=p.y+p.vy*t*p.unit*p.squash;positions[offset+2]=p.height+h;
  sizes[count]=(p.size??3.5)*(p.mist?1+t*1.2:1);mist[count]=p.mist?1:0;
  alpha[count++]=(1-t/p.life)*(p.mist?.18*Math.min(1,t/.10):.9)*p.visibility;
 }
 return count;
}
export function preparePuddleRings(rings,buffer){
 buffer.fill(0);for(let i=0;i<rings.length;i++){const p=rings[i];buffer.set([p.x,p.y,.02+p.reach*p.age/p.life,(1-p.age/p.life)*(p.strength??.75)],i*4);}
 return rings.length;
}
