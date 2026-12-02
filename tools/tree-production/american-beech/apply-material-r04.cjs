const fs = require('node:fs');
const path = require('node:path');
// Run from repository root; pass the isolated Clearance03 SpeedTree export folder.
const source = process.argv[2];
if (!source) throw new Error('Usage: node tools/tree-production/american-beech/apply-material-r04.cjs <Clearance03 export directory>');
const dest = 'assets/terrain/american-beech';
const file = path.join(dest, 'beech-green-balanced.gltf');
const gltf = JSON.parse(fs.readFileSync(file, 'utf8'));
if (gltf.buffers[0].uri !== 'beech-clearance03.bin') throw new Error('Expected Clearance03 geometry');
const pairs = [
 ['Maple_Bark_1_Color', 'Beech_R04_Bark_Color'],
 ['Maple_Bark_1_Normal', 'Beech_R04_Bark_Normal'],
 ['SugarMaple_Cluster_Green_Color', 'Beech_R04_Leaf_Color'],
 ['SugarMaple_Cluster_Green_Normal', 'Beech_R04_Leaf_Normal'],
];
for (const [input] of pairs) fs.accessSync(path.join(source, input + '.png'));
for (const [i, [input, output]] of pairs.entries()) {
 fs.copyFileSync(path.join(source, input + '.png'), path.join(dest, output + '.png'));
 gltf.images[i].uri = output + '.png';
}
gltf.materials[0].pbrMetallicRoughness.baseColorFactor = [.94, .94, .94, 1];
gltf.materials[0].normalTexture.scale = 1;
gltf.materials[1].normalTexture.scale = 1;
gltf.materials[1].pbrMetallicRoughness.roughnessFactor = .8;
fs.writeFileSync(file, JSON.stringify(gltf));
console.log('Beech R04 materials applied; geometry untouched. Run build-godot-outdoor.mjs and import/test Godot.');
