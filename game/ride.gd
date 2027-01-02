extends Node3D
# Free ride on a straight four-lane road. Shapes are temporary placeholders.

signal exit_requested
const HALF := 7.6
var settings := {}
var bike = ClassDB.instantiate("MotoBike")
var visual := Node3D.new()
var rider := Node3D.new()
var marks := Node3D.new()
var fixed := Node3D.new()
var cam := Camera3D.new()
var ui := CanvasLayer.new()
var hud := Label.new()
var menu := VBoxContainer.new()
var horn := AudioStreamPlayer.new()
var buttons := {}
var fingers := {}
var throttle := 0.0
var crash_time := 0.0
var first_person := false
var paused := false

func _ready() -> void:
	bike.set_automatic(settings.get("gearbox", 0) == 0)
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
	add_child(fixed)
	add_child(marks)
	_box(fixed, Vector3(600, 0.1, 800), Vector3(0, -0.15, 0), Color(0.25, 0.4, 0.2))
	_box(fixed, Vector3(16, 0.1, 800), Vector3(0, -0.05, 0), Color(0.15, 0.15, 0.16))
	for side in [-1.0, 1.0]:
		_box(fixed, Vector3(0.15, 0.02, 800), Vector3(side * 7.0, 0.01, 0), Color.WHITE)
		_box(fixed, Vector3(0.12, 0.3, 800), Vector3(side * 8.0, 0.65, 0), Color(0.7, 0.72, 0.75))
	for i in range(-30, 31):
		var z := i * 12.0
		for x in [-3.5, 0.0, 3.5]:
			_box(marks, Vector3(0.15, 0.02, 5), Vector3(x, 0.01, z), Color.WHITE)
		for x in [-8.05, 8.05]:
			_box(marks, Vector3(0.15, 0.8, 0.15), Vector3(x, 0.4, z), Color(0.5, 0.5, 0.52))
	add_child(visual)
	for z in [-0.6, 0.6]:
		_box(visual, Vector3(0.12, 0.56, 0.56), Vector3(0, 0.28, z), Color(0.05, 0.05, 0.05))
	_box(visual, Vector3(0.28, 0.3, 1.1), Vector3(0, 0.62, 0), Color(0.75, 0.05, 0.05))
	_box(visual, Vector3(0.7, 0.06, 0.06), Vector3(0, 1.0, -0.45), Color(0.7, 0.7, 0.72))
	visual.add_child(rider)
	_box(rider, Vector3(0.4, 0.6, 0.28), Vector3(0, 1.15, 0.15), Color(0.1, 0.15, 0.3))
	_box(rider, Vector3(0.26, 0.26, 0.28), Vector3(0, 1.6, 0.08), Color(0.9, 0.9, 0.9))
	add_child(cam)
	add_child(ui)
	_make_controls()
	_make_horn()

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

func _button(key: String, text: String, x: float, y: float, r: float, color: String) -> void:
	var screen := get_viewport().get_visible_rect().size
	var radius := r * screen.y
	var center := Vector2(x * screen.x, y * screen.y)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.06, 0.08, 0.55)
	style.border_color = Color(color)
	style.set_border_width_all(6)
	style.set_corner_radius_all(int(radius))
	var panel := Panel.new()
	panel.position = center - Vector2.ONE * radius
	panel.size = Vector2.ONE * radius * 2
	panel.add_theme_stylebox_override("panel", style)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var label := Label.new()
	label.text = text
	label.size = panel.size
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 30)
	panel.add_child(label)
	ui.add_child(panel)
	buttons[key] = [center, radius, panel]

