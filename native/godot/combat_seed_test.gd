extends SceneTree
func _initialize():call_deferred("run")
func run():
 var config=preload("res://encounter_config.gd")
 var manifest=JSON.parse_string(FileAccess.get_file_as_string("res://generated/manifest.json"))
 var catalog:Dictionary={}
 for unit in manifest.units:catalog[unit.id]=unit
 var draft=config.defaults("validation-field")
 var a=config.create_session(draft,catalog);var b=config.create_session(draft,catalog)
 assert(a.config.seed==b.config.seed and a.config.combat_seed!=b.config.combat_seed)
 assert(not draft.has("combat_seed"))
 var replay=draft.duplicate(true);replay.combat_seed=a.config.combat_seed
 var c=config.create_session(replay,catalog)
 var first=preload("res://combat_session.gd").new();var second=preload("res://combat_session.gd").new();var fresh=preload("res://combat_session.gd").new()
 var ok1=first.setup(a,catalog);var ok2=second.setup(c,catalog);var ok3=fresh.setup(b,catalog)
 assert(ok1 and ok2 and ok3)
 assert(first.state.units==second.state.units and first.selected_id==second.selected_id)
 for i in a.units.size():
  assert(a.units[i].hp==b.units[i].hp and a.units[i].x==b.units[i].x and a.units[i].y==b.units[i].y and a.units[i].definition_id==b.units[i].definition_id)
 var differs:=false
 for i in 100:
  var roll=first.roll_sided(20)
  assert(roll==second.roll_sided(20))
  if roll!=fresh.roll_sided(20):differs=true
 assert(differs)
 assert(first.attack_log.text().contains("Combat seed: %s"%a.config.combat_seed))
 replay.combat_seed=-1;assert(not config.validate(replay,catalog).is_empty())
 replay.combat_seed=0;assert(config.validate(replay,catalog).is_empty())
 print("COMBAT_SEED_PASS: fresh sessions; unchanged draft/map/deployment/HP/loadouts; exact 100-roll replay; seed validation and log")
 quit()
