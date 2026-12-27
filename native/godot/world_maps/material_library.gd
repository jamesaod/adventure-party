extends RefCounted
# Stable recipe keys. Register a folder or override individual filenames.
const ROOT="res://world_maps/assets/"
const ITEMS={
 "uniform":{"title":"Uniform – flattened","folder":"uniform_grass","flatten":true,"style":6},
 "clover":{"title":"Clover Field","folder":"meshy_grass","style":3},
 "dry":{"title":"Dry Thatch","folder":"grass_dry","style":11},
 "worn":{"title":"Sparse Worn","folder":"grass_worn","style":12},
 "trail":{"title":"Dirt Trail","folder":"meshy_dirt","style":13,"micro":0.,"macro":0.,"roughness_floor":.95,"normal_strength":1.,"ao_strength":.35,"specular":.25},
 "mud":{"title":"Bank soil","folder":"combat_grass","albedo":"dirt-path-v1.png","style":14,"micro":0.,"macro":0.,"repeat_ft":20.,"roughness_floor":.95,"relief_in":0.}
}
const NEUTRAL={"normal":Color(.5,.5,1.),"ao":Color.WHITE,"roughness":Color.WHITE,"height":Color(.5,.5,.5)}
static var fallback={}
static func key_for(style):
 for id in ITEMS:
  if ITEMS[id].style==style:return id
 return ""
static func get_map(id,kind):
 var item=ITEMS[id]
 var path=ROOT+item.folder+"/"+item.get(kind,kind+".png")
 if ResourceLoader.exists(path):return load(path)
 if not fallback.has(kind):
  var im=Image.create(4,4,false,Image.FORMAT_RGBA8)
  im.fill(NEUTRAL.get(kind,Color.MAGENTA));im.generate_mipmaps()
  fallback[kind]=ImageTexture.create_from_image(im)
 return fallback[kind]
static func array_for(ids,kind):
 var images:Array[Image]=[]
 for id in ids:
  var im=get_map(id,kind).get_image()
  if im.is_compressed():im.decompress()
  im.clear_mipmaps()
  im.convert(Image.FORMAT_RGBA8 if kind in ["normal","albedo"] else Image.FORMAT_R8)
  if im.get_size()!=Vector2i(1024,1024):im.resize(1024,1024)
  im.generate_mipmaps()
  images.append(im)
 var result=Texture2DArray.new()
 if result.create_from_images(images)!=OK:return null
 return result