func _make_controls() -> void:
	_button("front", "FRONT\nBRAKE", 0.09, 0.76, 0.14, "e0362c")
	_button("rear", "REAR\nBRAKE", 0.24, 0.84, 0.12, "e0362c")
	_button("gas", "THROTTLE", 0.89, 0.74, 0.18, "ffb000")
	_button("horn", "HORN", 0.74, 0.86, 0.09, "e8e6df")
	_button("cam", "CAM", 0.94, 0.12, 0.08, "e8e6df")
	_button("pause", "II", 0.5, 0.09, 0.065, "e8e6df")
	if settings.get("gearbox", 0) == 1:
		_button("down", "GEAR -", 0.08, 0.46, 0.09, "5aa9ff")
		_button("up", "GEAR +", 0.92, 0.42, 0.09, "49d17d")
	if settings.get("steering", 0) == 1:
		_button("left", "<", 0.4, 0.85, 0.11, "e8e6df")
		_button("right", ">", 0.57, 0.85, 0.11, "e8e6df")
	hud.position = Vector2(30, 20)
	hud.add_theme_font_size_override("font_size", 40)
	ui.add_child(hud)
	menu.position = get_viewport().get_visible_rect().size / 2 - Vector2(200, 100)
	for row in [["Resume", _pause.bind(false)], ["Main menu", func(): exit_requested.emit()]]:
		var button := Button.new()
		button.text = row[0]
		button.custom_minimum_size = Vector2(400, 90)
		button.add_theme_font_size_override("font_size", 36)
		button.pressed.connect(row[1])
		menu.add_child(button)
	menu.visible = false
	ui.add_child(menu)

func _make_horn() -> void:
	var data := PackedByteArray()
	for i in 22050:
		data.append(40 if (i * 840 / 22050) % 2 == 0 else 216)
	var wave := AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_8_BITS
	wave.mix_rate = 22050
	wave.data = data
	wave.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wave.loop_end = 22050
	horn.stream = wave
	add_child(horn)

func _pause(on: bool) -> void:
	paused = on
	menu.visible = on
	fingers.clear()
	horn.stop()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_pause(true)

func _hit(key: String, point: Vector2) -> bool:
	return buttons.has(key) and point.distance_to(buttons[key][0]) <= buttons[key][1]

func _input(event: InputEvent) -> void:
	if paused:
		return
	if event is InputEventScreenTouch:
		if not event.pressed:
			fingers.erase(event.index)
			return
		fingers[event.index] = event.position
		if _hit("up", event.position):
			bike.shift_up()
		if _hit("down", event.position):
			bike.shift_down()
		if _hit("cam", event.position):
			first_person = not first_person
			rider.visible = not first_person
		if _hit("pause", event.position):
			_pause(true)
	elif event is InputEventScreenDrag:
		fingers[event.index] = event.position

func _held(key: String) -> float:
	for point in fingers.values():
		if _hit(key, point):
			return 1.0
	return 0.0

func _steer() -> float:
	if settings.get("steering", 0) == 1:
		return _held("right") - _held("left")
	var sensitivity: float = [0.7, 1.0, 1.4][settings.get("sensitivity", 1)]
	var direction := -1.0 if settings.get("invert tilt", 0) == 1 else 1.0
	return clampf(Input.get_gravity().x / 4.0 * sensitivity * direction, -1.0, 1.0)

func _physics_process(delta: float) -> void:
	if paused:
		return
	for key in buttons:
		buttons[key][2].modulate = Color(1.7, 1.7, 1.7) if _held(key) > 0 else Color.WHITE
	if _held("horn") > 0:
		if not horn.playing:
			horn.play()
	else:
		horn.stop()
	throttle = move_toward(throttle, _held("gas"), 4.0 * delta)
	var grip: float = [1.0, 0.6, 0.25][settings.get("road", 0)]
	bike.step(throttle, _held("front"), _held("rear"), _steer() * 0.6, delta, grip)
	bike.keep_on_road(HALF, delta)
	var state = bike.get_state()
	if state.crashed:
		crash_time += delta
		if crash_time > 2.0 and bike.recover():
			crash_time = 0.0
	visual.position = Vector3(state.y, 0, -state.x)
	visual.rotation = Vector3(0, -state.heading, -1.4 if state.crashed else -state.lean)
	marks.position.z = snappedf(visual.position.z, 12.0)
	fixed.position.z = visual.position.z
	var forward := Vector3(sin(state.heading), 0, -cos(state.heading))
	if first_person:
		cam.position = visual.position + Vector3(0, 1.45, 0)
		cam.look_at(cam.position + forward * 10 - Vector3(0, 1.0, 0))
		cam.rotation.z = -state.lean * 0.5
	else:
		cam.position = visual.position - forward * 4.5 + Vector3(0, 2.2, 0)
		cam.look_at(visual.position + Vector3(0, 0.9, 0))
	hud.text = "%d km/h   gear %d   %d rpm%s" % [roundi(state.speed * 3.6), state.gear, roundi(state.rpm), "   CRASHED" if state.crashed else ""]
