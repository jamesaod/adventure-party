export function usesDirectionalUnitSun(entity){
 return !!entity&&(['huge','gargantuan','gigantic'].includes(String(entity.sizeCategory).toLowerCase())||Number(entity.heightInches)>=144);
}
export function unitSunDirection(solar,rotation=0){const d=solar?.direction||{x:1,y:1,z:1},c=Math.cos(rotation),s=Math.sin(rotation);return [c*d.x-s*d.z,d.y,s*d.x+c*d.z];}
