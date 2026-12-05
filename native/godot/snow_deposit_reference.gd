extends "res://snow_kernel.gd"
## Frozen pre-G074 deposit loop, used only as an exact migration regression oracle.
func deposit(i:int,landed:bool=false)->void:
 if allowed.is_empty() or (landed and eligible[i]==0):return
 var layer:=0 if not missing[0].is_empty() else 1 if not missing[1].is_empty() else 2
 if layer<2 and not landed and missing[layer].size()<=floori(allowed.size()*0.1):i=missing[layer][rng.randi_range(0,missing[layer].size()-1)]
 if rng.randf()>=exposure[i]/255.0:return
 var x:=i%size;var y:=i/size
 var brush:Array=brushes[rng.randi_range(0,15)]
 for p in brush:
  var px:int=x+int(p.x);var py:int=y+int(p.y)
  if px<0 or py<0 or px>=size or py>=size:continue
  var k:=py*size+px
  if eligible[k]==0 or exposure[k]==0:continue
  changed=true
  var before:=coats[k*4+layer]
  coats[k*4+layer]=mini(limits[k*3+layer],before+int(p.dose))
  if layer<2 and coats[k*4+layer]>=mini(COMPLETE,limits[k*3+layer]):remove_missing(layer,k)
  coats[k*4+3]=maxi(0,coats[k*4+3]-int(p.dose))
