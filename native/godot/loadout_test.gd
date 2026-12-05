extends SceneTree
func _initialize():call_deferred("run")
func run():
 var manifest=JSON.parse_string(FileAccess.get_file_as_string("res://generated/manifest.json"))
 var catalog:Dictionary={}
 for d in manifest.units:catalog[d.id]=d
 var counts:Dictionary={}
 for seed in 100:
  var config=preload("res://encounter_config.gd").defaults("validation-field");config.seed=seed
  var snapshot=preload("res://encounter_config.gd").create_session(config,catalog)
  var session=preload("res://combat_session.gd").new()
  assert(session.setup(snapshot,catalog))
  for unit in session.state.units:
   if unit.team!="hostile":continue
   assert(unit.combat.ac==5 and unit.combat.shieldBonus==1)
   counts[unit.definition_id]=counts.get(unit.definition_id,0)+1
 assert(counts.size()==2)
 for option in catalog["orc-warrior"].loadouts:
  var d:Dictionary=option.definition
  var actor=preload("res://actor.gd").new();root.add_child(actor)
  actor.setup(load("res://generated/"+d.id+".glb"),d,0)
  assert(actor.equipment.has("main") and actor.equipment.has("shield"))
  actor.free()
 var dynamic=preload("res://workshop_assets.gd").open_definition(catalog["orc-warrior"].duplicate(true),ProjectSettings.globalize_path("res://generated"))
 assert(not dynamic.is_empty())
 for option in dynamic.definition.loadouts:
  assert(option.definition.has("asset_root"))
 await process_frame
 print("PASS native loadout spawn 100 seeds, shield AC and actual actor attachments: "+JSON.stringify(counts))
 quit()
