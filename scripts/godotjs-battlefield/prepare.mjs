import fs from 'node:fs';
import {developmentRoot,developmentProject,verifyToolchain,developmentEngine} from './development.mjs';
const development=process.argv.includes('--development');
if(development)verifyToolchain();
import {buildShelterSource} from './build-shelter-source.mjs';
buildShelterSource();
import {createHash} from 'node:crypto';
import {optimizeColdKernel} from './optimize-cold.mjs';
import path from 'node:path';
import {fileURLToPath} from 'node:url';
import {spawnSync} from 'node:child_process';
const here=path.dirname(fileURLToPath(import.meta.url));
const repo=path.resolve(here,'../..');
await import('../build-workshop-lighting.mjs');
await (await import('../build-native-turn-layers.mjs')).buildTurnLayers();
const source=path.join(repo,'native/godot');
const target=development?developmentProject:'C:/Users/james/Tools/GodotJS-evaluation/battlefield';
if(path.resolve(source)===path.resolve(target)||target.toLowerCase().includes('onedrive'))throw Error('Invalid isolated target');
// Preserve the current engine cache and normalize only unsupported 4.7 import keys.
// Otherwise preparation restores those keys and 4.6 reimports every model forever.
fs.cpSync(source,target,{recursive:true,preserveTimestamps:true,filter:p=>{
 const relative=path.relative(source,p);
 if(relative.split(path.sep).includes('.godot'))return false;
 if(p.endsWith('.import')){
  const text=fs.readFileSync(p,'utf8').replace(/^(?:mesh_library\/use_node_names_as_mesh_names|array_mesh\/deduplicate_surfaces|gltf\/texture_map_mode)=.*\r?\n/gm,'');
  const destination=path.join(target,relative);
  // Preserve engine-added import keys when the authored settings still match.
  if(development && fs.existsSync(destination)){
   const existing=fs.readFileSync(destination,'utf8').replace(/^(?:mesh_library\/use_node_names_as_mesh_names|array_mesh\/deduplicate_surfaces|gltf\/texture_map_mode)=.*\r?\n/gm,'');
   if(existing.replace(/\r\n/g,'\n')===text.replace(/\r\n/g,'\n'))return false;
  }
  if(!fs.existsSync(destination)||fs.readFileSync(destination,'utf8')!==text){fs.mkdirSync(path.dirname(destination),{recursive:true});fs.writeFileSync(destination,text);}
  return false;
 }
 return true;
}});
fs.copyFileSync(path.join(repo,'assets/textures/ui/workshop-blue-paper-v1.png'),path.join(target,'workshop-blue-paper-v1.png.bin'));
import {prepareExploration} from './prepare-exploration.mjs';
prepareExploration(repo,target);
fs.writeFileSync(path.join(target,'workshop_runtime.json'),JSON.stringify({repo,node:'C:/Users/james/Tools/GodotJS-evaluation/templates/node/node-v24.23.0-win-x64/node.exe'}));
fs.rmSync(path.join(target,'snow_manual_field.gd'),{force:true}); // Superseded override, never an authored asset.
fs.copyFileSync(path.join(source,'snow_kernel.gd'),path.join(target,'snow_kernel_reference.gd'));
let s=fs.readFileSync(path.join(target,'project.godot'),'utf8');
s=s.replace(/config\/name="[^"]+"/,'config/name="Elemental Plane Engine - GodotJS Battlefield JS-EVAL-11"').replace('AdventureParty-Godot-Migration','AdventureParty-GodotJS-Battlefield-Test').replace('PackedStringArray("4.7", "Forward Plus")','PackedStringArray("4.6", "Forward Plus")');
if(development)s=s.replace('PackedStringArray("4.6", "Forward Plus")','PackedStringArray("4.7", "Forward Plus")').replace('JS-EVAL-11','DEV-JS-24.161').replace('GodotJS Battlefield','GodotJS Development').replace('AdventureParty-GodotJS-Battlefield-Test','AdventureParty-GodotJS-Development');
s=s.replace('run/main_scene="res://app.tscn"','run/main_scene="res://package_entry.tscn"');
s+='\n[autoload]\nSimpleGrass="*res://addons/simplegrasstextured/singleton.tscn"\nSnowJS="*res://snow_js_host.js"\nWorkshopLogic="*res://workshop_logic.js"\nEvaluationShutdown="*res://evaluation_shutdown.gd"\nWindowMode="*res://window_mode.gd"\n';fs.writeFileSync(path.join(target,'project.godot'),s);
for(const n of fs.readdirSync(here))if(n.endsWith('.tscn')||n==='export_presets.cfg'||n.endsWith('.gd')||n.endsWith('.gdshader')||n==='snow_js_host.js')fs.copyFileSync(path.join(here,n),path.join(target,n));
if(development){
 const preset=path.join(target,'export_presets.cfg');fs.writeFileSync(preset,fs.readFileSync(preset,'utf8').replace('C:/Users/james/Tools/GodotJS-evaluation/build/godot/bin/godot.windows.template_release.x86_64.exe',developmentEngine('template_release')).replaceAll('Windows GodotJS Evaluation','Windows GodotJS Development').replace('C:/Users/james/Tools/GodotJS-evaluation/dist/GodotJS-Evaluation.exe',developmentRoot+'/dist/AdventureParty.exe'));
}
s=fs.readFileSync(path.join(target,'snow_system.gd'),'utf8').replaceAll('\r\n','\n');
const initHash=createHash('sha256').update(fs.readFileSync(path.join(here,'snow_js_prepare.mjs'))).update(fs.readFileSync(path.join(repo,'js/combat-snow-coats.mjs'))).update(fs.readFileSync(path.join(repo,'js/combat-snow-shelter.mjs'))).update(fs.readFileSync(path.join(here,'snow_js_shelter.mjs'))).digest('hex');
s=s.replace('var signature:String=', 'var signature:String="'+initHash+'"+');
s=s.replace('var error:=thread.start(worker_loop)',`kernel.v8_bridge=preload('res://snow_v8_bridge.gd').new() if OS.get_cmdline_user_args().has('--snow-node-comparison') else get_node('/root/SnowJS').call('get_bridge')\n var error:=thread.start(worker_loop)`);
s=s.replace(' if OS.get_cmdline_user_args().has("--snow-v8"):\n  kernel.v8_bridge=preload("res://snow_v8_bridge.gd").new()\n','');
s=s.replace('var kernel=preload', 'var cancel_token=preload("res://snow_cancel_token.gd").new()\nvar kernel=preload');
s=s.replace(' setup_started=Time.get_ticks_usec()', ' kernel.cancel_token=cancel_token\n setup_started=Time.get_ticks_usec()');
s=s.replace('  var answer:Dictionary=kernel.execute(job);answer.epoch=job.epoch','  if cancel_token.is_cancelled():break\n  var answer:Dictionary=kernel.execute(job);answer.epoch=job.epoch\n  if cancel_token.is_cancelled():break');
s=s.replace('func _exit_tree()->void:\n','func _exit_tree()->void:\n cancel_token.cancel()\n if kernel.v8_bridge!=null and not OS.get_cmdline_user_args().has("--snow-node-comparison"):kernel.v8_bridge.close()\n');fs.writeFileSync(path.join(target,'snow_system.gd'),s);

