extends RefCounted

static func initialize(field:Dictionary):
 if field.get("gates",[]).is_empty():return
 field.gate_base={"blocked":field.blocked.duplicate(),"shots":field.shots.duplicate(),"sight":field.sight.duplicate()}
 rebuild(field)

static func rebuild(field:Dictionary):
 for key in ["blocked","shots","sight"]:field[key]=field.gate_base[key].duplicate()
 for gate in field.gates:
  if gate.open:continue
  for cell in gate.cells:
   if not field.blocked.has(cell):field.blocked.append(cell)
  field.shots.append(gate.segment)
  field.sight.append(gate.segment)

static func nearby(field:Dictionary,unit:Dictionary)->Dictionary:
 if unit.is_empty():return {}
 var best:Dictionary={}
 var limit:=1.56
 for gate in field.get("gates",[]):
  var p:=Vector2(float(field.origin[0])+unit.x+.5*unit.y,float(field.origin[1])+unit.y*sqrt(3.)*.5)
  var d:=p-Vector2(gate.x,gate.z)
  if absf(d.dot(Vector2(gate.dx,gate.dz)))>.76:continue
  if d.length()<limit:
   limit=d.length()
   best=gate
 return best

static func toggle(field:Dictionary,units:Array,unit:Dictionary)->String:
 var gate:=nearby(field,unit)
 if gate.is_empty():return "Move beside a gate."
 if gate.open:
  for other in units:
   if other.alive and not other.get("fled",false) and gate.cells.has("%d,%d"%[other.x,other.y]):
    return "Gate occupied."
 gate.open=not gate.open
 rebuild(field)
 return ""

