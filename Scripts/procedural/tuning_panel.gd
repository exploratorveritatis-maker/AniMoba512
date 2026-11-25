extends CanvasLayer
## tuning_panel.gd
##
## An in-game panel of sliders for any settings file (a Resource), so numbers
## can be compared live while the game runs. It builds one slider for every
## setting that has a range, and three sliders (forward, left, up) for every
## direction setting. Settings are grouped under the same headings as in the
## Inspector.
##
## Buttons:
##   Save    - writes the current values back into the settings file, so they
##             are kept after the game closes (works when run from the editor).
##   Copy    - copies every value as text, for pasting into a message.
##   Reload  - throws away unsaved slider changes and loads the file again.
## Press Tab to show or hide the panel.

## The settings file to edit.
var settings: Resource = null

var _box: VBoxContainer
var _panel: PanelContainer
var _status: Label
var _title: Label


func _ready() -> void:
	layer = 10
	_panel = PanelContainer.new()
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = -380
	_panel.offset_top = 8
	_panel.offset_right = -8
	_panel.offset_bottom = -8
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.09, 0.11, 0.82)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(8)
	_panel.add_theme_stylebox_override("panel", style)
	add_child(_panel)
	var outer := VBoxContainer.new()
	_panel.add_child(outer)
	_title = Label.new()
	_title.text = "Tuning (Tab hides)"
	outer.add_child(_title)
	var buttons := HBoxContainer.new()
	outer.add_child(buttons)
	for pair in [["Save", _save], ["Copy", _copy], ["Reload", _reload]]:
		var b := Button.new()
		b.text = pair[0]
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(pair[1])
		buttons.add_child(b)
	_status = Label.new()
	_status.add_theme_font_size_override("font_size", 12)
	outer.add_child(_status)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(scroll)
	_box = VBoxContainer.new()
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_box)
	_build()


## Switches the panel to another settings file (for example when the animal
## changes stance) and rebuilds the sliders for it.
func show_settings(new_settings: Resource, title_text: String = "") -> void:
	if title_text != "" and _title != null:
		_title.text = title_text + " (Tab hides)"
	if new_settings == settings:
		return
	settings = new_settings
	_build()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo \
			and (event as InputEventKey).physical_keycode == KEY_TAB:
		_panel.visible = not _panel.visible


## Makes the sliders, one row per number.
func _build() -> void:
	for child in _box.get_children():
		child.queue_free()
	if settings == null:
		return
	for p in settings.get_property_list():
		var usage: int = p["usage"]
		if usage & PROPERTY_USAGE_GROUP:
			if p["name"] == "Resource":   # Godot's own settings for every file; not ours
				continue
			var heading := Label.new()
			heading.text = String(p["name"]).to_upper()
			heading.add_theme_color_override("font_color", Color(0.55, 0.85, 1.0))
			_box.add_child(heading)
			continue
		if not (usage & PROPERTY_USAGE_EDITOR) or not (usage & PROPERTY_USAGE_SCRIPT_VARIABLE):
			continue
		var prop_name: String = p["name"]
		if p["type"] == TYPE_FLOAT and p["hint"] == PROPERTY_HINT_RANGE:
			var parts: PackedStringArray = String(p["hint_string"]).split(",")
			_add_row(prop_name, prop_name.capitalize(), float(parts[0]), float(parts[1]),
					float(parts[2]) if parts.size() > 2 else 0.01, -1)
		elif p["type"] == TYPE_VECTOR3:
			var axis_names: Array[String] = ["forward", "left", "up"]
			for axis in 3:
				_add_row(prop_name, prop_name.capitalize() + " - " + axis_names[axis], -1.5, 1.5, 0.01, axis)


func _add_row(property: String, text: String, low: float, high: float, step: float, axis: int) -> void:
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	var label := Label.new()
	label.add_theme_font_size_override("font_size", 12)
	row.add_child(label)
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = step
	slider.focus_mode = Control.FOCUS_NONE
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.value = _read(property, axis)
	label.text = "%s: %s" % [text, _shown(slider.value)]
	slider.value_changed.connect(func(value: float) -> void:
		_write(property, axis, value)
		label.text = "%s: %s" % [text, _shown(value)])
	row.add_child(slider)
	_box.add_child(row)


func _read(property: String, axis: int) -> float:
	var value: Variant = settings.get(property)
	if axis >= 0:
		return (value as Vector3)[axis]
	return float(value)


func _write(property: String, axis: int, value: float) -> void:
	if axis >= 0:
		var v: Vector3 = settings.get(property)
		v[axis] = value
		settings.set(property, v)
	else:
		settings.set(property, value)


func _shown(value: float) -> String:
	return str(snappedf(value, 0.001))


func _save() -> void:
	if settings.resource_path == "":
		_status.text = "This settings file has no place on disk to save to."
		return
	var err: int = ResourceSaver.save(settings, settings.resource_path)
	_status.text = "Saved to " + settings.resource_path if err == OK else "Could not save (error %d)." % err


func _copy() -> void:
	var lines: PackedStringArray = []
	for p in settings.get_property_list():
		if (p["usage"] & PROPERTY_USAGE_EDITOR) and (p["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE):
			lines.append("%s = %s" % [p["name"], str(settings.get(p["name"]))])
	DisplayServer.clipboard_set("\n".join(lines))
	_status.text = "Copied %d values." % lines.size()


func _reload() -> void:
	if settings.resource_path == "":
		return
	var fresh: Resource = ResourceLoader.load(settings.resource_path, "", ResourceLoader.CACHE_MODE_IGNORE)
	for p in fresh.get_property_list():
		if (p["usage"] & PROPERTY_USAGE_EDITOR) and (p["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE):
			settings.set(p["name"], fresh.get(p["name"]))
	_build()
	_status.text = "Reloaded from the file."
