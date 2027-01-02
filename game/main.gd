extends Node3D
# First test scene. All shapes are temporary placeholders.

var bike = ClassDB.instantiate("MotoBike")
var visual := Node3D.new()
var road := Node3D.new()
var ground := Node3D.new()
var cam := Camera3D.new()
var hud := Label.new()
var zones := {}
var fingers := {}
var grips := [["DRY", 1.0], ["WET", 0.6], ["SNOW", 0.25]]
var grip_index := 0
var crash_time := 0.0

func _ready() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color(0.55, 0.7, 0.9)
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color(0.55, 0.55, 0.6)
	add_child(world)
	add_child(ground)
	add_child(road)
	_box(ground, Vector3(600, 0.1, 600), Vector3(0, -0.15, 0), Color(0.25, 0.45, 0.2))
	_box(road, Vector3(10, 0.1, 600), Vector3(0, -0.05, 0), Color(0.16, 0.16, 0.17))
	for i in range(-36, 37):
		var z := i * 8.0
		_box(road, Vector3(0.15, 0.02, 3), Vector3(0, 0.01, z), Color.WHITE)
		for x in [-6.0, 6.0]:
			_box(road, Vector3(0.2, 1.2, 0.2), Vector3(x, 0.6, z), Color(0.9, 0.9, 0.85))
	add_child(visual)
	for z in [-0.6, 0.6]:
		_box(visual, Vector3(0.12, 0.56, 0.56), Vector3(0, 0.28, z), Color(0.05, 0.05, 0.05))
	_box(visual, Vector3(0.28, 0.3, 1.1), Vector3(0, 0.62, 0), Color(0.75, 0.05, 0.05))
	_box(visual, Vector3(0.7, 0.06, 0.06), Vector3(0, 1.0, -0.45), Color(0.7, 0.7, 0.72))
	_box(visual, Vector3(0.4, 0.6, 0.28), Vector3(0, 1.15, 0.15), Color(0.1, 0.15, 0.3))
	_box(visual, Vector3(0.26, 0.26, 0.28), Vector3(0, 1.6, 0.08), Color(0.9, 0.9, 0.9))
	add_child(cam)
	_make_controls()

func _box(parent: Node3D, size: Vector3, pos: Vector3, color: Color) -> void:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	mesh.material = material
	node.mesh = mesh
	node.position = pos
	parent.add_child(node)

func _make_controls() -> void:
	var ui := CanvasLayer.new()
	add_child(ui)
	var screen := get_viewport().get_visible_rect().size
	var specs := {
		"left": [Rect2(0.03, 0.68, 0.12, 0.26), "<"],
		"right": [Rect2(0.17, 0.68, 0.12, 0.26), ">"],
		"front": [Rect2(0.58, 0.68, 0.12, 0.26), "FRONT\nBRAKE"],
		"rear": [Rect2(0.72, 0.68, 0.12, 0.26), "REAR\nBRAKE"],
		"gas": [Rect2(0.86, 0.5, 0.11, 0.44), "GAS"],
		"road": [Rect2(0.8, 0.04, 0.17, 0.12), "ROAD"],
	}
	for key in specs:
		var f: Rect2 = specs[key][0]
		var r := Rect2(f.position * screen, f.size * screen)
		var panel := ColorRect.new()
		panel.position = r.position
		panel.size = r.size
		panel.color = Color(0, 0, 0, 0.35)
		var label := Label.new()
		label.text = specs[key][1]
		label.size = r.size
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", 36)
		panel.add_child(label)
		ui.add_child(panel)
		zones[key] = r
	hud.position = Vector2(30, 20)
	hud.add_theme_font_size_override("font_size", 40)
	ui.add_child(hud)

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			fingers[event.index] = event.position
			if zones["road"].has_point(event.position):
				grip_index = (grip_index + 1) % grips.size()
		else:
			fingers.erase(event.index)
	elif event is InputEventScreenDrag:
		fingers[event.index] = event.position

func _held(key: String) -> float:
	for point in fingers.values():
		if zones[key].has_point(point):
			return 1.0
	return 0.0

func _physics_process(delta: float) -> void:
	var state = bike.get_state()
	var grip = grips[grip_index][1]
	if absf(state.y) > 5.0:
		grip *= 0.6
	var lean = (_held("right") - _held("left")) * 0.6
	bike.step(_held("gas"), _held("front"), _held("rear"), lean, delta, grip)
	state = bike.get_state()
	if state.crashed:
		crash_time += delta
		if crash_time > 2.0 and bike.recover():
			crash_time = 0.0
	visual.position = Vector3(state.y, 0, -state.x)
	visual.rotation = Vector3(0, -state.heading, -1.4 if state.crashed else -state.lean)
	road.position.z = snappedf(visual.position.z, 8.0)
	ground.position = Vector3(visual.position.x, 0, visual.position.z)
	var back := Vector3(-sin(state.heading), 0, cos(state.heading))
	cam.position = visual.position + back * 4.5 + Vector3(0, 2.2, 0)
	cam.look_at(visual.position + Vector3(0, 0.9, 0))
	hud.text = "%d km/h   gear %d   %d rpm\nRoad: %s%s" % [roundi(state.speed * 3.6), state.gear, roundi(state.rpm), grips[grip_index][0], "   CRASHED" if state.crashed else ""]