// Cancellation only: preserve all numerical snow operations and source data.
s=fs.readFileSync(path.join(target,'snow_kernel.gd'),'utf8').replaceAll('\r\n','\n');
s=s.replace('var size:=1024','var cancel_token:RefCounted\nfunc cancelled()->bool:return cancel_token!=null and cancel_token.is_cancelled()\nvar size:=1024');
s=s.replace(' for y in size:\n',' for y in size:\n  if cancelled():return\n');
s=s.replaceAll(' for i in eligible.size():\n',' for i in eligible.size():\n  if (i&4095)==0 and cancelled():return\n');
s=s.replace(' for i:int in eligible.size():\n',' for i:int in eligible.size():\n  if (i&4095)==0 and cancelled():return\n');
s=s.replace('  for y in range(y0,y1+1):\n','  for y in range(y0,y1+1):\n   if cancelled():return\n');
s=s.replace(' update_shelter(config.get("trees",[]))\n update_water(0)',' update_shelter(config.get("trees",[]))\n if cancelled():return\n update_water(0)\n if cancelled():return');
s=s.replace(' if job.has("config"):configure(job.config)',' if job.has("config"):configure(job.config)\n if cancelled():return {"cancelled":true}');
s=optimizeColdKernel(s);
fs.writeFileSync(path.join(target,'snow_kernel.gd'),s);
s=fs.readFileSync(path.join(target,'snow_track_bank.gd'),'utf8').replace('params.resize(24)','params.resize(32)').replace('set_push_constant(list,params,24)','set_push_constant(list,params,32)');fs.writeFileSync(path.join(target,'snow_track_bank.gd'),s);
s=fs.readFileSync(path.join(target,'combat_hud.gd'),'utf8').replace('Source snow - G076','Source snow - JS-EVAL-11').replace('(" / V8 TEST" if OS.get_cmdline_user_args().has("--snow-v8") else " / GDScript")','(" / NODE COMPARISON" if OS.get_cmdline_user_args().has("--snow-node-comparison") else " / GODOTJS")');if(development)s=s.replaceAll('JS-EVAL-11','DEV-JS-24.161');fs.writeFileSync(path.join(target,'combat_hud.gd'),s);
fs.writeFileSync(path.join(target,'snow_v8_build.json'),JSON.stringify({revision:development?'DEV-JS-24.161':'JS-EVAL-11',date:development?'2026-12-16':'2026-12-02',scope:development?'Shared terrain library, isolated base, ordered layers, tiled masks and baked combat maps; Removed rejected four-ray experiment; corrected cloud-size label layout; Thresholded fractal cloud-mask test with original selector and live mask preview; Optional cloud-aligned native volumetric sunlight shafts in F3, default off, environment restoration; Combat reaction and defense variants; Workshop automatic biped assignments and editable reaction slots; 8x MSAA default; compact translucent tabbed F3 and smaller title/setup panels; Native FSR 2.2 AA selection and explicit unavailable DLAA status; Optional TAA actor cleanup comparison; MSAA remains default; Cloud optical density and native edge width; removed mask fade/filter; All sidebar settings in F3; bracket-key rotation; F3 weather/environment menu and cached cloud sharpness; Independent cloud opacity; restored previous grass wind; Shared Perlin-Worley cloud shadows on terrain, units, trees and water; coverage/wind controls; Cloudiness slider releases fixed reference lighting; Shared water sampler reuses bilinear neighbour indices with exact output parity; Simulator wave material response without painted crest bands; visible-camera rain waves; stream-drifting circular rain and arrow waves; Combined test-rig VAT, refractive droplets, whitish spray and circular water normals; anatomical finger axes for weapon grip presets; corpse-outline stream sediment; combat MSAA 2x/4x/8x toggle; MSAA default; world snow gauge removed; SpeedTree deciduous groves with Coan ground cover':'Separate battlefield embedded-V8 evaluation',productionDefault:false,developmentDefault:development},null,2));
// These native fixtures must let the embedded worker drain before exiting.
for(const name of ['combat_timing_test.gd','projectile_timing_test.gd','quick_timing_test.gd']){
 const file=path.join(target,name);const code=fs.readFileSync(file,'utf8').replaceAll('quit()', 'root.get_node("EvaluationShutdown").shutdown()');fs.writeFileSync(file,code);
}
const result=spawnSync('C:/Users/james/Tools/GodotJS-evaluation/package/esbuild.exe',[path.join(here,'snow_js_worker.mjs'),'--bundle','--platform=neutral','--format=cjs','--external:godot.worker','--outfile='+path.join(target,'snow_js_worker.js')],{stdio:'inherit'});if(result.status!==0)process.exit(result.status||1);
const workshop=spawnSync('C:/Users/james/Tools/GodotJS-evaluation/package/esbuild.exe',[path.join(here,'workshop_logic.mjs'),'--bundle','--platform=neutral','--format=cjs','--external:godot','--outfile='+path.join(target,'workshop_logic_bundle.js')],{stdio:'inherit'});if(workshop.status!==0)process.exit(workshop.status||1);
console.log('Prepared isolated battlefield:',target);

