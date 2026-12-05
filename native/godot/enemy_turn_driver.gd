extends Node
const Policy=preload("res://enemy_policy.gd")
var enabled := true
var running := false
var queued := false
var view: Node
var quick_units: Dictionary={}
var quick_generation:=0
func enable_quick(all_friendly:bool=false) -> bool:
	if not is_instance_valid(view) or not view.combat_started or view.controller.busy or view.controller.state.phase=="finished":return false
	var selected:Dictionary=view.controller.selected()
	if selected.is_empty() or (not all_friendly and selected.team!="friendly"):return false
	for unit in view.controller.state.units:
		if unit.team=="friendly" and unit.alive and not unit.get("fled",false) and (all_friendly or unit.id==selected.id):quick_units[unit.id]=true
	view.aim_only=false
	view.refresh()
	return true
func cancel_quick() -> bool:
	if quick_units.is_empty():return false
	quick_units.clear();quick_generation+=1
	view.refresh()
	return true
func automated() -> bool:
	if not is_instance_valid(view) or not view.combat_started or view.controller.state.phase=="finished":return false
	var unit:Dictionary=view.controller.selected()
	return not unit.is_empty() and unit.alive and not unit.get("fled",false) and (unit.get("fleeing",false) or (enabled and unit.team=="hostile") or (unit.team=="friendly" and quick_units.has(unit.id)))
func schedule() -> void:
	if queued or running or not automated() or view.controller.busy: return
	queued=true
	call_deferred("run_turn")
func run_turn() -> void:
	queued=false
	if running or not automated() or view.controller.busy: return
	running=true
	var id: String=view.controller.selected_id
	var friendly:bool=view.controller.selected().team=="friendly"
	var generation:=quick_generation
	# Bound decisions by the current action budget plus movement/end decisions.
	for iteration in maxi(4,int(view.controller.selected().attacks_remaining)+int(view.controller.selected().shots_remaining)+int(ceil(view.controller.selected().move))+4):
		if not automated() or view.controller.selected_id!=id or (friendly and generation!=quick_generation): break
		var decision := Policy.choose(view.controller)
		match decision.kind:
			"attack":
				await view.attack_selected(decision.target)
				if view.controller.last_attack_outcome.get("rawRoll",0)==1 and automated() and view.controller.selected_id==id and (not friendly or generation==quick_generation):
					view.controller.end_turn();break
			"move": await view.move_selected(decision.cell,decision.get("path",[]))
			"weapon":
				if not view.switch_weapon(decision.item,true):break
			"escape":
				view.controller.escape_selected();break
			_:
				if not view.controller.choose_guard(true):view.controller.end_turn()
				break
		await get_tree().process_frame
	if automated() and view.controller.selected_id==id and not view.controller.busy and (not friendly or generation==quick_generation): view.controller.end_turn()
	running=false
	view.refresh()
