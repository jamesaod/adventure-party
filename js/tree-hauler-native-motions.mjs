// Use already-bound Workshop actions when the full native interaction set exists.
export function bindNativeTreeHaulerActions(draft,actions){
 const names={Push_Enter:'Push_Enter',Push_Exit:'Push_Exit',PickUp_Kneeling:'PickUp_Kneeling',Boulder_Throw:'Goalie Throw'};
 const sources=Object.entries(names).map(([target,name])=>[target,draft.clips.find(c=>c.name===name)]);
 if(sources.some(([,clip])=>!clip||!actions.has(clip.id)))return null;
 const durations={};
 for(const [target,clip]of sources){actions.set(target,actions.get(clip.id));durations[target]=clip.duration;}
 return durations;
}
