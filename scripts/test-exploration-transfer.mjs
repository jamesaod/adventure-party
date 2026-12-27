import assert from 'node:assert/strict';
import {meadow,timberHome} from '../js/timber-home.mjs';
import {terrainForEncounter} from '../js/exploration-encounters.mjs';
import {transferRules} from './godotjs-battlefield/transfer-rules.mjs';
const {compile}=await import('data:text/javascript;base64,'+Buffer.from(transferRules()).toString('base64'));
for(const stories of [1,2,3]){
 const map=timberHome(meadow('test','Meadow'),{x:7,z:4},{x:9,z:6},'s','auto','terracotta',stories);
 const door=map.doors[0],origin={x:door.x,z:7};
 assert.equal(terrainForEncounter(map,origin,new Set()).scale,2);
 const field=open=>compile(terrainForEncounter(map,origin,new Set(open?[door.id]:[]),64,31.5,1));
 const closed=field(false),opened=field(true);
 assert.ok(!closed.blocked.includes('0,0'));
 assert.equal(closed.doors[0].open,false);
 assert.equal(opened.doors[0].open,true);
 assert.ok(closed.sight.length>opened.sight.length);
 assert.ok(closed.shots.length>opened.shots.length);
 assert.ok(['0,-1','1,-1'].some(k=>closed.edges.includes('0,0:'+k)&&!opened.edges.includes('0,0:'+k)&&!opened.blocked.includes(k)&&opened.domain[k]));
 console.log('PASS',stories,'storeys, closed and open door');
}
