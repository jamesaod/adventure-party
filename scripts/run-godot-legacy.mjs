// Local-only launcher. Tool binaries and generated import caches are not committed.
import fs from 'node:fs';
import path from 'node:path';
import {fileURLToPath} from 'node:url';
import {spawnSync} from 'node:child_process';
const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'..');
const config=path.join(root,'.local/godot-legacy.json');
const executable=process.env.GODOT_EXECUTABLE||(fs.existsSync(config)?JSON.parse(fs.readFileSync(config)).executable:null);
if(!executable)throw Error('Set GODOT_EXECUTABLE to the Godot 4.7.2 console executable, or configure .local/godot-legacy.json.');
function run(program,args,options={}){const result=spawnSync(program,args,{cwd:root,encoding:'utf8',windowsHide:true,timeout:180000,maxBuffer:8*1024*1024,...options});if(result.error)throw result.error;if(result.status!==0)throw Error(`${program} exited ${result.status}\n${result.stderr}\n${result.stdout}`);return result;}
const version=run(executable,['--version']).stdout.trim();
if(!version.startsWith('4.7.2.stable.'))throw Error('Expected pinned Godot 4.7.2, got '+version);
const mode=process.argv[2]||'play';if(!['play','editor','test','test-gpu','test-flow','test-flow-gpu'].includes(mode))throw Error('Use play, editor, test, test-gpu, test-flow or test-flow-gpu');
process.stdout.write(run(process.execPath,['scripts/build-godot-slice.mjs',root]).stdout);
process.stdout.write(run(process.execPath,['scripts/build-godot-flail-chain.mjs']).stdout);
process.stdout.write(run(process.execPath,['scripts/build-godot-movement-fixtures.mjs']).stdout);
process.stdout.write(run(process.execPath,['scripts/build-godot-walk-fixtures.mjs']).stdout);
process.stdout.write(run(process.execPath,['scripts/build-godot-trail-fixtures.mjs']).stdout);
process.stdout.write(run(process.execPath,['scripts/build-godot-corpse-fixtures.mjs']).stdout);
process.stdout.write(run(process.execPath,['scripts/build-godot-audio.mjs']).stdout);
process.stdout.write(run(process.execPath,['scripts/build-godot-attack-fixtures.mjs']).stdout);
process.stdout.write(run(process.execPath,['scripts/build-godot-timing-fixtures.mjs']).stdout);
process.stdout.write(run(process.execPath,['scripts/build-godot-budget-fixtures.mjs']).stdout);
process.stdout.write(run(process.execPath,['scripts/test-godot-weapon-switch.mjs']).stdout);
process.stdout.write(run(process.execPath,['scripts/build-godot-projectile-fixtures.mjs']).stdout);
process.stdout.write(run(process.execPath,['scripts/build-godot-projectile-asset.mjs']).stdout);
process.stdout.write(run(process.execPath,['scripts/build-godot-map.mjs']).stdout);
process.stdout.write(run(process.execPath,['scripts/build-godot-outdoor.mjs']).stdout);
process.stdout.write(run(process.execPath,['scripts/build-godot-snow.mjs']).stdout);
process.stdout.write(run(process.execPath,['scripts/build-godot-snow-surface.mjs']).stdout);
process.stdout.write(run(executable,['--headless','--path','native/godot','--script','res://build_snow_surface.gd']).stdout);
const project=path.join(root,'native/godot');
const imported=run(executable,['--headless','--path',project,'--editor','--import']);
if(/SCRIPT ERROR|Parse Error|ERROR:/.test(imported.stdout+imported.stderr))throw Error(imported.stdout+imported.stderr);
if(mode.startsWith('test')){
 for(const [script,marker] of [['treegen_seasons_test.gd','TREEGEN_SEASONS_PASS:'],['tree_shadow_zoom_test.gd','TREE_SHADOW_ZOOM_PASS:'],['treegen_leaf_test.gd','TREEGEN_LEAF_PASS:'],['daylight_test.gd','DAYLIGHT_GATE_PASS:'],['shadow_render_test.gd','SHADOW_GATE_PASS:'],['presentation_test.gd','PRESENTATION_GATE_PASS'],['corpse_placement_test.gd','CORPSE_PLACEMENT_GATE_PASS'],['tree_seasons_test.gd','TREE_SEASONS_GATE_PASS'],['arrow_trail_test.gd','ARROW_TRAIL_GATE_PASS'],['production_map_test.gd','PRODUCTION_MAP_GATE_PASS:'],['production_map_view_test.gd','PRODUCTION_MAP_VIEW_GATE_PASS:'],['outdoor_test.gd','OUTDOOR_GATE_PASS:'],['water_effects_test.gd','WATER_EFFECTS_GATE_PASS:'],['water_mask_test.gd','WATER_MASK_GATE_PASS:'],['tree_material_test.gd','TREE_MATERIAL_GATE_PASS:'],['rotation_test.gd','ROTATION_GATE_PASS:'],['grass_contact_test.gd','GRASS_CONTACT_GATE_PASS:'],['scale_grid_test.gd','SCALE_GRID_GATE_PASS:'],['combat_stats_test.gd','STATS_GATE_PASS:'],['combat_timing_test.gd','TIMING_GATE_PASS:'],['projectile_timing_test.gd','PROJECTILE_TIMING_GATE_PASS:'],['projectile_environment_test.gd','PROJECTILE_ENVIRONMENT_GATE_PASS:'],['projectile_hits_test.gd','PROJECTILE_HITS_GATE_PASS:'],['quick_timing_test.gd','QUICK_TIMING_GATE_PASS:'],['movement_commit_test.gd','MOVEMENT_COMMIT_GATE_PASS:'],['leaving_reach_test.gd','LEAVING_REACH_GATE_PASS:'],['guard_test.gd','GUARD_GATE_PASS:'],['attack_budget_test.gd','ATTACK_BUDGET_GATE_PASS:'],['weapon_switch_test.gd','WEAPON_SWITCH_GATE_PASS:'],['walk_audio_test.gd','WALK_AUDIO_GATE_PASS:']]){
  const args=['--path',project,'--quit-after','1200','--script','res://'+script];
  if(!mode.endsWith('-gpu')||script==='production_map_test.gd')args.unshift('--headless');
  const check=run(executable,args);process.stdout.write(check.stdout);process.stderr.write(check.stderr);
  if(!check.stdout.includes(marker)||/SCRIPT ERROR|ERROR:/.test(check.stdout+check.stderr))throw Error('Native production-map gate failed: '+script);
 }

 const args=['--path',project,'--quit-after',mode.startsWith('test-flow')?'6000':'1200'];
 if(!mode.endsWith('-gpu'))args.unshift('--headless');else args.push('--rendering-method','mobile');
 args.push('--',mode.startsWith('test-flow')?'--flow-test':'--self-test');
 const result=run(executable,args);
 process.stdout.write(result.stdout);process.stderr.write(result.stderr);
 if(mode.startsWith('test-flow'))for(const marker of ['PHYSICAL_RULES_GATE_PASS:','MELEE_COMMAND_GATE_PASS:','MELEE_VIEW_GATE_PASS:','RANGED_GATE_PASS:','RANGED_VIEW_GATE_PASS:','AI_POLICY_GATE_PASS:','AI_UI_GATE_PASS:'])if(!result.stdout.includes(marker))throw Error('Missing native verification: '+marker);
 if(!result.stdout.includes(mode.startsWith('test-flow')?'FLOW_GATE_PASS ':'IMPORT_GATE_PASS ')||/SCRIPT ERROR|ERROR:/.test(result.stdout+result.stderr))throw Error('Godot import gate failed');
}else{
 const args=['--path',project];if(mode==='editor')args.push('--editor');
 const result=spawnSync(executable,args,{cwd:root,stdio:'inherit',windowsHide:true});
 if(result.error)throw result.error;process.exitCode=result.status??1;
}


