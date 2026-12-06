// Keep provenance separate from the user-facing source grouping.
export function isTailoredAnimation(clip){return clip.tailoredLibrary===true;}
export const ATTACK_TYPES=[['one-hand','One-handed'],['two-hand','Two-handed'],['dual','Dual wield'],['polearm','Polearm / spear'],['shield','Shield'],['punch','Punch / unarmed'],['kick','Kick'],['bow','Bow'],['crossbow','Crossbow / firearm'],['throw','Throwing'],['spell','Spellcasting'],['other','Other / unspecified']];
export function animationSex(clip){const value=clip.sex||clip.sourceVariant;return value==='M'||value==='F'?value:'unspecified';}
export function animationAttackType(clip){
 if(ATTACK_TYPES.some(([id])=>id===clip.attackType))return clip.attackType;
 const n=String(clip.sourceAnimation||clip.name||'').toLowerCase();
 if(/crossbow|rifle|pistol|direct.fire/.test(n))return 'crossbow';
 if(/bow|archer/.test(n))return 'bow';
 if(/polearm|spear|bayonet|halberd/.test(n))return 'polearm';
 if(/shield/.test(n))return 'shield';
 if(/dual|attackdw|idledw|parrydw|enterdw|exitdw/.test(n))return 'dual';
 if(/2h|two[ _-]?hand|great[ _-]?sword/.test(n))return 'two-hand';
 if(/1h|one[ _-]?hand/.test(n))return 'one-hand';
 if(/kick/.test(n))return 'kick';
 if(/punch|boxing|unarmed/.test(n))return 'punch';
 if(/throw|toss|boomerang|sling/.test(n))return 'throw';
 if(/cast|spell|magic/.test(n))return 'spell';
 return 'other';
}
export const ANIMATION_CATEGORIES=[['idle','Idle & stances'],['movement','Movement'],['melee','Melee attacks'],['ranged','Ranged attacks'],['throwing','Throwing'],['casting','Spellcasting'],['defense','Defense & blocking'],['reaction','Hit reactions'],['death','Deaths'],['handling','Weapon handling'],['pose','Hand & weapon poses'],['other','Other']];
export function animationCategory(clip){
 if(ANIMATION_CATEGORIES.some(([id])=>id===clip.category))return clip.category;
 const name=String(clip.name||'').replace(/([a-z])([A-Z])/g,'$1 $2').toLowerCase();
 if(/hands? closed|object grip|weapon hold|masked|t[ _-]?pose|bind[ _-]?rest/.test(name))return 'pose';
 if(/death|dying|\bdie\b/.test(name))return 'death';
 if(/damage|hit|hurt|stagger|knock|stun|reaction/.test(name))return 'reaction';
 if(/sheathe|unsheathe|equip|weapon.*(draw|holster)|spear change/.test(name))return 'handling';
 if(/casting|cast|spell|magic|channel/.test(name))return 'casting';
 if(/throw|toss|boomerang/.test(name))return 'throwing';
 if(/block|parry|dodge|evade|defend/.test(name))return 'defense';
 if(/idle|stance|ready/.test(name))return 'idle';
 if(/attack|swing|slash|thrust|stab|bash|punch|kick|combo/.test(name))return /bow|crossbow|shoot|fire|sling/.test(name)?'ranged':'melee';
 if(/shoot|archer|bow|crossbow|sling/.test(name))return 'ranged';
 if(/walk|run|sprint|strafe|jump|fall|land|swim|crawl|climb|locomotion|move|turn|roll/.test(name))return 'movement';
 return 'other';
}
export function filterAnimationClips(clips,{category='',query='',sex='',attackType=''}={}){const terms=query.toLowerCase().trim().split(/\s+/).filter(Boolean);return clips.filter(c=>(!sex||animationSex(c)===sex)&&(!attackType||animationAttackType(c)===attackType)&&(!category||animationCategory(c)===category)&&terms.every(term=>String(c.name||'').toLowerCase().includes(term)));}
export function createAnimationBrowser({category,search,select,count,list,getClips,getSelected,onChoose}){
 const sex=document.getElementById('animationSex'),attack=document.getElementById('animationAttackType');attack.replaceChildren(new Option('All attack types',''),...ATTACK_TYPES.map(([id,label])=>new Option(label,id)));
 const source=document.getElementById('animationSource'),sort=document.getElementById('animationSort');let visible=[];
 function render(){sort.disabled=source.value==='tailored';if(sort.disabled)sort.value='name';const clips=getClips().filter(c=>(!sex.value||animationSex(c)===sex.value)&&(!source.value||(source.value==='loaded'?c.loaded:c.sourceGroup===source.value))),selected=getSelected(),counts=new Map();for(const c of clips){const id=animationCategory(c);counts.set(id,(counts.get(id)||0)+1);}const previous=category.value;category.replaceChildren(new Option(`All categories (${clips.length})`,''),...ANIMATION_CATEGORIES.filter(([id])=>counts.has(id)).map(([id,label])=>new Option(`${label} (${counts.get(id)})`,id)));category.value=counts.has(previous)?previous:'';
 const matches=filterAnimationClips(clips,{category:category.value,query:search.value,attackType:attack.value}).sort((a,b)=>sort.value==='duration'?(Number(a.duration)||0)-(Number(b.duration)||0):a.name.localeCompare(b.name,undefined,{numeric:true}));visible=matches;const nameCounts=new Map();for(const c of matches)nameCounts.set(c.name,(nameCounts.get(c.name)||0)+1);const labelFor=c=>c.name+(nameCounts.get(c.name)>1?' · '+(c.sourceAnimation||c.libraryEntry?.name||c.id):'');select.replaceChildren(new Option(matches.length?'Choose animation…':'No matching animations',''),...matches.map(c=>new Option(labelFor(c)+' · '+(Number.isFinite(c.duration)?c.duration.toFixed(2)+' s':'preview to load'),c.id)));select.value=matches.some(c=>c.id===selected)?selected:'';select.disabled=!matches.length;count.textContent=`${matches.length} of ${clips.length} animations`+(selected&&!matches.some(c=>c.id===selected)?' · current selection is outside this filter':'');list.replaceChildren();
 if(!matches.length){const note=document.createElement('small');note.textContent=clips.length?'No matching animations. Try another category or search.':'Load a model or import animations to begin.';list.append(note);}
 for(const c of matches){const b=document.createElement('button');b.type='button';b.className='clip'+(selected===c.id?' selected':'');b.textContent=labelFor(c)+' · '+(Number.isFinite(c.duration)?c.duration.toFixed(2)+' s':'preview to load');b.draggable=!!c.loaded;b.setAttribute('aria-pressed',String(selected===c.id));b.onclick=()=>onChoose(c.id);b.ondragstart=e=>{e.dataTransfer.setData('application/x-workshop-clip',c.id);e.dataTransfer.effectAllowed='copy';};list.append(b);}}
 sex.onchange=attack.onchange=source.onchange=sort.onchange=render;const advance=direction=>{if(!visible.length)return;const index=visible.findIndex(c=>c.id===getSelected());onChoose(visible[(index+direction+visible.length)%visible.length].id);};document.getElementById('previousAnimation').onclick=()=>advance(-1);document.getElementById('nextAnimation').onclick=()=>advance(1);category.onchange=render;search.oninput=render;select.onchange=()=>{if(select.value)onChoose(select.value)};return {render,syncDisabled:()=>{select.disabled=select.options.length<2;sort.disabled=source.value==='tailored';}};
}



