extends SceneTree
func _initialize():call_deferred("run")
func run():
 var manifest=JSON.parse_string(FileAccess.get_file_as_string("res://generated/manifest.json"))
 var catalog:Dictionary={}
 for u in manifest.units:catalog[u.id]=u
 preload("res://physical_attack_test.gd").run()
 preload("res://ranged_test.gd").run(catalog)
 var s=preload("res://combat_session.gd").new();s.field={"id":"outdoor-field","edges":[],"blocked":[]}
 var elf:Dictionary={"combat":catalog["wood-elf-archer"].combat.duplicate(true),"ammo":20}
 var orc:Dictionary={"combat":catalog["orc-warrior"].combat.duplicate(true),"facing":0}
 var checks:=0
 for shield in [0,1]:
  orc.combat.shieldBonus=shield;orc.combat.ac=6-shield
  for distance in [1,6,7,12,13,18]:
   var start:=Vector2i.ZERO;var end:=Vector2i(distance,0)
   var front:int=s.direction_toward(end,start)
   for relative in 6:
    orc.facing=posmod(front-relative,6)
    var hits:=0
    for roll in range(1,21):
     var dice=func(sides):return roll if sides==20 else 1
     var result:Dictionary=s.roll_physical_attack(elf,orc,true,start,end,dice)
     var penalty:=0 if distance<=6 else -2 if distance<=12 else -4
     var ac:int=6-shield+(shield if relative in [2,3,4] else 0)
     var bonus:int=1+penalty+(2 if relative==3 else 0)
     var expected:bool=roll==20 or (roll!=1 and roll+bonus>=18-ac)
     assert(result.hit==expected,"Attack boundary mismatch")
     checks+=1
     if result.hit:hits+=1
    if relative in [0,3]:print("ROLL_AUDIT shield=",shield," distance=",distance," sector=",relative," hits=",hits,"/20")
 print("COMBAT_ROLL_AUDIT_PASS ",checks," exact die/range/facing/shield combinations; existing physical and ranged fixtures")
 quit()
