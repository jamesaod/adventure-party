extends HBoxContainer
# The project uses 10-foot hex spacing, rendered as 1.5 world units.
const WORLD_PER_FOOT=.15
signal value_changed(value:float)
var min_value=0.
var max_value=12.
var feet:SpinBox
var inches:SpinBox
var _value=0.
var value:float:
 get:return _value
 set(v):set_value_no_signal(v)
func _init():
 feet=SpinBox.new();feet.min_value=0;feet.max_value=1000;feet.step=1;feet.suffix="ft";feet.custom_minimum_size.x=85;add_child(feet)
 inches=SpinBox.new();inches.min_value=0;inches.max_value=11;inches.step=1;inches.suffix="in";inches.custom_minimum_size.x=85;add_child(inches)
 feet.value_changed.connect(_edited);inches.value_changed.connect(_edited)
func set_value_no_signal(v:float):
 _value=clampf(v,min_value,max_value)
 var total=roundi(_value/WORLD_PER_FOOT*12.)
 feet.set_value_no_signal(total/12 as int);inches.set_value_no_signal(total%12)
func _edited(_v):
 set_value_no_signal((feet.value+inches.value/12.)*WORLD_PER_FOOT)
 value_changed.emit(_value)
