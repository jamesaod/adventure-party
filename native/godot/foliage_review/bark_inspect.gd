extends SceneTree
func _initialize():
 for pair in [[".local/beech-clearance-r03/Maple_Bark_1_Color.png","export"],["assets/terrain/american-beech/Maple_Bark_1_Color.png","old"],["tools/tree-production/american-beech/Beech_Bark_Color.png","authored"]]:
  var im=Image.load_from_file(ProjectSettings.globalize_path("res://../../"+pair[0]));im.resize(512,512);im.save_png(ProjectSettings.globalize_path("res://../../.local/beech-material-r04/"+pair[1]+"-thumb.png"))
 quit()
