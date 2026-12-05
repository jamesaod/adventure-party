import fs from 'node:fs';
export function optimizeColdKernel(s){
 s=s.replace(' update_shelter(config.get("trees",[]))',' update_shelter(config.get("trees",[]),false)').replace('func update_shelter(trees:Array)->void:', 'func update_shelter(trees:Array,rebuild_index:bool=true)->void:').replace(' if not eligible.is_empty():recount()',' if rebuild_index and not eligible.is_empty():recount()');
 s=s.replace(' for y in size:\n  if cancelled():return\n  for x in size:', ' var stream:PackedFloat32Array=config.stream\n var wear:PackedByteArray=config.wear\n var shore:PackedFloat32Array=config.shore\n var rect:Rect2=config.rect\n for y in size:\n  if cancelled():return\n  for x in size:');
 s=s.replaceAll('config.stream[i*4]','stream[i*4]').replaceAll('config.stream[i*4+1]','stream[i*4+1]').replaceAll('config.wear[i*4+1]','wear[i*4+1]').replaceAll('config.shore[i]','shore[i]').replaceAll('config.rect.has_point(point)','rect.has_point(point)');
 const start=s.indexOf('func recount()->void:'),end=s.indexOf('func sample_eligible()->int:',start);
 s=s.slice(0,start)+fs.readFileSync(new URL('./snow_recount.inc',import.meta.url),'utf8')+'\n'+s.slice(end);
 s=s.replace('  for y in range(y0,y1+1):', '  var tree_x:float=tree.x;var tree_y:float=tree.y;var core:float=tree.core\n  var phase:float=tree_x*0.017+tree_y*0.031\n  for y:int in range(y0,y1+1):');
 s=s.replace('   for x in range(x0,x1+1):', '   for x:int in range(x0,x1+1):');
 s=s.replace('size-tree.x;var dy:float=bounds.y+(y+0.5)*bounds.w/size-tree.y','size-tree_x;var dy:float=bounds.y+(y+0.5)*bounds.w/size-tree_y');
 s=s.replace('var angle:=atan2(dy,dx);var phase:float=tree.x*0.017+tree.y*0.031','var angle:=atan2(dy,dx)');
 s=s.replace('smoothstep(tree.core,1.0,d)','smoothstep(core,1.0,d)');
 const begin=s.indexOf(' for y in size:',s.indexOf('func configure(')),finish=s.indexOf(' var mass:=0.0',begin),native=s.slice(begin,finish);
 if(begin<0||finish<0)throw Error('Cold initializer source layout changed');
 s=s.slice(0,begin)+' if v8_bridge!=null and v8_bridge.has_method("prepare_field"):\n  if not v8_bridge.prepare_field(self,config):return\n else:\n'+native.trimEnd().split('\n').map(line=>' '+line).join('\n')+'\n'+s.slice(finish);
 s=s.replace('var size:=1024','var js_constraints_ready:=false\nvar size:=1024');
 s=s.replace('func constraint_data()->PackedByteArray:', 'func constraint_data()->PackedByteArray:\n if js_constraints_ready:js_constraints_ready=false;return constraints.duplicate()');
 s=s.replace('water_level=value;changed=true','js_constraints_ready=false;water_level=value;changed=true').replace('shelter_key=key;exposure.fill(255)','js_constraints_ready=false;shelter_key=key;exposure.fill(255)');
 s=s.replace('js_constraints_ready=false;shelter_key=key;exposure.fill(255)', 'js_constraints_ready=false;shelter_key=key\n if v8_bridge!=null and v8_bridge.has_method("canopy_field"):\n  var updated:PackedByteArray=v8_bridge.canopy_field(self,trees)\n  if updated.is_empty():return\n  exposure=updated\n  if rebuild_index:recount()\n  return\n exposure.fill(255)');
 return s;
}
