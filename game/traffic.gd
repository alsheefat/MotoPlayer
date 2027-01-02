extends Node3D
# Draws the vehicles simulated in C++. Boxes are temporary placeholders.

const COLORS := [Color(0.8, 0.8, 0.82), Color(0.1, 0.25, 0.6), Color(0.15, 0.15, 0.17), Color(0.6, 0.1, 0.08), Color(0.85, 0.6, 0.1)]
var cars: Array[Node3D] = []

func _physics_process(delta: float) -> void:
	var ride = get_parent()
	if ride.paused:
		return
	ride.bike.step_traffic(delta)
	var data: PackedFloat32Array = ride.bike.get_traffic()
	while cars.size() < data.size() / 4:
		cars.append(_make(data[cars.size() * 4 + 3] > 0.5, COLORS[cars.size() % COLORS.size()]))
	for i in cars.size():
		cars[i].position = Vector3(data[i * 4 + 1], 0, -data[i * 4])

func _make(truck: bool, color: Color) -> Node3D:
	var car := Node3D.new()
	add_child(car)
	var ride = get_parent()
	if truck:
		ride._box(car, Vector3(2.4, 2.4, 5.8), Vector3(0, 1.8, 1.1), color)
		ride._box(car, Vector3(2.3, 2.0, 1.9), Vector3(0, 1.6, -3.0), Color(0.75, 0.75, 0.78))
		ride._box(car, Vector3(2.2, 0.6, 7.6), Vector3(0, 0.4, 0), Color(0.05, 0.05, 0.05))
	else:
		ride._box(car, Vector3(1.8, 0.65, 4.2), Vector3(0, 0.75, 0), color)
		ride._box(car, Vector3(1.6, 0.55, 2.1), Vector3(0, 1.35, 0.25), Color(0.12, 0.18, 0.24))
		ride._box(car, Vector3(1.85, 0.45, 3.4), Vector3(0, 0.25, 0), Color(0.05, 0.05, 0.05))
	for x in [-0.7, 0.7]:
		ride._box(car, Vector3(0.35, 0.18, 0.08), Vector3(x, 0.8, 3.86 if truck else 2.12), Color(0.9, 0.05, 0.02))
	return car
