// Closed-door production encounter adapter. Browser rule functions remain the authority.
import fs from 'node:fs';
import vm from 'node:vm';
import crypto from 'node:crypto';
import assert from 'node:assert/strict';
import {terrainForEncounter} from '../js/exploration-encounters.mjs';
import {readCombatFixture,extractCombatFunction} from './combat-test-source.mjs';
const source=readCombatFixture('js/adventure-party.js','utf8');
const mapBytes=fs.readFileSync('data/exploration/old-tollhouse.json');
const map=JSON.parse(mapBytes), terrain=terrainForEncounter(map,{x:3,z:6},new Set(),64,31.5);
const names=['cross2','pointOnSegment','segmentsIntersect','pointInConvexPolygon','architecturalHexCoreVertices','architecturalWallLength','architecturalWallPointAt','wallOpeningPassesMode','wallBlockingSubsegments','wallSegmentCutsHexInterior','rebuildArchitecturalBlockedHexes','isArchitecturalBlockedHex','architecturalWallBlocksWorldLine','architecturalWallBlocksStep','architecturalWallWorldVertices','wallPolygonSegments','visibilityWorldBounds','visibilitySegments','cross2d','raySegmentIntersection','castVisibilityRay','wallTestVisibilityPolygonWorld','pointInSimplePolygon','observerVisibilityContext','isHexCenterInsideObserverLosCone','outdoorLosPair'];
const declarations=names.map(n=>extractCombatFunction(source,n)).join('\n');
const context=vm.createContext({architecturalWalls:terrain.walls,architecturalBlockedHexes:new Set(),HEX_W:64,HEX_H:42,HEX_ROW:31.5,ARCHITECTURAL_HEX_CORE_SCALE:.9,MAP_MIN_X:-20,MAP_MAX_X:19,MAP_MIN_Y:-16,MAP_MAX_Y:15,key:(x,y)=>`${x},${y}`,worldPointForHex:(x,y)=>({x:64*(x+y/2),y:31.5*y}),inside:(x,y)=>x>=-20&&x<=19&&y>=-16&&y<=15,game:{condition:'wall'},camera:{x:0,y:0},BATTLEFIELD_LOGICAL_WIDTH:4096,BATTLEFIELD_LOGICAL_HEIGHT:4096,battlefieldZoom:1,battlefieldRotation:0,battlefieldWorldViewport:()=>({left:-4096,right:4096,top:-4096,bottom:4096})});
vm.runInContext(declarations,context); context.rebuildArchitecturalBlockedHexes();
const cells=[],blocked=[],edges=[],polygons={},visibility={},projectiles={};
const dirs=[[1,0],[1,-1],[0,-1],[-1,0],[-1,1],[0,1]];
for(let y=-16;y<=15;y++)for(let x=-20;x<=19;x++)if(terrain.walkableHex(x,y)){cells.push([x,y]);if(context.isArchitecturalBlockedHex(x,y))blocked.push(`${x},${y}`);}
const legal=cells.filter(p=>!blocked.includes(p.join(','))),domain=new Set(cells.map(p=>p.join(',')));
for(const [x,y] of legal)for(const [dx,dy] of dirs){const b={x:x+dx,y:y+dy};if(domain.has(`${b.x},${b.y}`)&&context.architecturalWallBlocksStep({x,y},b))edges.push(`${x},${y}:${b.x},${b.y}`);}
for(const [x,y] of legal){
 const observer={x,y},id=`${x},${y}`,ctx=context.observerVisibilityContext(observer);
 assert(ctx&&ctx.polygon.length>=3);polygons[id]=ctx.polygon.map(p=>[p.x,p.y]);
 visibility[id]=legal.map(([qx,qy])=>context.isHexCenterInsideObserverLosCone(observer,qx,qy,ctx)?'1':'0').join('');
 projectiles[id]=legal.map(([qx,qy])=>context.architecturalWallBlocksWorldLine(context.worldPointForHex(x,y),context.worldPointForHex(qx,qy),'projectile')?'0':'1').join('');
}
assert(cells.length>100&&blocked.length>0&&edges.length>0);
assert(terrain.walls.some(w=>w.id==='door-3-7'));
const routes={};
for(const [x,y] of legal){const queue=[{x,y,cost:0}],seen=new Map([[`${x},${y}`,0]]);for(let cursor=0;cursor<queue.length;cursor++){const a=queue[cursor];if(a.cost>=9)continue;for(const [dx,dy] of dirs){const b={x:a.x+dx,y:a.y+dy},id=`${b.x},${b.y}`;if(!domain.has(id)||seen.has(id)||context.architecturalWallBlocksStep(a,b))continue;seen.set(id,a.cost+1);queue.push({...b,cost:a.cost+1});}}routes[`${x},${y}`]=Object.fromEntries(seen);}
const field={id:'old-tollhouse',name:'Old Tollhouse — closed doors',schema:1,source:'data/exploration/old-tollhouse.json',source_sha256:crypto.createHash('sha256').update(mapBytes).digest('hex'),rules_sha256:crypto.createHash('sha256').update(declarations).digest('hex'),radius:40,cells,domain:Object.fromEntries(cells.map(p=>[p.join(','),true])),blocked,edges,depths:{},walls:terrain.walls,spaces:terrain.spaces,visibility_polygons:polygons,anchors:{friendly:[0,0],hostile:[8,-9]},scope:'Static closed doors; no magical obscuration or illumination rules'};
fs.writeFileSync('native/godot/generated/old-tollhouse.json',JSON.stringify(field));
fs.writeFileSync('native/godot/generated/map-fixtures.json',JSON.stringify({legal,visibility,projectiles,routes}));
console.log(`MAP_EXPORT_PASS: ${cells.length} floor hexes, ${blocked.length} wall-cut hexes, ${edges.length} blocked steps, ${legal.length**2} reference sight/projectile pairs`);
