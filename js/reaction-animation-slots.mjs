// Shared authoring/export contract. Defaults are optional on non-biped rigs.
export const REACTION_DEFINITIONS=[
 ['hit','Hit reactions','melee',['CombatDamage01','CombatDamage02']],
 ['hit-bow','Bow hit reactions','archer',['BowDamage01','BowDamage02']],
 ['hit-cast','Casting hit reactions','spellcasting',['CastingDamage01','CastingDamage02']],
 ['dodge','Dodge','melee',['Dodge01']],
 ...[['shield','Shield','BlockShield01'],['parry-left','One-handed left','Parry1H01_L'],['parry-right','One-handed right','Parry1H01_R'],['parry-dual','Dual wield','ParryDW01'],['parry-two','Two-handed','Parry2H01'],['parry-pole','Polearm','ParryPolearm01']].flatMap(([id,label,name])=>[[id+'-hold',label+' hold','melee',[name+' - Loop']],[id+'-impact',label+' impact','melee',[name+' - Hit']]])
];
export const REACTION_SLOTS=REACTION_DEFINITIONS.map(([id,label])=>[id,label]);
export const isReactionSlot=id=>REACTION_SLOTS.some(([key])=>key===id);
