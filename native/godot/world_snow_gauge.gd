extends PanelContainer
var system:Node
var depth_label:Label
var rate_label:Label
var gauge:ProgressBar
func _ready()->void:
 name="WorldSnowGauge";mouse_filter=Control.MOUSE_FILTER_IGNORE;z_index=3
 set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
 grow_horizontal=Control.GROW_DIRECTION_BEGIN;grow_vertical=Control.GROW_DIRECTION_BEGIN
 offset_left=-300;offset_top=-112;offset_right=-12;offset_bottom=-12
 var box:=StyleBoxFlat.new();box.bg_color=Color(.025,.045,.075,.9);box.border_color=Color("d4b86c");box.set_border_width_all(1);box.content_margin_left=12;box.content_margin_right=12;box.content_margin_top=8;box.content_margin_bottom=8;add_theme_stylebox_override("panel",box)
 var rows:=VBoxContainer.new();rows.mouse_filter=Control.MOUSE_FILTER_IGNORE;add_child(rows)
 var title:=Label.new();title.text="WORLD SNOW GAUGE";title.add_theme_font_size_override("font_size",10);rows.add_child(title)
 depth_label=Label.new();depth_label.add_theme_font_size_override("font_size",12);rows.add_child(depth_label)
 gauge=ProgressBar.new();gauge.max_value=18.;gauge.show_percentage=false;gauge.custom_minimum_size.y=7;gauge.mouse_filter=Control.MOUSE_FILTER_IGNORE;rows.add_child(gauge)
 rate_label=Label.new();rate_label.add_theme_font_size_override("font_size",8);rows.add_child(rate_label)
 for child in rows.get_children():child.mouse_filter=Control.MOUSE_FILTER_IGNORE
 update_value()
func update_value()->void:
 if depth_label==null:return
 if not is_instance_valid(system) or not system.ready_field or system.gpu_trial==null:
  depth_label.text="Preparing snow...";rate_label.text="Open-ground baseline";gauge.value=0.;return
 var inches:float=system.gpu_trial.stats.get("baseline_inches",0.)
 depth_label.text="%.2f inches"%inches;gauge.value=inches
 rate_label.text="PAUSED | sheltered depths vary" if system.paused else "%.2f in / 10s | open ground"%(system.intensity*.1)
