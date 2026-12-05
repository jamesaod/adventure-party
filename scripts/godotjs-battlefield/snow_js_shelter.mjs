import {configureSnowShelter,snowExposureAt} from './snow_shelter_source.generated.mjs';
// Native consumers currently require a byte exposure for every accumulation texel.
// Keep that mirror, but build the canopy at the browser's 1024 resolution and use
// its exact bilinear sampler. Accumulation/track resolution is independent.
export function canopyExposure(size,bounds,trees){
 configureSnowShelter(trees.map(t=>({...t,irregular:t.irregular??true})),bounds,1,1);
 const out=new Uint8Array(size*size);
 for(let y=0;y<size;y++)for(let x=0;x<size;x++)out[y*size+x]=Math.round(255*snowExposureAt(bounds[0]+(x+.5)*bounds[2]/size,bounds[1]+(y+.5)*bounds[3]/size));
 return out;
}
