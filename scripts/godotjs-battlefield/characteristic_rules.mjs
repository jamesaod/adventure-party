import {strengthMods,dexterityAdjustments,constitutionAdjustments,charismaAdjustments,wisdomAdjustments} from './ability_rules.mjs';
import {MAGE_INTELLIGENCE_TABLE,clericWisdomBonusSlots,savingThrowsFromBands,WARRIOR_SAVING_THROW_BANDS,MAGE_SAVING_THROW_BANDS,PRIEST_SAVING_THROW_BANDS,ROGUE_SAVING_THROW_BANDS} from '../../js/mob-class-rules.mjs';
import {diceParts} from '../../js/workshop-hit-points.mjs';
import {equipmentSummary} from '../../js/mob-workshop-creature.mjs';
const keys={death:'savePoison',wand:'saveWand',poly:'savePetrification',breath:'saveBreath',spell:'saveSpell'};
const clamp=(n,a,b)=>Math.max(a,Math.min(b,n));
export function characteristicRules(input){
 const draft=structuredClone(input),r=draft.characteristicRules||{},mods=r.modifiers||{},warnings=[];
 const add=k=>Number.isFinite(mods[k])?mods[k]:0;
 for(const k of ['hp','thaco','move','xp','str','dex','con','int','wis','cha'])draft.stats[k]+=add(k);
 for(const k of ['str','dex','con','int','wis','cha'])draft.stats[k]=clamp(draft.stats[k],k==='int'?0:1,25);
 draft.stats.hp=Math.max(1,draft.stats.hp);draft.stats.move=Math.max(0,draft.stats.move);draft.stats.xp=Math.max(0,draft.stats.xp);
 const c=draft.creature.combat,p=diceParts(c.hitDice),character=draft.templateType==='character';
 let thaco=null,saves=null;
 if(character){
  const rows=(draft.classes||[]).map(row=>{
   const group=['fighter','paladin','ranger'].includes(row.id)?'warrior':['mage','illusionist'].includes(row.id)?'mage':['cleric','druid'].includes(row.id)?'priest':['thief','bard'].includes(row.id)?'rogue':null;
   if(!group)return null;
   const l=row.level,base=group==='warrior'?21-l:group==='mage'?20-Math.floor((l-1)/3):group==='priest'?20-2*Math.floor((l-1)/3):20-Math.floor((l-1)/2);
   return {thaco:base,saves:savingThrowsFromBands(l,{warrior:WARRIOR_SAVING_THROW_BANDS,mage:MAGE_SAVING_THROW_BANDS,priest:PRIEST_SAVING_THROW_BANDS,rogue:ROGUE_SAVING_THROW_BANDS}[group])};
  }).filter(Boolean);
  if(rows.length){thaco=Math.min(...rows.map(x=>x.thaco));saves=Object.fromEntries(Object.keys(keys).map(k=>[k,Math.min(...rows.map(x=>x.saves[k]))]));}
  else warnings.push('Add a class and level to calculate THAC0 and saves.');
 }else if(p){
  const half=c.lessThanOneHitDie||(p.count===1&&p.sides<8),attackHD=p.count+(p.bonus>=3?1:0);
  thaco=half||p.count===1&&p.bonus<0?20:21-2*Math.ceil(attackHD/2);
  let saveHD=p.count+Math.ceil(Math.max(0,p.bonus)/4);if(draft.stats.int===0)saveHD=Math.floor(saveHD/2);
  saves=savingThrowsFromBands(Math.max(1,saveHD),WARRIOR_SAVING_THROW_BANDS);
  if(['human','elf','half-elf','dwarf','gnome','halfling'].includes(draft.raceId)){thaco=null;warnings.push('Humanoid THAC0 retains its authored value; no class is assigned in MOB mode.');}
 }
 if(r.thacoSource!=='manual'&&thaco!=null)draft.stats.thaco=thaco+add('thaco');
 for(const [key,field] of Object.entries(keys))c[field]=clamp((r.savesSource!=='manual'&&saves?saves[key]:c[field])+add(field),1,20);
 c.magicResistance=clamp(c.magicResistance+add('magicResistance'),0,100);
 const exceptional=draft.stats.str===18?clamp(Number(r.exceptionalStrength)||0,0,100):0;
 const strength=strengthMods(draft.stats.str,exceptional),dex=dexterityAdjustments(draft.stats.dex);
 const armor=equipmentSummary(draft);
 const effectiveAC=(c.acMode==='manual'?draft.stats.ac:armor.finalAC+dex.defensive)+add('ac');
 // Conditional bonuses are reported separately, never baked into every base save.
 const wis=draft.stats.wis,mentalSave=wis<=1?-6:wis===2?-4:wis===3?-3:wis===4?-2:wis<=7?-1:wis<=14?0:Math.min(4,wis-14);
 const racialSave=['dwarf','gnome','halfling'].includes(draft.raceId)?Math.min(5,Math.floor(draft.stats.con/3.5)):0;
 const constitution=constitutionAdjustments(draft.stats.con);
 constitution.effectivePoisonSave=['dwarf','halfling'].includes(draft.raceId)?racialSave:constitution.poisonSave;
 const wisdom={...wisdomAdjustments(draft.stats.wis),bonusPriestSpells:clericWisdomBonusSlots(draft.stats.wis)};
 const intelligence={...MAGE_INTELLIGENCE_TABLE[Math.max(1,draft.stats.int)],languages:[0,0,1,1,1,1,1,1,1,2,2,2,3,3,4,4,5,6,7,8,9,10,11,12,15,20][draft.stats.int],illusionImmunityThrough:Math.max(0,draft.stats.int-18)};
 if(intelligence.maxSpellsPerLevel===Infinity)intelligence.maxSpellsPerLevel='all';
 return {wisdom,intelligence,constitution,charisma:charismaAdjustments(draft.stats.cha),draft,exceptional,strength,dex,effectiveAC,warnings,mentalSave,racialSave,thacoCalculated:r.thacoSource!=='manual'&&thaco!=null,savesCalculated:r.savesSource!=='manual'&&saves!=null};
}
