import fs from 'node:fs';
import {conformRockBanks} from './rock-bank-boundary.mjs';
import {routeAroundRocks} from './route-around-rocks.mjs';
import {createStreamField,traceStream} from './editor-stream-field.mjs';
import {createStreamShoreDistance} from './stream-shore-distance.mjs';
const [input,output]=process.argv.slice(2);
try {
 const request=JSON.parse(fs.readFileSync(input,'utf8').replace(/^\uFEFF/,''));
 const field=createStreamField({size:256,fit:true});
 const routed=routeAroundRocks(request.points,request.settings.width,request.obstacles||[]);
 field.configure(routed,request.settings);
 const contact=conformRockBanks(field,request.footprints||[]);
 const shore=createStreamShoreDistance();shore.configure(field);
 fs.writeFileSync(output+'.field',Buffer.from(field.data.buffer));
 fs.writeFileSync(output+'.shore',Buffer.from(shore.data.buffer));
 fs.writeFileSync(output+'.json',JSON.stringify({size:field.size,bounds:field.bounds,trace:traceStream(routed),routed,contact:{masked:contact.masked,filled:contact.filled},settings:field.settings}));
} catch(error) {fs.writeFileSync(output+'.json',JSON.stringify({error:error.message}));process.exitCode=1;}