fs.copyFileSync(path.join(here,'workshop_logic.js'),path.join(target,'workshop_logic.js'));
fs.writeFileSync(path.join(target,'snow_gpu_authority_test_runner.gd'),fs.readFileSync(path.join(source,'snow_gpu_authority_trial_test.gd'),'utf8').replace('extends SceneTree','extends Node').replace('func _initialize():','func _ready():').replace('quit()',"get_tree().root.get_node('EvaluationShutdown').shutdown()"));


fs.writeFileSync(path.join(target,'snow_baseline_test_runner.gd'),fs.readFileSync(path.join(source,'snow_baseline_test.gd'),'utf8').replace('extends SceneTree','extends Node').replace('func _initialize():','func _ready():').replace(' create_timer(60).timeout.connect(func():quit(2))',' get_tree().create_timer(60).timeout.connect(func():get_tree().quit(2))').replace('gpu.release();quit()',"gpu.release();get_tree().root.get_node('EvaluationShutdown').shutdown()"));

fs.writeFileSync(path.join(target,'particle_gameplay_runner.gd'),fs.readFileSync(path.join(source,'particle_gameplay_test.gd'),'utf8').replace('extends SceneTree','extends Node').replace('func _initialize():','func _ready():').replace(/\broot\b/g,'get_tree().root').replace(/\bprocess_frame\b/g,'get_tree().process_frame').replace(/\bcreate_timer\(/g,'get_tree().create_timer('));

fs.writeFileSync(path.join(target,'blood_splash_runner.gd'),fs.readFileSync(path.join(source,'blood_splash_visual_test.gd'),'utf8').replace('extends SceneTree','extends Node').replace('func _initialize():','func _ready():').replace(/\broot\b/g,'get_tree().root').replace(/\bprocess_frame\b/g,'get_tree().process_frame').replace(/\bcreate_timer\(/g,'get_tree().create_timer('));

fs.writeFileSync(path.join(target,'weapon_particles_runner.gd'),fs.readFileSync(path.join(source,'weapon_particles_test.gd'),'utf8').replace('extends SceneTree','extends Node').replace('func _initialize():','func _ready():').replace(/\broot\b/g,'get_tree().root').replace(/\bprocess_frame\b/g,'get_tree().process_frame').replace(/\bcreate_timer\(/g,'get_tree().create_timer('));

fs.writeFileSync(path.join(target,'blood_render_runner.gd'),fs.readFileSync(path.join(source,'blood_render_test.gd'),'utf8').replace('extends SceneTree','extends Node').replace('func _initialize():','func _ready():').replace(/\broot\b/g,'get_tree().root').replace(/\bprocess_frame\b/g,'get_tree().process_frame').replace(/\bcreate_timer\(/g,'get_tree().create_timer('));

fs.writeFileSync(path.join(target,'blood_timing_runner.gd'),fs.readFileSync(path.join(source,'blood_timing_test.gd'),'utf8').replace('extends SceneTree','extends Node').replace('func _initialize():','func _ready():').replace(/\broot\b/g,'get_tree().root').replace(/\bprocess_frame\b/g,'get_tree().process_frame').replace(/\bcreate_timer\(/g,'get_tree().create_timer('));
