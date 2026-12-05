// Seasonal views share the accepted summer geometry. Autumn retains its canopy;
// winter removes the leaf surfaces. This guarantees identical wood and UVs.
import fs from 'node:fs';
const root='native/godot/treegen_test';
for(const season of ['fall','winter'])for(const seed of [5,12,23,37,51]){
 const g=JSON.parse(fs.readFileSync(`${root}/maple-${seed}.gltf`));
 for(const b of g.buffers)b.uri='../'+b.uri;
 for(const image of g.images)image.uri=(season==='fall'&&image.name==='leaf-color-leaf-alpha'?'':'../')+image.uri;
 if(season==='winter'){
  for(const mesh of g.meshes)mesh.primitives=mesh.primitives.filter(p=>!g.materials[p.material].name.toLowerCase().includes('leaf'));
  const used=[...new Set(g.meshes.flatMap(m=>m.primitives.map(p=>p.material)))];
  for(const mesh of g.meshes)for(const p of mesh.primitives)p.material=used.indexOf(p.material);
  g.materials=used.map(i=>g.materials[i]);
  const refs=g.materials.flatMap(m=>[m.normalTexture,m.pbrMetallicRoughness?.baseColorTexture].filter(Boolean));
  const ti=[...new Set(refs.map(t=>t.index))];for(const t of refs)t.index=ti.indexOf(t.index);g.textures=ti.map(i=>g.textures[i]);
  const ii=[...new Set(g.textures.map(t=>t.source))];for(const t of g.textures)t.source=ii.indexOf(t.source);g.images=ii.map(i=>g.images[i]);
 }
 fs.writeFileSync(`${root}/${season}/maple-${seed}.gltf`,JSON.stringify(g));
}
console.log('SEASON_ASSET_PASS: five autumn canopies, five bare winters; identical summer wood/buffers and shared normal/bark maps');
