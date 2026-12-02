extends RefCounted
const Move=preload("res://movement_rules.gd")
## Stateless, bounded native baseline policy; production tactical scoring is pending.
static func choose(session) -> Dictionary:
	var actor: Dictionary=session.selected()
	if session.busy or actor.is_empty() or session.state.phase=="finished": return {"kind":"end"}
	var enemies: Array=session.state.units.filter(func(u): return u.alive and not u.get("fled",false) and u.team!=actor.team and session.sees(actor,u))
	var origin := Vector2i(actor.x,actor.y)
	enemies.sort_custom(func(a,b):
		var da := Move.distance(origin,Vector2i(a.x,a.y)); var db := Move.distance(origin,Vector2i(b.x,b.y))
		return da<db if da!=db else a.id<b.id)
	for enemy in enemies:
		if session.can_attack(enemy): return {"kind":"attack","target":enemy.id}
	if enemies.is_empty() or actor.spent>0 or (actor.combat.get("ranged")!=null and actor.ammo<=0): return {"kind":"end"}
	var routes: Dictionary=session.legal_moves()
	var best: Dictionary={}
	var best_score := INF
	var baseline := Move.distance(origin,Vector2i(enemies[0].x,enemies[0].y))
	for route in routes.values():
		if route.path.size()<2: continue
		var proxy: Dictionary=actor.duplicate(true)
		proxy.x=route.p.x; proxy.y=route.p.y; proxy.spent+=route.cost
		proxy.full_move=proxy.spent>floor(proxy.move/2.0)
		var distance := INF
		var can_fire := false
		for enemy in enemies:
			distance=minf(distance,Move.distance(route.p,Vector2i(enemy.x,enemy.y)))
			if session.attack_legal(proxy,enemy): can_fire=true
		if not can_fire and distance>=baseline: continue
		var score: float=route.cost if can_fire else 1000+distance*100+route.cost
		if score<best_score:
			best_score=score; best={"kind":"move","cell":route.p}
	return best if not best.is_empty() else {"kind":"end"}
