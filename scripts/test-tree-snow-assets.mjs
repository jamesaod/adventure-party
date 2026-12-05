import fs from 'node:fs';import assert from 'node:assert/strict';
const folder=process.argv[2]||'native/godot/generated/object-snow';
for(const id of ['maple-5','maple-12','maple-23','maple-37','maple-51','fir-1','fir-2','fir-3','fir-4','fir-5']){
 const r=JSON.parse(fs.readFileSync(folder+'/'+id+'.json'));assert.equal(r.version,3);let previous=[0,0];
 for(const l of r.levels){assert(Math.abs(l.retainedVolume+l.shedVolume-l.inputVolume)<1e-7);assert(l.roundedVolume<=l.inputVolume+1e-7);assert(l.settledTriangles>0&&l.roundedTriangles>0);assert(l.settledRenderedVolume>previous[0]&&l.roundedRenderedVolume>previous[1],'Rendered snow must increase at each tested depth: '+id);previous=[l.settledRenderedVolume,l.roundedRenderedVolume];}
 const a=r.levels.find(l=>l.inches===3),b=r.levels.find(l=>l.inches===12),ratios=[b.settledRenderedVolume/a.settledRenderedVolume,b.roundedRenderedVolume/a.roundedRenderedVolume];assert(ratios.every(v=>v>1.5),'Snow must not plateau between 3 and 12 inches: '+id);console.log('TREE_GROWTH_ASSET_PASS',id,'3-to-12-inch rendered-depth-integral ratios',ratios);
}
