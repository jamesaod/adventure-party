import {snowDepthMetres} from './combat-snow-depth.mjs?v=shore-snow1';
// On-demand CPU results, not texture readback. Request only consumer coordinates;
// never serialize the full grain field or renderer-owned objects each frame.
export const treeSnowAmountFor=(progress,amount)=>Math.floor(Math.min(progress/4,amount)*400)/400;
export function captureSnowResults(snow,state={},request={}){
 const coordinate=p=>{if(!p||!Number.isFinite(p.x)||!Number.isFinite(p.y))throw Error('Snow query requires finite coordinates');return p;};
 const hexes=(request.hexes||[]).map(coordinate),points=(request.groundPoints||[]).map(coordinate);
 const progress=snow.coatProgress;
 return {revision:snow.surfaceRevision,coverage:{...snow.coatCoverage},progress,
  hasCoverage:snow.hasCoverage,hasDepth:snow.hasDepth,
  branchClock:state.branchClock?{seconds:state.branchClock.seconds,epoch:state.branchClock.epoch}:null,
  activeCount:state.activeCount||0,warmGrainCount:state.warmGrainCount||0,
  commandAck:state.commandJournal?{session:state.commandJournal.session,sequence:state.commandJournal.acknowledged}:null,
  hexes:hexes.map(({x,y})=>{const amount=snow.hexes.get(x+','+y)?.amount||0;return {x,y,amount,treeAmount:treeSnowAmountFor(progress,amount)};}),
  groundPoints:points.map(({x,y})=>{const coats=[...snow.sampleGround(x,y)];return {x,y,coats,depthMetres:snowDepthMetres(coats)};})
 };
}
