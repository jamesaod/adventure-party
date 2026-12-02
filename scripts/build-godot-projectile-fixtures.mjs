import fs from 'node:fs';
const source=fs.readFileSync('js/combat-effect-animation.js','utf8');
const body=source.match(/function solveMissileFlight\(distance,startHeight,endHeight,speed\)\{([\s\S]*?)\n\}/)?.[1];
if(!body)throw Error('Browser ballistic solver changed');
const solve=new Function('distance','startHeight','endHeight','speed',body);
const cases=[];
for(const distance of [1,10,50,200,600,3000])for(const end of [0,4.5,15])for(const speed of [225,400])cases.push({distance,start:4.5,end,speed,expected:solve(distance,4.5,end,speed)});
fs.writeFileSync('native/godot/generated/projectile-fixtures.json',JSON.stringify(cases,null,2)+'\n');
console.log('Projectile reference cases:',cases.length);
