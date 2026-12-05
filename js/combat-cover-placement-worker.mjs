import {coverPlacements} from './combat-cover-placement.mjs';
onmessage=({data})=>{try{const start=performance.now(),items=coverPlacements(data.face,data.tuning);postMessage({generation:data.generation,key:data.key,items,computeMs:performance.now()-start});}catch(error){postMessage({error:String(error)});}};
