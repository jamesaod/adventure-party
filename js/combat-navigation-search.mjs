// Search bookkeeping is worker-owned; rule queries are answered by the authoritative game.
const key=n=>`${n.x},${n.y}`;
const poseKey=n=>`${n.x},${n.y},${n.facingHex}`;
function reconstruct(parents,end,pose,start){
 const path=[],seen=new Set();
 for(let n=end;n;n=parents.get(pose?poseKey(n):key(n))){
  const id=pose?poseKey(n):key(n);
  if(seen.has(id))throw new Error('Navigation parent cycle');
  seen.add(id);path.push(pose?{x:n.x,y:n.y,facingHex:n.facingHex}:{x:n.x,y:n.y});
  if(!pose&&n.x===start.x&&n.y===start.y)break;
 }
 return path.reverse();
}
function* closestHexSearch(spec){
 const first={x:spec.start.x,y:spec.start.y,steps:0},queue=[first],seen=new Set([key(first)]),parents=new Map();
 let best=first,bestDistance;
 for(let cursor=0;cursor<queue.length;cursor++){
  const node=queue[cursor];if(node.steps>=spec.maxSteps)continue;
  const answer=yield {candidate:spec.candidate,node,expand:true};if(bestDistance===undefined)bestDistance=answer.score;
  const edges=[...(answer.edges||[])].sort((a,b)=>a.distance-b.distance);
  for(const edge of edges){const next={x:edge.node.x,y:edge.node.y,steps:node.steps+1},id=key(next);if(seen.has(id))continue;
   seen.add(id);parents.set(id,node);queue.push(next);const distance=edge.distance;
   if(distance<bestDistance||(distance===bestDistance&&((best.steps===0&&next.steps>0)||(best.steps>0&&next.steps<best.steps)))){best=next;bestDistance=distance;}
  }
 }
 return {path:reconstruct(parents,best,false,first),node:best,value:null};
}
export function* searchNavigation(spec){
 if(spec.mode==='hexClosest')return yield* closestHexSearch(spec);
 const pose=spec.mode==='pose',closest=spec.mode==='closest',maxSteps=spec.maxSteps??Infinity;
 const first=pose?{...spec.start,steps:0}:{x:spec.start.x,y:spec.start.y,steps:0,cost:0,priority:0};
 const nodeKey=pose?poseKey:key,queue=[first],costs=new Map([[nodeKey(first),0]]),steps=new Map([[nodeKey(first),0]]),parents=new Map();
 let best=first,bestScore=Infinity,cursor=0,guard=0;
 while((pose?cursor<queue.length:queue.length)&&guard++<(pose?24000:closest?5000:6000)){
  let current;
  if(pose){let i=cursor;for(let j=cursor+1;j<queue.length;j++)if(queue[j].steps<queue[i].steps)i=j;
   [queue[cursor],queue[i]]=[queue[i],queue[cursor]];current=queue[cursor++];
  }else{queue.sort((a,b)=>(closest?0:a.priority-b.priority)||a.cost-b.cost||a.steps-b.steps);current=queue.shift();
   if(current.cost>(costs.get(nodeKey(current))??Infinity)+1e-9)continue;
  }
  const result=yield {candidate:spec.candidate,node:current,expand:current.steps<maxSteps};
  if(result.goal)return {path:reconstruct(parents,current,pose,first),node:current,value:result.goal,cost:current.cost};
  const score=result.score===undefined?undefined:result.score+(closest?current.cost:0);
  if(score!==undefined&&(score<bestScore-(closest?1e-9:0)||(closest&&Math.abs(score-bestScore)<=1e-9&&current.steps<best.steps))){best=current;bestScore=score;best=current;}
  if(current.steps>=maxSteps)continue;
  for(const edge of result.edges||[]){
   const next={...edge.node,steps:current.steps+edge.steps},id=nodeKey(next);
   if(next.steps>maxSteps)continue;
   if(pose){if((costs.get(id)??Infinity)<=next.steps)continue;costs.set(id,next.steps);}
   else{next.cost=current.cost+edge.cost;const known=costs.get(id),knownSteps=steps.get(id);
    if(known!==undefined&&(next.cost>known+1e-9||(Math.abs(next.cost-known)<=1e-9&&knownSteps!==undefined&&next.steps>=knownSteps)))continue;
    costs.set(id,next.cost);steps.set(id,next.steps);next.priority=next.cost+Math.max(0,Number(edge.heuristic)||0)*.01;
   }
   parents.set(id,current);queue.push(next);
  }
 }
 return pose||closest?{path:reconstruct(parents,best,pose,first),node:best,value:null,cost:best.cost}:null;
}
export function* planNavigation(spec){
 const candidates=[...spec.candidates].sort((a,b)=>{
  for(let i=0;i<a.rank.length;i++){const d=typeof a.rank[i]==='string'?a.rank[i].localeCompare(b.rank[i]):a.rank[i]-b.rank[i];if(d)return d;}return 0;
 });
 for(const candidate of candidates){
  const found=yield* searchNavigation({...spec,...candidate,candidate:candidate.index});
  if(spec.single||found?.path.length>1||candidate.reachable)return {candidate:candidate.index,nearest:candidates[0]?.index,found};
 }
 return {candidate:null,nearest:candidates[0]?.index,found:null};
}
