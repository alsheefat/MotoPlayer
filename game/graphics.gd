extends Node3D
# Central graphics configuration.
# LEVEL 0: the test-build-3 look. LEVEL 1: city avenue. Levels 2-9 are not built yet.

const CHUNK := 60.0
const WALLS := [Color(0.72, 0.62, 0.5), Color(0.62, 0.3, 0.22), Color(0.8, 0.78, 0.72), Color(0.42, 0.52, 0.56), Color(0.76, 0.66, 0.36)]
const SIGNS := [Color(0.75, 0.12, 0.1), Color(0.08, 0.4, 0.3), Color(0.9, 0.62, 0.05), Color(0.1, 0.25, 0.6)]
var level := 1
var city := Node3D.new()
var mesh := BoxMesh.new()

func _ready() -> void:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	mesh.material = material
	add_child(city)
	var variants := []
	for v in 4:
		var data := _build(v)
		variants.append([_multi(data[0]), _multi(data[1])])
	for k in 14:
		for detail in 2:
			var node := MultiMeshInstance3D.new()
			node.multimesh = variants[k % 4][detail]
			node.position.z = 300.0 - CHUNK * k
			if detail == 1:
				node.visibility_range_end = 170.0
			city.add_child(node)
	set_level(level)

func set_level(value: int) -> void:
	level = clampi(value, 0, 1)
	city.visible = level >= 1
	for node in get_parent().get_children():
		if node is WorldEnvironment:
			node.environment.fog_enabled = level >= 1
			node.environment.fog_light_color = Color(0.66, 0.74, 0.84)
			node.environment.fog_density = 0.004

func _unhandled_key_input(event: InputEvent) -> void:
	if event.pressed and (event.keycode == KEY_0 or event.keycode == KEY_1):
		set_level(event.keycode - KEY_0)

func _process(_delta: float) -> void:
	city.position.z = floorf(get_parent().visual.position.z / 240.0) * 240.0

func _multi(list: Array) -> MultiMesh:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	multi.mesh = mesh
	multi.instance_count = list.size()
	for i in list.size():
		multi.set_instance_transform(i, list[i][0])
		multi.set_instance_color(i, list[i][1])
	return multi

func _add(list: Array, size: Vector3, pos: Vector3, color: Color) -> void:
	list.append([Transform3D(Basis.from_scale(size), pos), color])

# Returns [always visible, near detail only] for one 60 m stretch.
func _build(variant: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 100 + variant
	var mid := []
	var near := []
	for side in [-1.0, 1.0]:
		_add(mid, Vector3(4.6, 0.2, 60), Vector3(side * 10.6, 0, 0), Color(0.56, 0.55, 0.52))
		_add(mid, Vector3(14, 0.1, 60), Vector3(side * 19.8, -0.07, 0), Color(0.4, 0.4, 0.39))
		var z := -30.0
		while z < 29.0:
			var width := minf(rng.randf_range(9, 16), 30.0 - z)
			var height := rng.randf_range(8, 24)
			var wall: Color = WALLS[rng.randi() % WALLS.size()]
			var centre := z + width / 2
			_add(mid, Vector3(8, height, width - 0.5), Vector3(side * 17, height / 2, centre), wall)
			_add(mid, Vector3(8.4, 0.5, width - 0.3), Vector3(side * 17, height, centre), wall.darkened(0.35))
			_add(near, Vector3(0.12, 2.5, width - 1.6), Vector3(side * 12.95, 1.4, centre), Color(0.08, 0.13, 0.17))
			_add(near, Vector3(1.0, 0.45, width - 1.2), Vector3(side * 12.5, 3.1, centre), SIGNS[rng.randi() % SIGNS.size()])
			var y := 4.7
			while y < height - 1.4:
				var wz := z + 1.6
				while wz < z + width - 1.2:
					_add(near, Vector3(0.14, 1.6, 1.3), Vector3(side * 12.95, y, wz), Color(0.85, 0.85, 0.82))
					_add(near, Vector3(0.16, 1.4, 1.1), Vector3(side * 12.94, y, wz), Color(0.14, 0.24, 0.34))
					wz += 2.4
				if rng.randf() < 0.4:
					_add(near, Vector3(1.0, 0.14, width - 2.4), Vector3(side * 12.5, y - 0.95, centre), wall.darkened(0.2))
					_add(near, Vector3(0.08, 0.1, width - 2.4), Vector3(side * 12.05, y - 0.15, centre), Color(0.15, 0.15, 0.17))
				y += 3.0
			z += width
		for i in 2:
			var lz := -15.0 + 30.0 * i
			_add(mid, Vector3(0.18, 7, 0.18), Vector3(side * 9.0, 3.5, lz), Color(0.3, 0.31, 0.33))
			_add(near, Vector3(1.5, 0.12, 0.12), Vector3(side * 8.3, 7, lz), Color(0.3, 0.31, 0.33))
			_add(near, Vector3(0.55, 0.2, 0.32), Vector3(side * 7.6, 6.95, lz), Color(0.95, 0.92, 0.75))
		for i in 4:
			var tz := -22.0 + 15.0 * i
			_add(mid, Vector3(0.25, 2.4, 0.25), Vector3(side * 10.2, 1.2, tz), Color(0.3, 0.2, 0.12))
			_add(mid, Vector3(1.7, 1.4, 1.7), Vector3(side * 10.2, 3.0, tz), Color(0.15, 0.36, 0.13))
			_add(near, Vector3(1.1, 0.9, 1.1), Vector3(side * 10.4, 4.0, tz + 0.2), Color(0.22, 0.46, 0.17))
		_add(near, Vector3(0.55, 0.5, 1.8), Vector3(side * 11.8, 0.35, rng.randf_range(-25, 25)), Color(0.4, 0.25, 0.12))
		var tall := rng.randf_range(28, 55)
		_add(mid, Vector3(10, tall, 20), Vector3(side * rng.randf_range(36, 55), tall / 2, rng.randf_range(-15, 15)), Color(0.45, 0.52, 0.62))
	if variant == 0:  # overhead road sign
		for side in [-1.0, 1.0]:
			_add(mid, Vector3(0.3, 6.5, 0.3), Vector3(side * 8.6, 3.25, 0), Color(0.5, 0.52, 0.55))
		_add(mid, Vector3(17.4, 0.25, 0.25), Vector3(0, 6.4, 0), Color(0.5, 0.52, 0.55))
		_add(mid, Vector3(5, 1.6, 0.15), Vector3(3.5, 6.4, 0.2), Color(0.03, 0.32, 0.18))
		_add(near, Vector3(3.6, 0.18, 0.05), Vector3(3.5, 6.7, 0.3), Color.WHITE)
		_add(near, Vector3(2.6, 0.18, 0.05), Vector3(3.5, 6.15, 0.3), Color.WHITE)
	if variant == 2:  # overpass
		_add(mid, Vector3(25, 0.9, 7), Vector3(0, 7.6, 0), Color(0.52, 0.51, 0.49))
		for side in [-1.0, 1.0]:
			_add(mid, Vector3(1.0, 7.2, 1.6), Vector3(side * 9.4, 3.6, 0), Color(0.5, 0.49, 0.47))
			_add(mid, Vector3(25, 0.8, 0.3), Vector3(0, 8.4, side * 3.4), Color(0.62, 0.6, 0.57))
	return [mid, near]
