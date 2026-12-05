extends RefCounted
## Local seasonal import comparison. Existing production assets remain intact.
## Disable to restore the production seasonal forest on the next encounter.
const ENABLED := true
const SEEDS := [5,12,23,37,51]
const WORLD_SCALE := preload("res://render_scale.gd").AUTHORED_TO_WORLD
static func is_fir(index:int)->bool:
 return index%4==3
static func snow_key(index:int)->String:
 return "fir-%d"%(int(index/4)%5+1) if is_fir(index) else "maple-%d"%SEEDS[index%5]
static func asset_path(index: int, season: String="Summer") -> String:
 if is_fir(index):return "res://generated/firs/fir-%02d/tree.gltf"%(int(index/4)%5+1)
 var folder: String="" if season=="Summer" else season.to_lower()+"/"
 return "res://treegen_test/"+folder+"maple-%d.gltf" % SEEDS[index % SEEDS.size()]


# Purchased preset evaluation. Legacy index API remains available for old fixtures.
const PACK_SPECIES=["maple","oak","elm","aspen","birch","pine","spruce"]
static func site_asset(site:Dictionary,season:String)->String:
 if not site.has("pack_species"):return asset_path(int(site.get("treegen_index",0)),season)
 var species:String=site.pack_species
 if species=="maple":
  var folder:String="" if season=="Summer" else season.to_lower()+"/"
  return "res://treegen_test/"+folder+"maple-%d.gltf"%SEEDS[int(site.pack_variant)%5]
 var folder:String="summer" if species in ["pine","spruce"] else season.to_lower()
 return "res://treegen_pack/%s/%s/tree.gltf"%[species,folder]
static func site_snow(site:Dictionary)->String:
 if not site.has("pack_species"):return snow_key(int(site.get("treegen_index",0)))
 return "maple-%d"%SEEDS[int(site.pack_variant)%5] if site.pack_species=="maple" else ""
