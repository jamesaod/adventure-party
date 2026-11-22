import assert from 'node:assert/strict';
import {sealWorkshopTemplate} from '../js/immutable-workshop-template.mjs';
import {appearanceRecipeForMob,appearanceCacheKey} from '../js/mob-appearance.mjs';
const template=sealWorkshopTemplate({id:'test',draft:{clips:[{data:{values:[1,2,3]}}]}});
assert.throws(()=>template.draft.clips[0].data.values.push(4),TypeError);
const unit={id:'a',type:'orc',inventory:[]},recipe=appearanceRecipeForMob(unit,{renderSettings:{workshopUnit:template,equipment:{rightHand:'axe'}}});assert.equal(recipe.renderSettings.workshopUnit,template);
const other=appearanceRecipeForMob({...unit,id:'b',name:'Other'},{renderSettings:{workshopUnit:template,equipment:{rightHand:'axe'}}});assert.equal(appearanceCacheKey(recipe),appearanceCacheKey(other));other.renderSettings.equipment.rightHand='sword';assert.notEqual(appearanceCacheKey(recipe),appearanceCacheKey(other));
const replacement=sealWorkshopTemplate({id:'test',draft:{clips:[{data:{values:[1,2,4]}}]}});assert.notEqual(appearanceCacheKey(recipe),appearanceCacheKey({...recipe,renderSettings:{...recipe.renderSettings,workshopUnit:replacement}}));
console.log('PASS immutable shared animation payload, individual identity reuse, equipment and replacement invalidation');

// Sealed payloads must never be traversed again just to obtain an appearance key.
let reads=0;const instrumented=sealWorkshopTemplate({id:'large',draft:{get clips(){reads++;return [];}}});
const instrumentedRecipe=appearanceRecipeForMob(unit,{renderSettings:{workshopUnit:instrumented}});
reads=0;const stableKey=appearanceCacheKey(instrumentedRecipe);appearanceCacheKey(instrumentedRecipe);
assert.equal(reads,0,'no animation payload reads during key creation');
sealWorkshopTemplate(instrumented);assert.equal(appearanceCacheKey(instrumentedRecipe),stableKey,'resealing retains identity');
assert.notEqual(appearanceCacheKey({...instrumentedRecipe,renderSettings:{workshopUnit:sealWorkshopTemplate({id:'large',draft:{clips:[]}})}}),stableKey,'replacement object always invalidates even under the same published ID');
console.log('PASS constant-time sealed-template identity and replacement invalidation');
