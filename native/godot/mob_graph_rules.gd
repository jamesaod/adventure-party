extends Node
var editor:Control
var result:Label
var percentile:SpinBox
var modifiers:Dictionary={}
func setup(body:VBoxContainer):
 modifiers.clear()
 var bar:=HBoxContainer.new();body.add_child(bar)
 editor.label(bar,"Strength 18 /",14)
 percentile=SpinBox.new();percentile.min_value=0;percentile.max_value=100;percentile.step=1;percentile.value=editor.document.get("characteristicRules",{}).get("exceptionalStrength",0);bar.add_child(percentile)
 editor.label(bar,"0 = ordinary 18; 100 = 18/00",12)
 percentile.value_changed.connect(func(v):write(["exceptionalStrength"],v))
 for item in [["thacoSource","THAC0"],["savesSource","Saving throws"]]:
  var row:=HBoxContainer.new();body.add_child(row);editor.label(row,item[1],14)
  var pick:=OptionButton.new();pick.add_item("Calculated");pick.add_item("Manual override");pick.select(1 if editor.document.get("characteristicRules",{}).get(item[0],"auto")=="manual" else 0);row.add_child(pick)
  pick.item_selected.connect(func(i):write([item[0]],"manual" if i==1 else "auto"))
 result=Label.new();result.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;result.custom_minimum_size.x=400;body.add_child(result)
func attach(parent:Control,key:String):
 var box:=SpinBox.new();box.min_value=-10000;box.max_value=10000;box.step=1;box.prefix="±";box.custom_minimum_size.x=86;box.value=editor.document.get("characteristicRules",{}).get("modifiers",{}).get(key,0);parent.add_child(box);modifiers[key]=box
 box.value_changed.connect(func(v):write(["modifiers",key],v))
func write(path:Array,value):
 if editor.client.busy:return
 var settings:Dictionary=editor.document.get("characteristicRules",{}).duplicate(true)
 if path.size()==2:
  if not settings.has("modifiers"):settings.modifiers={}
  settings.modifiers[path[1]]=value
 else:settings[path[0]]=value
 editor.epoch+=1;editor.edit_value(["characteristicRules"],settings);editor.refresh_timer.stop();refresh()
func refresh():
 if not is_instance_valid(result):return
 var r:Dictionary=JSON.parse_string(get_node("/root/WorkshopLogic").call("query",JSON.stringify({"op":"characteristics","draft":editor.document})))
 var f:Dictionary=editor.characteristics_tools.fields
 if f.has("thaco"):
  f.thaco.editable=not r.thacoCalculated
  f.thaco.set_value_no_signal(r.draft.stats.thaco if r.thacoCalculated else editor.document.stats.thaco)
 for key in ["savePoison","saveWand","savePetrification","saveBreath","saveSpell"]:
  var control=editor.combat_fields.fields.get(JSON.stringify(["creature","combat",key]))
  if is_instance_valid(control):control.editable=not r.savesCalculated;control.set_value_no_signal(r.draft.creature.combat[key] if r.savesCalculated else editor.document.creature.combat[key])
 percentile.editable=int(r.draft.stats.str)==18
 result.text="Effective STR %s · DEX %s · CON %s · INT %s · WIS %s · CHA %s\nMelee hit %+d · damage %+d · missile hit %+d\nEffective AC %s · THAC0 %s\nMental-save bonus %+d · racial save bonus %+d (conditional)"%[r.draft.stats.str,r.draft.stats.dex,r.draft.stats.con,r.draft.stats.int,r.draft.stats.wis,r.draft.stats.cha,r.strength.hit,r.strength.damage,r.dex.missile,r.effectiveAC,r.draft.stats.thaco,r.mentalSave,r.racialSave]
 result.text+="\nEffective HP %s · Move %s · XP %s · Magic resistance %s%%"%[r.draft.stats.hp,r.draft.stats.move,r.draft.stats.xp,r.draft.creature.combat.magicResistance]
 result.text+="\nCON HP/die: warrior %+d · other %+d · poison save %+d\nSystem shock %s%% · resurrection %s%%"%[r.constitution.warriorHp,r.constitution.otherHp,r.constitution.effectivePoisonSave,r.constitution.systemShock,r.constitution.resurrection]
 result.text+="\nRegeneration: "+("1 HP / %s game minutes"%r.constitution.regenerationMinutes if r.constitution.regenerationMinutes>0 else "none")
 result.text+="\nCHA reaction %+d · loyalty %+d · henchmen %s"%[r.charisma.reaction,r.charisma.loyalty,r.charisma.henchmen]
 result.text+="\nINT languages %s · learn spell %s%% · maximum spell level %s"%[r.intelligence.languages,r.intelligence.chanceToLearn,r.intelligence.maxSpellLevel]
 result.text+="\nWIS priest failure %s%% · bonus slots %s"%[r.wisdom.spellFailure,str(r.wisdom.bonusPriestSpells)]
 if r.intelligence.illusionImmunityThrough>0:result.text+="\nIllusion immunity through spell level %s"%r.intelligence.illusionImmunityThrough
 if not r.wisdom.immunities.is_empty():result.text+="\nWIS immunity: "+", ".join(r.wisdom.immunities)
 if not r.warnings.is_empty():result.text+="\n"+"\n".join(r.warnings)
