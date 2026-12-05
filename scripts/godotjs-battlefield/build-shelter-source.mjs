import fs from 'node:fs';
// Extract the original pure computations without loading Three's render objects.
export function buildShelterSource(){
 const source=fs.readFileSync(new URL('../../js/combat-snow-shelter.mjs',import.meta.url),'utf8');
 const start=source.indexOf('export function configureSnowShelter(');
 if(start<0||!source.includes('const size=1024,'))throw Error('Shelter source contract changed');
 const functions=source.slice(start);
 const preamble=`// Generated from js/combat-snow-shelter.mjs. Do not hand-edit.
const size=1024,data=new Uint8Array(size*size),texture={needsUpdate:false};let revision=0;
const value={fromArray(b){[this.x,this.y,this.z,this.w]=b;}};const snowShelterUniforms={snowShelterBounds:{value}};
`;
 fs.writeFileSync(new URL('./snow_shelter_source.generated.mjs',import.meta.url),preamble+functions);
}
