import assert from 'node:assert/strict';
import {usesDirectionalUnitSun,unitSunDirection} from '../js/combat-giant-sun.mjs';
assert(usesDirectionalUnitSun({sizeCategory:'medium',heightInches:192}));assert(usesDirectionalUnitSun({sizeCategory:'gargantuan'}));assert(!usesDirectionalUnitSun({sizeCategory:'medium',heightInches:72}));assert(!usesDirectionalUnitSun({sizeCategory:'large',heightInches:96}));assert(!usesDirectionalUnitSun(null));
const d=unitSunDirection({direction:{x:1,y:2,z:0}},Math.PI/2);assert(Math.abs(d[0])<1e-10);assert.equal(d[1],2);assert.equal(d[2],1);
console.log('PASS giant physical-height exception, ordinary-unit exclusion and sun direction under rotation');
