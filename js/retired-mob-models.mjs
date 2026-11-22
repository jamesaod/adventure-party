// Explicitly retired by the project owner; browser overrides must not revive these assets.
const models=new Set(["blond-scale-mail-woman", "male-orc", "orc-leader-male-uniformed", "orc-female-shaman", "orc-female-shaman-v2", "male-orc-blue"]);
const mobs=new Set(["orc-male-uniformed", "orc-archer", "orc-male-uniformed-blue"]);
export function isRetiredMob(mob){return !!mob&&(mobs.has(mob.id)||models.has(mob.modelId)||models.has(mob.draft?.model?.id));}
export function assertActiveMob(mob){if(isRetiredMob(mob))throw Error('This MOB uses a retired model and is no longer available.');return mob;}
