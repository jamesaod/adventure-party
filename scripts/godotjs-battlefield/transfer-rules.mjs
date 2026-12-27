import {readCombatFixture,extractCombatFunction} from '../combat-test-source.mjs';
export function transferRules(){
 const source=readCombatFixture('js/adventure-party.js','utf8');
 const names='cross2 pointOnSegment segmentsIntersect pointInConvexPolygon architecturalHexCoreVertices architecturalWallLength architecturalWallPointAt wallOpeningCenterT wallOpeningPassesMode wallBlockingSubsegments wallSegmentCutsHexInterior rebuildArchitecturalBlockedHexes isArchitecturalBlockedHex architecturalWallBlocksWorldLine architecturalWallBlocksStep'.split(' ');
 return `export function compile(terrain){
 const architecturalWalls=terrain.walls,architecturalBlockedHexes=new Set(),HEX_W=64,HEX_H=42,HEX_ROW=31.5,ARCHITECTURAL_HEX_CORE_SCALE=terrain.scale===1?.36:.9,
 MAP_MIN_X=-24,MAP_MAX_X=24,MAP_MIN_Y=-20,MAP_MAX_Y=20,
 key=(x,y)=>x+','+y,worldPointForHex=(x,y)=>({x:64*(x+y/2),y:31.5*y});
 ${names.map(n=>extractCombatFunction(source,n)).join('\n')}
 rebuildArchitecturalBlockedHexes();
 const cells=[],blocked=[],edges=[],domain={};
 for(let y=MAP_MIN_Y;y<=MAP_MAX_Y;y++)for(let x=MAP_MIN_X;x<=MAP_MAX_X;x++){
  if(!terrain.walkableHex(x,y)||terrain.isRenderableHex&&!terrain.isRenderableHex(x,y))continue;
  cells.push([x,y]);domain[key(x,y)]=true;
  if(isArchitecturalBlockedHex(x,y))blocked.push(key(x,y));
 }
 for(const [x,y] of cells)for(const [dx,dy] of [[1,0],[1,-1],[0,-1],[-1,0],[-1,1],[0,1]]){
  const b={x:x+dx,y:y+dy};
  if(domain[key(b.x,b.y)]&&architecturalWallBlocksStep({x,y},b))edges.push(key(x,y)+':'+key(b.x,b.y));
 }
 const segments=mode=>architecturalWalls.flatMap(w=>wallBlockingSubsegments(w,mode).map(({a,b})=>[[a.x,a.y],[b.x,b.y]]));
 return {id:'exploration',radius:48,cells,blocked,edges,domain,depths:{},visibility_polygons:{},sight:segments('los'),shots:segments('projectile'),doors:terrain.doors};
}`;
}
