import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import vm from 'node:vm';
import {createAssetCache} from '../js/combat-asset-cache.mjs';
const source=readFileSync(new URL('../js/combat-runtime.js',import.meta.url),'utf8');
const body=source.slice(source.indexOf('async function startCombatSession('),source.indexOf('// Combat Test and Previewer'));
function fixture(){
 let release,starts=0;const disposed=[],selections=[],cache=createAssetCache();
 const c={combatSessionGeneration:0,prepareCombatSession:()=>++starts===1?new Promise(r=>release=r):Promise.resolve(),combatTreeCollision:{},combatTreeAssets:{select(key){selections.push(key);return cache.select(key,async()=>({key,activate(){},dispose(){disposed.push(key);}}));}},combatFirTreesLoading:null,combatFirTrees:null,newGame(){c.game={};},combatGpu:{},initializeFirMovementObstacles(){},prepareCombatBoulders:async()=>{},initializeCombatBoulders(){},fitBattleCanvas(){},setTimeout,clearTimeout,document:{addEventListener(){},removeEventListener(){}},waitForCombatUnitRenders:async()=>{},allUnits:()=>[],presentCombatFrame:async()=>{},canvas:{dataset:{}},combatSceneContext:null};
 vm.createContext(c);vm.runInContext(body,c);return {c,disposed,selections,release:()=>release()};
}
const scenario=family=>({source:'combat-test',condition:'grass',treeFamilyIds:[family]});
{
 const f=fixture(),old=f.c.startCombatSession(scenario('old'));
 const latest=await f.c.startCombatSession(scenario('new'));f.release();
 assert.equal(await old,false);assert.equal(f.c.game,latest);assert.deepEqual(f.selections,['new'],'Obsolete startup must not select or replace shared assets');assert.deepEqual(f.disposed,[],'New battle assets remain alive');assert.equal(f.c.combatFirTrees.key,'new');
}
{
 const f=fixture();let current=true;const pending=f.c.startCombatSession(scenario('cancelled'),{isCurrent:()=>current});current=false;f.release();assert.equal(await pending,false);assert.deepEqual(f.selections,[],'Cancelled startup never acquires shared assets');
}
console.log('PASS obsolete/cancelled startup cannot replace shared tree assets or dispose a newer battle');
