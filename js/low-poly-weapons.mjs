import {upgradeEquipmentRepresentations} from './equipment-representation-upgrades.mjs';
import {EQUIPMENT_TEXTURE_REDUCTION} from './equipment-texture-reduction.mjs';
import {WEAPON_TEXTURE_REDUCTION} from './weapon-texture-reduction.mjs';
import {MESHY_WEAPONS_1} from './meshy-weapons-1-assets.mjs';
import {LOW_POLY_WEAPON_ASSETS as assets} from './low-poly-weapon-assets.mjs';
export const WEAPON_MODEL_REVISION=100;
// Unit-length +Y assets. Native lengths use the existing Studio calibration.
export function installLowPolyWeapons(catalog){
 const copy=id=>structuredClone(catalog[id]);
 function add(id,name,base,rules={}){const item=copy(base);item.id=id;item.name=name;item.rules={...item.rules,...rules};item.appearance={...item.appearance,appearanceId:id,studioId:id};catalog[id]=item;return item;}
 const plain=add('long-sword','Long Sword','flaming-sword-5');
 for(const key of ['lightSource','magicHitBonus','magicDamageBonus','bonusDamageExpression','bonusDamageType'])delete plain.rules[key];
 add('hand-axe','Hand Axe','battle-axe',{catalogWeaponId:'axe-hand',baseName:'Hand Axe',handsRequired:1,damageSM:'1d6',damageL:'1d4',encumbrance:5,cost:'1 gp'});
 plain.rules.magicHitBonus=0;plain.rules.magicDamageBonus=0;
 const custom=(id,name,base,damageSM,damageL,cost,weight,size,speedFactor)=>add(id,name,base,{catalogWeaponId:null,baseName:name,handsRequired:2,damageSM,damageL,cost,encumbrance:weight,size,speedFactor});
 custom('two-handed-battle-axe','Two-Handed Battle Axe','battle-axe','1d10','2d8','10 gp',10,'M',9);
 custom('great-mace','Great Mace','mace','1d8+1','2d4','20 gp',20,'M',10);
 custom('maul','Maul','mace','2d4','1d10','5 gp',10,'L',9);
 add('two-handed-falchion','Two-Handed Falchion','two-handed-sword',{handsRequired:2});
 for(const id of ['warhammer','warhammer-2'])add(id,id==='warhammer'?'Warhammer — Type 1':'Warhammer — Type 2','mace',{catalogWeaponId:'hammer-war-light',baseName:'Warhammer',handsRequired:1,damageSM:'1d4+1',damageL:'1d4',encumbrance:5,cost:'1 gp'});
 add('spear-2','Spear — Type 2','spear');
 const staff=add('staff','Staff','wooden-staff',{handsRequired:1});
 staff.appearance.poseProfileId='wizard-staff-grip';
 catalog['wooden-staff'].name='Quarterstaff';
 add('longbow','Longbow','recurve-bow',{baseName:'Longbow',catalogMissileWeaponId:'bow-long'});
 add('composite-longbow','Composite Longbow','recurve-bow',{baseName:'Composite Longbow',catalogMissileWeaponId:'bow-composite-long'});
 const rows=[
 ['flaming-sword-5','sword_3',.55,.12],['long-sword','sword_3',.55,.12],
 ['hand-axe','axe_3',.40,.22],['two-handed-battle-axe','axe_5',.80,.18],
 ['dagger','dagger_2',.205,.19],['warhammer','hammer_1',.40,.18],['warhammer-2','hammer_3',.40,.18],['maul','hammer_5',.80,.18],
 ['two-handed-falchion','longsword_4',.78,.16],['two-handed-sword','longsword_5',.78,.16],
 ['morning-star','mace_1',.385417,.18],['mace','mace_2',.359722,.18],['great-mace','mace_4',.80,.18],
 ['spear','spear_4',1.18,.35],['spear-2','spear_5',1.18,.35],
 ['wooden-staff','staff_1',.925,.42],['staff','staff_2',.925,.42],
 ['broadsword','sword_4',.488194,.13],['scimitar','sword_5',.436806,.14],
 ['longbow','bow_1',.90,.5],['composite-longbow','bow_2',.90,.5],['crossbow','bow_cross',.42,.25]
 ];
 for(const [id,mesh,nativeScale,gripY] of rows){
  const item=catalog[id],old=item.appearance,a=assets[mesh];
  const hands=item.rules.handsRequired??old.handsRequired??1;
  item.rules.handsRequired=hands;
  const bow=id==='longbow'||id==='composite-longbow';
  const pose=bow?'bow':id==='crossbow'?'direct-fire':hands===2?'two-handed-swing':old.poseProfileId||'one-handed-swing';
  item.physical={calibratedLengthInches:Math.round(nativeScale*77.8*10)/10,status:'Experimental low-poly model; grip remains adjustable in Equipment Fit.'};
  item.appearance={appearanceId:id,studioId:old.studioId,visualClass:bow?'bow':old.visualClass||'sword',representation:'source-gltf-v1',asset:a.asset,runtimeAsset:a,attachment:bow?'left-hand':'right-hand',handsRequired:hands,poseProfileId:pose,primaryAxis:[0,1,0],grip:[0,gripY,0],nativeScale,defaultSizePercent:100,position:[.015,.05,.005],rotationDegrees:id==='crossbow'?[180,0,0]:[-90,0,0],presetRevision:WEAPON_MODEL_REVISION,
   ...(hands===2&&!bow&&id!=='crossbow'?{secondaryGrip:[0,Math.max(.04,gripY-.12),0]}:{}),
   ...(bow?{drawnAsset:assets[mesh+'_1'].asset,attachmentHand:'left'}:{}),
   ...(id==='flaming-sword-5'||id==='long-sword'?{flameSpan:{base:[0,.29,0],tip:[0,.98,0]}}:{})};
 }
 // User-authored 1.0 equipment; retain older weapon IDs and saved fits.
 for(const [id,name,base,length,grip] of [['spear-1','1.0 Spear','spear',78,.35],['axe-1','1.0 Axe','battle-axe',28,.18]]){
  const item=add(id,name,base,{handsRequired:1});const a=MESHY_WEAPONS_1[id];
  item.physical={authoredLengthInches:length,calibratedLengthInches:length,status:'Measured approximately from the user supplied one-foot silhouette grid (2026-11-23).' };
  item.appearance={appearanceId:id,studioId:id,visualClass:base==='spear'?'spear':'battle-axe',representation:'source-gltf-v1',asset:`assets/models/weapons/meshy-1/${id}.glb`,runtimeAsset:a,source:{originalFilename:a.originalFilename,originalSha256:a.originalSha256},attachment:'right-hand',handsRequired:1,poseProfileId:base==='spear'?'one-handed-thrust':'one-handed-swing',primaryAxis:[0,1,0],grip:[0,grip,0],nativeScale:length*.0254,defaultSizePercent:100,position:[.015,.05,.005],rotationDegrees:[-90,0,0],presetRevision:WEAPON_MODEL_REVISION};
 }
 {
  const id='voulge-guisarme-1',a=MESHY_WEAPONS_1[id];
  const item=add(id,'1.0 Voulge-Guisarme','lucerne-hammer',{catalogWeaponId:null,baseName:'Guisarme-voulge',handsRequired:2,damageSM:'2d4',damageL:'2d4',damageType:'piercing/slashing',encumbrance:15,cost:'8 gp',size:'L',speedFactor:10,setAgainstCharge:false});
  item.physical={authoredLengthInches:null,calibratedLengthInches:84,status:'Provisional 7-foot fit; adjust size and grip per model.'};
  item.appearance={...item.appearance,appearanceId:id,studioId:id,asset:`assets/models/weapons/meshy-1/${id}.glb`,runtimeAsset:a,source:{originalFilename:a.originalFilename,originalSha256:a.originalSha256},representation:'source-gltf-v1',handsRequired:2,poseProfileId:'two-handed-swing',primaryAxis:[0,1,0],grip:[0,.35,0],secondaryGrip:[0,.20,0],nativeScale:84*.0254,rotationDegrees:[-90,0,0],presetRevision:WEAPON_MODEL_REVISION};
 }
 {
  const id='longbow-1',a=MESHY_WEAPONS_1[id];
  const item=add(id,'1.0 Longbow','longbow');
  item.physical={authoredLengthInches:72,calibratedLengthInches:72,status:'Six-foot longbow from the user supplied one-foot silhouette grid (2026-11-23).' };
  item.appearance={...item.appearance,appearanceId:id,studioId:id,asset:`assets/models/weapons/meshy-1/${id}.glb`,runtimeAsset:a,source:{originalFilename:a.originalFilename,originalSha256:a.originalSha256},grip:a.grip,nativeScale:72*.0254,attachment:'left-hand',attachmentHand:'left',poseProfileId:'bow',presetRevision:WEAPON_MODEL_REVISION};
  delete item.appearance.drawnAsset;
 }
 {
  const id='shortsword-1',a=MESHY_WEAPONS_1[id],item=add(id,'1.0 Shortsword','short-sword');
  item.physical={authoredLengthInches:30,calibratedLengthInches:30,status:'Approximately 2.5 feet from the user silhouette chart.'};
  item.appearance={appearanceId:id,studioId:id,visualClass:'short-sword',representation:'source-gltf-v1',asset:`assets/models/weapons/meshy-1/${id}.glb`,runtimeAsset:a,source:{originalFilename:a.originalFilename,originalSha256:a.originalSha256},attachment:'right-hand',handsRequired:1,poseProfileId:'one-handed-thrust',primaryAxis:[0,1,0],grip:[0,.14,0],nativeScale:30*.0254,defaultSizePercent:100,position:[.015,.05,.005],rotationDegrees:[-90,0,0],presetRevision:WEAPON_MODEL_REVISION};
 }
 {
  const id='longsword-1',a=MESHY_WEAPONS_1[id],item=add(id,'1.0 Longsword','long-sword');
  item.physical={authoredLengthInches:45,calibratedLengthInches:45,status:'Approximately 3.75 feet from the user silhouette chart.'};
  item.appearance={appearanceId:id,studioId:id,visualClass:'sword',representation:'source-gltf-v1',asset:`assets/models/weapons/meshy-1/${id}.glb`,runtimeAsset:a,source:{originalFilename:a.originalFilename,originalSha256:a.originalSha256},attachment:'right-hand',handsRequired:1,poseProfileId:'one-handed-swing',primaryAxis:[0,1,0],grip:[0,.14,0],nativeScale:45*.0254,defaultSizePercent:100,position:[.015,.05,.005],rotationDegrees:[-90,0,0],presetRevision:WEAPON_MODEL_REVISION};
 }
 {
  const id='light-crossbow-1',a=MESHY_WEAPONS_1[id],item=add(id,'1.0 Light Crossbow','crossbow',{baseName:'Light Crossbow',catalogMissileWeaponId:'crossbow-light',handsRequired:2,damageSM:'1d4+1',damageL:'1d4+1',damageType:'piercing',encumbrance:4,cost:'12 gp'});
  item.physical={authoredLengthInches:null,calibratedLengthInches:34,status:'Approximate 34-inch stock length from the user reference chart; grip requires model-specific review.'};
  item.appearance={...item.appearance,appearanceId:id,studioId:id,asset:`assets/models/weapons/meshy-1/${id}.glb`,runtimeAsset:a,source:{originalFilename:a.originalFilename,originalSha256:a.originalSha256},primaryAxis:[0,1,0],grip:[0,.43,-.025],nativeScale:34*.0254,rotationDegrees:[180,0,0],presetRevision:WEAPON_MODEL_REVISION};
 }
 // Experimental polearm support grips measured from Kevin CombatIdlePolearm01.
 for(const id of ['spear-1','voulge-guisarme-1']){const a=catalog[id].appearance;a.handsRequired=2;a.poseProfileId=id==='spear-1'?'two-handed-spear':'polearm';a.secondaryGrip=[0,a.grip[1]+.4238987283745917/a.nativeScale,0];a.preserveAuthoredTorso=true;}
 // One spear asset supports either grip. Minimum hands stays one for shields/off-hand items.
 for(const id of ['spear','spear-1','spear-2']){const item=catalog[id],a=item.appearance;item.rules.handsRequired=1;item.rules.versatile=true;a.handsRequired=1;a.poseProfileId='one-handed-thrust';a.secondaryGrip??=[0,a.grip[1]+.4238987283745917/a.nativeScale,0];a.preserveAuthoredTorso=true;}
 catalog['arrow']={id:'arrow',name:'Arrow',category:'item',slot:'inventory',rules:{catalogWeaponId:'arrows',damageSM:'1d6',damageL:'1d6'},appearance:null,modelAsset:assets.arrow_1.asset};
 catalog['arrow-1']={...structuredClone(catalog.arrow),id:'arrow-1',name:'1.0 Arrow',originalModelAsset:'assets/models/weapons/meshy-1/arrow-1.glb',modelAsset:'assets/models/weapons/meshy-1/arrow-1-128.glb',runtimeAsset:WEAPON_TEXTURE_REDUCTION['assets/models/weapons/meshy-1/arrow-1.glb'],physical:{authoredLengthInches:34,calibratedLengthInches:34,status:'Approximate source length from reference chart; model used for bow, quiver and model-derived combat arrow artwork.'}};
 catalog['crossbow-bolt-1']={id:'crossbow-bolt-1',name:'1.0 Crossbow Bolt',category:'item',slot:'inventory',rules:{catalogWeaponId:'bolt-light',damageSM:'1d4+1',damageL:'1d4+1'},appearance:null,originalModelAsset:'assets/models/weapons/meshy-1/crossbow-bolt-1.glb',modelAsset:'assets/models/weapons/meshy-1/crossbow-bolt-1-128.glb',runtimeAsset:WEAPON_TEXTURE_REDUCTION['assets/models/weapons/meshy-1/crossbow-bolt-1.glb'],physical:{calibratedLengthInches:16,status:'Inspection asset only: high-poly source; projectile rendering not connected.'}};
 catalog['empty-quiver']={id:'empty-quiver',name:'Empty Quiver',category:'item',slot:'inventory',rules:{},appearance:null,modelAsset:assets.quiver.asset};
 catalog['elf-quiver']={id:'elf-quiver',name:'Elf Quiver — carved leather',category:'item',slot:'inventory',rules:{},appearance:null,modelAsset:'assets/models/equipment/elf-quiver/elf-quiver.glb'};
 catalog['orc-quiver']={id:'orc-quiver',name:'Orc Quiver — leather',category:'item',slot:'inventory',rules:{},appearance:null,modelAsset:'assets/models/equipment/orc-quiver/orc-quiver.glb'};
 for(const item of Object.values(catalog)){const a=item.appearance,r=WEAPON_TEXTURE_REDUCTION[a?.asset];if(item.name.startsWith('1.0 ')&&r){a.originalTextureAsset=a.asset;a.asset=r.asset;a.runtimeAsset={...a.runtimeAsset,bytes:r.bytes,sha256:r.sha256,textureResolution:128};}}
 for(const item of Object.values(catalog)){const path=item.appearance?.asset||item.modelAsset,r=EQUIPMENT_TEXTURE_REDUCTION[path];if(r){if(item.appearance){item.appearance.originalTextureAsset=path;item.appearance.asset=r.asset;item.appearance.runtimeAsset={...item.appearance.runtimeAsset,...r};}else{item.originalModelAsset=path;item.modelAsset=r.asset;item.runtimeAsset=r;}}}
 return upgradeEquipmentRepresentations(catalog);
}
export function catalogWeaponPreset(item){
 const a=item.appearance;
 return {...a,id:a.studioId,label:item.name,file:a.asset,assetSha256:a.runtimeAsset?.sha256,rotation:a.rotationDegrees,calibratedLengthInches:item.physical?.calibratedLengthInches};
}
