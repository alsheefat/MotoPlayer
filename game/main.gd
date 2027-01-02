extends Node
# Menus. The ride itself is in ride.gd.

const Ride = preload("res://ride.gd")
const Traffic = preload("res://traffic.gd")
const BikeModel = preload("res://bike_model.gd")
const Graphics = preload("res://graphics.gd")
const OPTIONS := {"steering": ["Tilt", "Touch"], "gearbox": ["Automatic", "Manual"],
	"sensitivity": ["Low", "Medium", "High"], "invert tilt": ["No", "Yes"], "road": ["Dry", "Wet", "Snow"],
	"traffic": ["Off", "Low", "Medium", "High"], "graphics": ["Level 0", "Level 1"]}
var settings := {"steering": 0, "gearbox": 0, "sensitivity": 1, "invert tilt": 0, "road": 0, "traffic": 2, "graphics": 1}
var ui := CanvasLayer.new()
var ride: Node3D

func _ready() -> void:
	var file := ConfigFile.new()
	if file.load("user://settings.cfg") == OK:
		for key in settings:
			settings[key] = clampi(int(file.get_value("game", key, settings[key])), 0, OPTIONS[key].size() - 1)
	add_child(ui)
	show_home()

func _clear() -> void:
	for child in ui.get_children():
		child.queue_free()

func _screen(title: String, rows: Array) -> void:
	_clear()
	var back := ColorRect.new()
	back.color = Color("14161a")
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.add_child(back)
	var box := VBoxContainer.new()
	box.position = Vector2(100, 30)
	box.add_theme_constant_override("separation", 12)
	ui.add_child(box)
	var heading := Label.new()
	heading.text = title
	heading.add_theme_font_size_override("font_size", 68)
	heading.add_theme_color_override("font_color", Color("ffb000"))
	box.add_child(heading)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("24282f")
	style.border_color = Color("ffb000")
	style.border_width_left = 8
	style.content_margin_left = 30
	for row in rows:
		var button := Button.new()
		button.text = row[0]
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size = Vector2(680, 78)
		button.add_theme_font_size_override("font_size", 34)
		for state in ["normal", "hover", "pressed", "disabled"]:
			button.add_theme_stylebox_override(state, style)
		if row[1].is_valid():
			button.pressed.connect(row[1])
		else:
			button.disabled = true
		box.add_child(button)

func show_home() -> void:
	_screen("MOTOPLAYER", [["Single player", show_setup], ["Multiplayer (under development)", Callable()],
		["Garage (under development)", Callable()], ["Settings", show_settings]])

func _option(key: String, screen: Callable) -> Array:
	return ["%s: %s" % [key.capitalize(), OPTIONS[key][settings[key]]], _cycle.bind(key, screen)]

func _cycle(key: String, screen: Callable) -> void:
	settings[key] = (settings[key] + 1) % OPTIONS[key].size()
	var file := ConfigFile.new()
	for name in settings:
		file.set_value("game", name, settings[name])
	file.save("user://settings.cfg")
	screen.call()

func show_settings() -> void:
	_screen("Settings", [_option("graphics", show_settings), _option("steering", show_settings), _option("gearbox", show_settings),
		_option("sensitivity", show_settings), _option("invert tilt", show_settings), ["Back", show_home]])

func show_setup() -> void:
	_screen("Free ride", [_option("road", show_setup), _option("traffic", show_setup), ["Start ride", start_ride], ["Back", show_home]])

func start_ride() -> void:
	_clear()
	ride = Ride.new()
	ride.settings = settings.duplicate()
	ride.bike.set_traffic([0, 8, 16, 28][settings["traffic"]], randi())
	ride.exit_requested.connect(end_ride)
	add_child(ride)
	ride.add_child(Traffic.new())
	ride.add_child(BikeModel.new())
	var graphics := Graphics.new()
	graphics.level = settings["graphics"]
	ride.add_child(graphics)

func end_ride() -> void:
	ride.queue_free()
	show_home()
