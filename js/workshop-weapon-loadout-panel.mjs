import {creatureIssues} from './mob-workshop-creature.mjs';
import {ITEM_CATALOG} from './item-catalog.mjs';
import {loadoutItems,normalizeWeaponLoadouts,sampleWeaponLoadout} from './workshop-weapon-loadouts.mjs';
export function createWeaponLoadoutPanel({getDraft,changed}){
 const host=document.getElementById('weaponLoadoutTable'),status=document.getElementById('weaponLoadoutStatus'),enabled=document.getElementById('weaponLoadoutsEnabled');
 const table=()=>getDraft().weaponLoadouts??={enabled:false,options:[]};
 function feedback(){const t=table(),total=t.options.reduce((n,r)=>n+r.weight,0);try{normalizeWeaponLoadouts(t,{complete:true});if(t.enabled){const errors=creatureIssues(getDraft()).errors;if(errors.length)throw Error(errors.join(' ')+(errors.some(e=>e.includes('Multiple items occupy'))?' Each loadout is combined with fixed inventory; check items already assigned to Main hand or Off hand there.':''));}status.textContent=t.enabled?`Total: ${total}% · One loadout per generated MOB, added to fixed inventory.`:`Disabled · Fixed inventory is used. Table total: ${total}%.`;status.className='';}catch(e){status.textContent=`Total: ${total}% · ${e.message}`;status.className='error';}changed();}
 function field(label,control){const l=document.createElement('label');l.textContent=label;l.append(control);return l;}
 function number(value,min,max,step,change){const el=document.createElement('input');Object.assign(el,{type:'number',min,max,step,value});el.onchange=()=>{const v=Number(el.value);if(!Number.isFinite(v)||v<min||v>max||(step===1&&!Number.isInteger(v))){el.value=value;return;}value=v;change(v);feedback();};return el;}
 function button(text,click){const b=document.createElement('button');b.type='button';b.textContent=text;b.onclick=click;return b;}
 function render(){const t=table();enabled.checked=t.enabled;host.replaceChildren();host.hidden=!t.enabled;
 t.options.forEach((row,index)=>{
  const card=document.createElement('section');card.className='slot loadout-option';
  const heading=document.createElement('div');heading.className='row';
  const name=document.createElement('input');name.value=row.label;name.maxLength=100;name.onchange=()=>{row.label=name.value;feedback();};
  heading.append(field('Loadout name',name),field('Chance (%)',number(row.weight,0,100,.1,v=>row.weight=v)),button('Remove loadout',()=>{t.options.splice(index,1);render();feedback();}));card.append(heading);
  if(!row.items.length){const note=document.createElement('p');note.textContent='No additional weapons — this outcome uses only the always-carried inventory.';card.append(note);}
  const scroll=document.createElement('div');scroll.className='loadout-items-scroll';const grid=document.createElement('table');grid.className='loadout-items-table';grid.setAttribute('aria-label',row.label+' items');const head=grid.createTHead().insertRow();for(const title of ['Item','Quantity','Starts in','']){const th=document.createElement('th');th.scope='col';th.textContent=title;head.append(th);}const body=grid.createTBody();if(row.items.length){scroll.append(grid);card.append(scroll);}
  row.items.forEach((item,i)=>{const line=body.insertRow();
   const select=document.createElement('select');select.append(...loadoutItems().map(i=>new Option(i.name,i.id)));select.value=item.id;select.onchange=()=>{item.id=select.value;feedback();};
   const location=document.createElement('select');location.append(...[['main-hand','Main hand'],['off-hand','Off hand'],['back','On Back'],['inventory','In Inventory']].map(([id,label])=>new Option(label,id)));location.value=item.location;location.onchange=()=>{item.location=location.value;feedback();};
   const qty=number(item.quantity,1,9999,1,v=>item.quantity=v);select.setAttribute('aria-label','Item '+(i+1));qty.setAttribute('aria-label','Quantity for item '+(i+1));location.setAttribute('aria-label','Starts in for item '+(i+1));for(const control of [select,qty,location,button('Remove item',()=>{row.items.splice(i,1);render();feedback();})])line.insertCell().append(control);
  });
  card.append(button('Add item to loadout',()=>{row.items.push({id:loadoutItems()[0].id,quantity:1,location:'back'});render();feedback();}));host.append(card);
 });
 const add=button('Add possible loadout',()=>{t.options.push({label:'Loadout '+(t.options.length+1),weight:Math.max(0,100-t.options.reduce((s,r)=>s+r.weight,0)),items:[]});render();feedback();});add.disabled=t.options.length>=100;host.append(add);
 }
 enabled.onchange=()=>{table().enabled=enabled.checked;render();feedback();};
 document.getElementById('sampleWeaponLoadout').onclick=()=>{try{const result=sampleWeaponLoadout(getDraft());document.getElementById('weaponLoadoutSample').textContent=(result.label||'Fixed inventory')+': '+(result.inventory.map(i=>`${ITEM_CATALOG[i.id].name} ×${i.quantity} (${i.location})`).join(', ')||'No items');}catch(e){document.getElementById('weaponLoadoutSample').textContent=e.message;}};
 return {render(){render();feedback();}};
}

