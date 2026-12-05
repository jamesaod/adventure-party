import fs from 'node:fs';import crypto from 'node:crypto';
const root='native/godot/treegen_test',summer=JSON.parse(fs.readFileSync(root+'/manifest.json'));
for(const season of ['fall','winter']){
 const manifest={...summer,season,scope:season==='fall'?'Peak autumn colors on retained summer canopy':'Bare winter, exact summer wood'};
 manifest.seeds=summer.seeds.map(row=>{const file=`${root}/${season}/maple-${row.seed}.gltf`,g=JSON.parse(fs.readFileSync(file));return {...row,triangles:g.meshes.flatMap(m=>m.primitives).reduce((n,p)=>n+g.accessors[p.indices].count/3,0),sha256:crypto.createHash('sha256').update(fs.readFileSync(file)).digest('hex')};});
 fs.writeFileSync(`${root}/${season}/manifest.json`,JSON.stringify(manifest,null,2));
}
console.log('SEASON_MANIFEST_PASS');
