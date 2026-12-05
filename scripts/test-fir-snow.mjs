import fs from 'node:fs';import assert from 'node:assert/strict';import {loadSnowSource,pngAlpha} from './object-snow-source.mjs';
const expected=[4268,2950,3024,3366,3808];
for(let i=1;i<=5;i++){
 const folder='native/godot/generated/firs/fir-'+String(i).padStart(2,'0'),g=JSON.parse(fs.readFileSync(folder+'/tree.gltf'));
 assert.equal(g.meshes.flatMap(m=>m.primitives).reduce((n,p)=>n+g.accessors[p.attributes.POSITION].count/3,0),expected[i-1]);
 const source=loadSnowSource('fir',i,1.5/3.048);assert.equal(source.triangles.length,expected[i-1]);
 let solid=0,gap=0;for(const t of source.triangles.filter(t=>t.foliage))for(const [u,v] of [[.1,.1],[.8,.1],[.1,.8],[.33,.33]]){if(t.covered(u,v))solid++;else gap++;}
 assert(solid>0&&gap>0,'Needle transparency must reject unsupported card pixels');
 const report=JSON.parse(fs.readFileSync('native/godot/generated/object-snow/fir-'+i+'.json'));let previous=[0,0];
 for(const l of report.levels){assert(l.retainedVolume>=previous[0]&&l.roundedVolume>=previous[1]);assert(Math.abs(l.retainedVolume+l.shedVolume-l.inputVolume)<1e-7);assert(l.roundedVolume<=l.inputVolume+1e-7);assert(l.settledTriangles>0&&l.roundedTriangles>0);previous=[l.retainedVolume,l.roundedVolume];}
 console.log('FIR_ASSET_PASS',i,expected[i-1],'triangles, alpha samples',solid,gap);
}
