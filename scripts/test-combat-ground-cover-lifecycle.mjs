import assert from 'node:assert/strict';
import * as T from '../assets/vendor/three/three.module.min.js';
import {createGroundCover} from '../js/combat-ground-cover.mjs';
const load=T.TextureLoader.prototype.load,media=globalThis.matchMedia,enabled=globalThis.adventurePartyGroundCover;
T.TextureLoader.prototype.load=function(){return new T.Texture();};
globalThis.matchMedia=()=>({matches:false});
let draws=0,cover;
const snow={texture:new T.Texture(),footprintTexture:new T.Texture(),bounds:new T.Vector4()};
try{
 cover=createGroundCover({snow,texture:t=>t,paint:()=>draws++,flush(){},markBackdrop(){}});
 const view={width:256,height:256,matrix:[1,0,0,1,0,0],anchor:{x:128,y:128},zoom:1};
 const face={grass:true,grassUnit:128/3,grassSquash:1,snowEligible:1,points:[{x:20,y:20},{x:236,y:20},{x:236,y:236},{x:20,y:236}]};
 function frame(faces){draws=0;cover.begin(view);cover.collect(faces,{});cover.prepare();cover.drawUntil(128);cover.drawUntil(Infinity);return cover.diagnostics();}
 const initial=frame([face]);assert.ok(draws>0&&initial.instances>0);
 for(const faces of [[],[{...face,grass:false}],[{...face,snowEligible:0}]]){
  const empty=frame(faces);assert.equal(draws,0);assert.equal(empty.triangles,0);assert.equal(cover.active,false);
  const restored=frame([face]);assert.ok(draws>0);assert.equal(restored.instances,initial.instances);assert.equal(restored.triangles,initial.triangles);
 }
 cover.scene('indoor');frame([{...face,grass:false}]);assert.equal(draws,0);
 cover.scene('outdoor');assert.equal(frame([face]).instances,initial.instances);assert.ok(draws>0);
 globalThis.adventurePartyGroundCover=false;frame([face]);assert.equal(draws,0);
 globalThis.adventurePartyGroundCover=true;assert.equal(frame([face]).triangles,initial.triangles);assert.ok(draws>0);
 console.log('PASS grass to empty/indoor/ineligible frames, scene transitions, toggling and restored cached cover');
}finally{cover?.dispose();snow.texture.dispose();snow.footprintTexture.dispose();T.TextureLoader.prototype.load=load;if(media===undefined)delete globalThis.matchMedia;else globalThis.matchMedia=media;if(enabled===undefined)delete globalThis.adventurePartyGroundCover;else globalThis.adventurePartyGroundCover=enabled;}
