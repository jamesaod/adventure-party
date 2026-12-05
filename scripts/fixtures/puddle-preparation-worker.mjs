// Benchmark-only worker. Not instantiated by the game.
import {createPuddleParticleBuffers,preparePuddleParticles,preparePuddleRings} from '../../js/combat-puddle-preparation.mjs';
onmessage=({data})=>{try{const started=performance.now(),buffers=createPuddleParticleBuffers(),rings=new Float32Array(96*4),count=preparePuddleParticles(data.particles,p=>p.eligible,buffers);preparePuddleRings(data.rings,rings);postMessage({id:data.id,count,...buffers,rings,computeMs:performance.now()-started},[...Object.values(buffers).map(b=>b.buffer),rings.buffer]);}catch(error){postMessage({id:data.id,error:String(error)});}};
postMessage({ready:true});
