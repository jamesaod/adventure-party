extends RefCounted
# Native Godot PBR channels keep the existing albedo and dye controls intact.
# roughness, metallic, grazing rim, specular
const FINISHES={
	"linen":[.83,0.,.12,.30],
	"wool":[.96,0.,.24,.19],
	"leather":[.56,0.,.06,.43],
	"suede":[.91,0.,.19,.24],
	"steel":[.42,.39,.08,.52],
	"brass":[.38,.19,.09,.54]
}
const MATERIALS={
	"linen":["Linen","Ivory","Indigo","flax","Binding","teal"],
	"wool":["Quilt","Kersey","Wine","Moss","pants","Braid"],
	"leather":["Hide","hide","leather","Straps","Reins","Belt","Tabs","Border","Boot"],
	"suede":["Velvet","Coal","Cord","trim"],
	"steel":["Iron","Pewter","mail"],
	"brass":["Brass","Bronze","Clasps","Studs"]
}
static func apply(surfaces):
	for id in surfaces:
		var tag=id.get_slice(".",1)
		if id.get_slice(".",0) in ["Head","Hair","FieldSideBraid","BaseTorso","BaseLegs"]:continue
		for finish in MATERIALS:
			if not tag in MATERIALS[finish]:continue
			var mat=surfaces[id][0]
			if not mat is StandardMaterial3D:continue
			var params=FINISHES[finish]
			mat.roughness=params[0]
			mat.metallic=params[1]
			mat.rim_enabled=params[2]>0
			mat.rim=params[2]
			mat.rim_tint=.84
			mat.metallic_specular=params[3]
			break

