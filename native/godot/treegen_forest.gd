extends RefCounted
## Local seasonal import comparison. Existing production assets remain intact.
## Disable to restore the production seasonal forest on the next encounter.
const ENABLED := true
const SEEDS := [5,12,23,37,51]
const WORLD_SCALE := preload("res://render_scale.gd").AUTHORED_TO_WORLD
static func asset_path(index: int, season: String="Summer") -> String:
 var folder: String="" if season=="Summer" else season.to_lower()+"/"
 return "res://treegen_test/"+folder+"maple-%d.gltf" % SEEDS[index % SEEDS.size()]

