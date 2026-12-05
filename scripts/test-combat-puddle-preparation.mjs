import assert from 'node:assert/strict';
import {CombatPuddleEffects} from '../js/combat-puddle-effects.mjs';
import {createPuddleParticleBuffers,preparePuddleParticles,puddleEligibility,preparePuddleRings} from '../js/combat-puddle-preparation.mjs';
// Frozen pre-R495 renderer formula, compared byte-for-byte with prepared buffers.
function reference(effects,b){let count=0;const {positions,alpha,sizes,mist}=b;
 for(const p of effects.particles){const t=p.age,h=p.mist?p.vz*t-.2*t*t:p.vz*t-1.8*t*t;if(h<0||!effects.sampleFace(p.face,p.x,p.y))continue;const offset=count*3;positions[offset]=p.x+p.vx*t*p.unit;positions[offset+1]=p.y+p.vy*t*p.unit*p.squash;positions[offset+2]=p.height+h;sizes[count]=(p.size??3.5)*(p.mist?1+t*1.2:1);mist[count]=p.mist?1:0;alpha[count++]=(1-t/p.life)*(p.mist?.18*Math.min(1,t/.10):.9)*p.visibility;}return count;
}
let seed=7;const random=()=>((seed=(Math.imul(seed,1664525)+1013904223)>>>0)/2**32);
const face={grass:true,snowEligible:1,grassUnit:128/3,grassSquash:.568329,visibility:.65,points:[{x:-200,y:-200},{x:200,y:-200},{x:200,y:200},{x:-200,y:200}]};
let water=.12,visible=true,calls=0;
const fx=new CombatPuddleEffects({elevation:()=>-.1524,water:()=>water,visible:()=>visible,random});const sample=fx.sampleFace.bind(fx);fx.sampleFace=(...args)=>{calls++;return sample(...args);};
const a=createPuddleParticleBuffers(),b=createPuddleParticleBuffers();let frames=0;
function compare(){const before=reference(fx,a),after=preparePuddleParticles(fx.particles,puddleEligibility(fx),b);assert.equal(after,before);for(const name of Object.keys(a)){const n=after*(name==='positions'?3:1);assert.deepEqual(b[name].subarray(0,n),a[name].subarray(0,n),name);}frames++;}
for(let i=0;i<180;i++){fx.collect([face]);fx.begin(i*16,{type:i<100?'rain':'clear',intensity:1},{snow:i>130,hidden:i===140});if(i%20===0){fx.collect([face]);fx.impact(0,0);}compare();}
fx.reset();fx.collect([face]);fx.impact(0,0);calls=0;preparePuddleParticles(fx.particles,puddleEligibility(fx),b);assert.equal(calls,1,'140 droplets at one contact need one water/visibility check');
water=0;assert.equal(preparePuddleParticles(fx.particles,puddleEligibility(fx),b),0,'Drying invalidates on the next call');water=.12;visible=false;assert.equal(preparePuddleParticles(fx.particles,puddleEligibility(fx),b),0);visible=true;compare();
const second={...face};fx.particles.push({...fx.particles[0],face:second});calls=0;preparePuddleParticles(fx.particles,puddleEligibility(fx),b);assert.equal(calls,2,'Different faces cannot share visibility decisions');
fx.particles.push({...fx.particles[0],x:1});calls=0;preparePuddleParticles(fx.particles,puddleEligibility(fx),b);assert.equal(calls,3,'Different contact points remain independent');compare();
const ringBuffer=new Float32Array(96*4).fill(123),expected=new Float32Array(96*4);fx.rings.forEach((p,i)=>expected.set([p.x,p.y,.02+p.reach*p.age/p.life,(1-p.age/p.life)*(p.strength??.75)],i*4));preparePuddleRings(fx.rings,ringBuffer);assert.deepEqual(ringBuffer,expected);preparePuddleRings([],ringBuffer);assert.ok(ringBuffer.every(x=>x===0));
fx.scene({});compare();assert.equal(fx.particles.length,0);
console.log(`PASS ${frames} exact particle buffer comparisons, ring parity, unique-contact reuse, water/visibility changes, snow, hidden time and scene reset`);