// Movement is independent of weapon family: a shield run must match both filters.
export const MOVEMENT_TYPES=[['idle','Idle / stances'],['movement','All movement'],['walk','Walking'],['jog','Jogging'],['run','Running'],['sprint','Sprinting']];
export function animationMovementType(clip){
 const n=[clip.displayName,clip.label,clip.name,clip.sourceAnimation].filter(Boolean).join(' ').replace(/([a-z])([A-Z])/g,'$1 $2').toLowerCase();
 for(const [id,pattern] of [['sprint',/\bsprint(?:ing)?(?=\b|[0-9_])/],['jog',/\bjog(?:ging)?(?=\b|[0-9_])/],['run',/\brun(?:ning)?(?=\b|[0-9_])/],['walk',/\bwalk(?:ing)?(?=\b|[0-9_])/]])if(pattern.test(n))return id;
 if(/\b(?:idle|stance)(?=\b|[0-9_])/.test(n))return 'idle';
 return '';
}
export function animationLibraryMetadata(clip){
 const movementType=animationMovementType(clip);
 let attackType=animationAttackType({...clip,name:clip.name||clip.label});
 if(movementType){
  const named=animationAttackType({name:[clip.displayName,clip.label,clip.name].filter(Boolean).join(' ').replace(/\bpole\b/gi,'polearm')});
  if(named!=='other'&&(attackType==='other'||named==='shield'||attackType==='polearm'))attackType=named;
 }
 return {sex:animationSex(clip),attackType,movementType};
}
