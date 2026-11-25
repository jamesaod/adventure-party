import {semanticRoleForBoneName} from './humanoid-rig.mjs';
import {kevinRole} from './kevin-animation-retarget.mjs';
export const REFERENCE_GRIP = {"right": {"position": [0.8089109659194946, 0.10349038988351822, -0.20914113521575928], "rotationColumns": [[-0.997473418712616, -0.07103130966424942, 0.0011156091932207346], [-0.07101935893297195, 0.9974400401115417, 0.008346810936927795], [-0.0017056851647794247, 0.008246546611189842, -0.9999646544456482]]}, "left": {"position": [0.8089109063148499, 0.10348701477050781, 0.20914407074451447], "rotationColumns": [[0.9974732995033264, 0.07103365659713745, 0.0011174462269991636], [-0.07102194428443909, 0.9974399209022522, -0.008336842060089111], [-0.0017067783046513796, 0.008236412890255451, 0.9999645948410034]]}, "supportSpacingMetres": 0.4238987283745917};
export const REFERENCE_WEAPONS=new Set(['spear-1','voulge-guisarme-1','axe-1','longbow-1','shortsword-1','longsword-1']);
// Source handProp transforms expressed in an anatomical palm basis. No runtime
// dependency on Kevin source assets; target coordinates follow its own bone units.
export function referenceWeaponFit(T,model,weapon,slot='main'){
 if(!model||!REFERENCE_WEAPONS.has(weapon?.id)||!['main','off'].includes(slot))return null;
 const side=slot==='off'||weapon.attachmentHand==='left'?'left':'right',bones=new Map();
 model.traverse(b=>{if(b.isBone){const role=kevinRole(b.name)||semanticRoleForBoneName(b.name);if(role&&!bones.has(role))bones.set(role,b)}});
 const hand=bones.get(side+'Hand'),fingers=['Index','Middle','Ring','Pinky'].map(f=>bones.get(side+f+'1'));
 if(!hand||fingers.some(b=>!b))return null;
 model.updateWorldMatrix(true,true);
 const points=fingers.map(b=>hand.worldToLocal(b.getWorldPosition(new T.Vector3()))),center=points.reduce((a,p)=>a.add(p),new T.Vector3()).multiplyScalar(.25);
 const y=points[0].clone().sub(points[3]).normalize(),x=center.clone().addScaledVector(y,-center.dot(y));
 if(x.lengthSq()<1e-10||center.lengthSq()<1e-10)return null;
 x.normalize();const z=new T.Vector3().crossVectors(x,y).normalize(),basis=new T.Matrix4().makeBasis(x,y,z),ref=REFERENCE_GRIP[side];
 const position=new T.Vector3(...ref.position).multiplyScalar(center.length()).applyMatrix4(basis);
 const columns=ref.rotationColumns.map(v=>new T.Vector3(...v)),rotationMatrix=basis.clone().multiply(new T.Matrix4().makeBasis(...columns));
 const e=new T.Euler().setFromRotationMatrix(rotationMatrix,'XYZ');
 return {rightHand:weapon.id,presetRevision:weapon.presetRevision,sizePercent:100,position:position.toArray(),rotation:[e.x,e.y,e.z].map(T.MathUtils.radToDeg),shaftRollDegrees:0,secondaryGripOffsetInches:[0,0,0]};
}
