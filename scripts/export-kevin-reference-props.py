import bpy, zipfile, pathlib, json, hashlib
root=pathlib.Path.cwd();out=root/'assets/models/kevin-reference';out.mkdir(parents=True,exist_ok=True)
rows=[]
for archive,folder,names in [('Human Melee Animations.zip','Models/Weapons/',['Human_Dagger','Human_Greatsword','Human_Polearm','Human_Shield','Human_Sword','Human_Warhammer']),('Human Archer Animations.zip','Models/Props/',['HumanArcher_Bow','HumanArcher_Quiver'])]:
 with zipfile.ZipFile(pathlib.Path.home()/'Downloads'/archive) as z:
  for name in names:
   raw=z.read(folder+name+'.fbx');source=out/(name+'.fbx');source.write_bytes(raw)
   bpy.ops.wm.read_factory_settings(use_empty=True);bpy.ops.import_scene.fbx(filepath=str(source))
   bpy.ops.export_scene.gltf(filepath=str(out/(name+'.glb')),export_format='GLB',export_animations=False)
   rows.append({'name':name,'archive':archive,'entry':folder+name+'.fbx','sha256':hashlib.sha256(raw).hexdigest(),'units':'metres','conversion':'Blender FBX import, glTF Y-up export; original geometry and origin, no fit or size normalization'})
(out/'provenance.json').write_text(json.dumps(rows,indent=2))
