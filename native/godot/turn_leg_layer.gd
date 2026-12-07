extends RefCounted
# Only local leg rotations are overlaid. No pelvis/root/upper-body tracks or player seeks.
static var library:Dictionary={}
static var adapted:Dictionary={}
var actor
var clips:Dictionary={}
var base:Dictionary={}
var tracks:Array=[]
var progress:float=1.
var amount:float=0.
var duration:float=1.
var generation:int=0
func setup(value)->void:
 actor=value
 if library.is_empty() and FileAccess.file_exists("res://generated/turn-layers.json"):
  library=JSON.parse_string(FileAccess.get_file_as_string("res://generated/turn-layers.json"))
 var source:String=actor.definition.get("source",{}).get("sha256","")
 if library.get("models",{}).has(source):clips=library.models[source].clips
 else:clips=adapt_biped()
func normalized(value:String)->String:
 var result:=""
 for c in value.to_lower():
  if c in "abcdefghijklmnopqrstuvwxyz0123456789":result+=c
 return result
func quat(values:Array)->Quaternion:
 return Quaternion(values[0],values[1],values[2],values[3]).normalized()
func adapt_biped()->Dictionary:
 var rig=actor.skeleton
 var signature:Array=[];var roles:Dictionary={}
 for bone in rig.get_bone_count():
  signature.append([rig.get_bone_name(bone),rig.get_bone_parent(bone),rig.get_bone_rest(bone)])
  var name:String=normalized(rig.get_bone_name(bone));var best:="";var score:=0
  for role in library.get("aliases",{}):
   for alias in library.aliases[role]:
    var rank:int=1000+len(alias) if name==alias else (len(alias) if len(alias)>=5 and name.ends_with(alias) else 0)
    if rank>score:best=role;score=rank
  if best!="" and (best.ends_with("UpperLeg") or best.ends_with("LowerLeg") or best.ends_with("Foot") or best.ends_with("Toe")):
   if roles.has(best):return {} # Ambiguous skeleton: require explicit characterization.
   roles[best]=bone
 # Imported characterizations can name bones on rigs with custom naming conventions.
 var explicit:Dictionary=actor.definition.get("bipedBones",{})
 for role in explicit:
  if role.begins_with("left") or role.begins_with("right"):
   var bone:int=rig.find_bone(str(explicit[role]))
   if bone>=0:roles[role]=bone
 var key:String=str(signature)+str(explicit)
 if adapted.has(key):return adapted[key]
 for side in ["left","right"]:
  for part in ["UpperLeg","LowerLeg","Foot"]:
   if not roles.has(side+part):return {}
  if not descends(rig,roles[side+"Foot"],roles[side+"LowerLeg"]) or not descends(rig,roles[side+"LowerLeg"],roles[side+"UpperLeg"]):return {}
 var result:Dictionary={}
 for direction in library.get("generic",{}):
  var donor:Dictionary=library.generic[direction];var mapped:Array=[]
  for track in donor.tracks:
   if not roles.has(track.role):continue
   var bone:int=roles[track.role]
   var rest:Quaternion=rig.get_bone_rest(bone).basis.get_rotation_quaternion()
   var frame:Quaternion=rig.get_bone_global_rest(bone).basis.get_rotation_quaternion().inverse()*quat(track.globalRest)
   var values:Array=[]
   for i in range(0,track.values.size(),4):
    var delta:Quaternion=quat(track.rest).inverse()*Quaternion(track.values[i],track.values[i+1],track.values[i+2],track.values[i+3]).normalized()
    var rotation:Quaternion=(rest*frame*delta*frame.inverse()).normalized()
    values.append_array([rotation.x,rotation.y,rotation.z,rotation.w])
   mapped.append({"bone":rig.get_bone_name(bone),"times":track.times,"values":values})
  result[direction]={"duration":donor.duration,"tracks":mapped}
 adapted[key]=result
 return result
func restore()->void:
 for bone in base:actor.skeleton.set_bone_pose_rotation(bone,base[bone])
 base.clear()
func cancel()->void:
 restore();generation+=1;progress=1.;tracks=[]
func begin(angle:float)->int:
 cancel()
 if absf(angle)<deg_to_rad(6.) or clips.is_empty():return generation
 var clip:Dictionary=clips.left if angle>0 else clips.right
 duration=float(clip.duration);progress=0.;amount=clampf(absf(angle)/deg_to_rad(60.),.15,1.)
 for track in clip.tracks:
  var bone:int=actor.skeleton.find_bone(track.bone)
  if bone>=0:tracks.append({"bone":bone,"times":track.times,"values":track.values})
 return generation
func sample_rotation(track:Dictionary,time:float)->Quaternion:
 var times:Array=track.times;var values:Array=track.values
 var lo:int=0;var hi:int=times.size()-1
 while lo+1<hi:
  var mid:int=(lo+hi)/2
  if float(times[mid])<=time:lo=mid
  else:hi=mid
 var a:=Quaternion(values[lo*4],values[lo*4+1],values[lo*4+2],values[lo*4+3]).normalized()
 var b:=Quaternion(values[hi*4],values[hi*4+1],values[hi*4+2],values[hi*4+3]).normalized()
 return a.slerp(b,clampf((time-float(times[lo]))/maxf(.00001,float(times[hi])-float(times[lo])),0.,1.))
func apply()->void:
 if tracks.is_empty() or progress>=1. or actor.action=="move" or actor.action=="death":return
 var weight:float=amount*smoothstep(0.,.18,progress)*(1.-smoothstep(.78,1.,progress))
 for track in tracks:
  var bone:int=track.bone
  var original:Quaternion=actor.skeleton.get_bone_pose_rotation(bone);base[bone]=original
  actor.skeleton.set_bone_pose_rotation(bone,original.slerp(sample_rotation(track,progress*duration),weight))
func update_turn(t:float,start:float,angle:float,token:int)->void:
 if token!=generation:return
 if actor.action=="move" or actor.action=="death":cancel();return
 progress=t;actor.rotation.y=start+angle*t;actor.sample()

func descends(rig:Skeleton3D,bone:int,parent:int)->bool:
 var ancestor:int=rig.get_bone_parent(bone)
 while ancestor>=0:
  if ancestor==parent:return true
  ancestor=rig.get_bone_parent(ancestor)
 return false
