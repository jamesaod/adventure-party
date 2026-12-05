extends SceneTree
func _initialize():
 for name in ["SugarMaple_Cluster_Green_Color","SugarMaple_Cluster_Green_Normal","SugarMaple_Cluster_Green_Extra","Maple_Bark_1_Color","Maple_Bark_1_Normal"]:
  var im=Image.load_from_file(ProjectSettings.globalize_path("res://../../.local/beech-clearance-r03/"+name+".png"))
  var lo=Color(1,1,1,1);var hi=Color(0,0,0,0)
  for y in range(0,im.get_height(),8):
   for x in range(0,im.get_width(),8):
    var c=im.get_pixel(x,y)
    for j in 4:lo[j]=min(lo[j],c[j]);hi[j]=max(hi[j],c[j])
  print(name," ",im.get_size()," min ",lo," max ",hi)
 quit()
