// Read the original declarative field groups; do not rename or recategorize them.
import fs from 'node:fs';
import vm from 'node:vm';
const source=fs.readFileSync(new URL('../js/mob-workshop-creature-panel.mjs',import.meta.url),'utf8').replaceAll('\r\n','\n');
const declaration=source.split(' const fields=')[1]?.split(';\n function input')[0];
if(!declaration)throw Error('Original Workshop creature field declaration changed; review the migration.');
const fields=vm.runInNewContext('('+declaration+')',Object.create(null),{timeout:1000});
fs.writeFileSync(new URL('../native/godot/workshop_fields.json',import.meta.url),JSON.stringify(fields,null,2));
