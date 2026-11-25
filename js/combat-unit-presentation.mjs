// The small presentation payload can cross a worker boundary. Never clone an
// actor: identity owns corpse, footfall, equipment and arrow state today.
export function captureUnitPresentation(options){
 const {entity,requestMotionFrame,...data}=options;
 return {data:structuredClone(data),local:{entity,requestMotionFrame}};
}

// View matrices and camera anchors belong to the submitted frame.
export function captureCombatView(view){return structuredClone(view);}
