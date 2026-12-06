import fs from 'node:fs';import path from 'node:path';
import {STUDIO_WEAPONS} from '../js/studio-equipment.mjs';import {STUDIO_SHIELDS} from '../js/studio-shield.mjs';import {BACK_ITEMS} from '../js/studio-back-equipment.mjs';
export function packageWorkshop(repo,target){
 const copy=relative=>{const src=path.join(repo,relative),dst=path.join(target,relative);fs.mkdirSync(path.dirname(dst),{recursive:true});fs.copyFileSync(src,dst);};
 fs.mkdirSync(target,{recursive:true});
 for(const file of fs.readdirSync(repo))if(file.endsWith(".html"))copy(file);
 fs.cpSync(path.join(repo,"css"),path.join(target,"css"),{recursive:true});
 for(const folder of ['assets/characters/quaternius','assets/characters/synty-starter','assets/textures/ui','assets/models/weapons/flail-pieces','assets/models/kevin-reference'])fs.cpSync(path.join(repo,folder),path.join(target,folder),{recursive:true});
 for(const file of fs.readdirSync(path.join(repo,'assets'),{recursive:true}))if(/\.(mjs|js|json)$/.test(file))copy(path.join('assets',file));
 for(const folder of ['js','assets/vendor/three'])fs.cpSync(path.join(repo,folder),path.join(target,folder),{recursive:true});
 for(const name of fs.readdirSync(path.join(repo,'scripts')))if(name.endsWith('.mjs'))copy('scripts/'+name);
 for(const name of fs.readdirSync(path.join(repo,'data/mobs')))if(name.endsWith('.workshop-unit.json')){const relative='data/mobs/'+name;copy(relative);const p=JSON.parse(fs.readFileSync(path.join(repo,relative),'utf8'));copy(p.model.file);}
 for(const file of ['ability_rules.mjs','characteristic_rules.mjs'])copy('scripts/godotjs-battlefield/'+file);
 copy('data/studio-models.json');
 copy('data/animation-library-sources.json');
 const animationCatalog=JSON.parse(fs.readFileSync(path.join(repo,'data/animation-library-sources.json'),'utf8'));
 for(const file of new Set([...animationCatalog.animations.map(e=>e.file),'assets/animations/locomotion/sword-shield-run.fbx','assets/animations/locomotion/walking-test.fbx']))copy(file);
 const kevinManifest='.local/kevin-animations/manifest.json';
 if(fs.existsSync(path.join(repo,kevinManifest))){
  copy(kevinManifest);const manifest=JSON.parse(fs.readFileSync(path.join(repo,kevinManifest),'utf8'));
  for(const file of new Set(manifest.clips.map(e=>e.file)))copy(path.join('.local/kevin-animations',file));
 }
 const modelCatalog=JSON.parse(fs.readFileSync(path.join(repo,'data/studio-models.json'),'utf8'));
 for(const model of modelCatalog.models.filter(m=>!modelCatalog.studioModelIds||modelCatalog.studioModelIds.includes(m.id)))copy(model.file);
 for(const item of [...STUDIO_WEAPONS,...STUDIO_SHIELDS,...BACK_ITEMS])if(item.file)copy(item.file);
 copy('assets/models/weapons/low-poly-medieval/quiver.glb');
 console.log('Packaged original Workshop service, catalogs and model assets at '+target);
}
