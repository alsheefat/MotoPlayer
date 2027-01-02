extends Node
# Swaps the placeholder box bike for the C50 model and spins its wheels.

const PATH := "res://models/c50.glb"
var wheels: Array = []

func _ready() -> void:
	if not ResourceLoader.exists(PATH):
		return
	var ride = get_parent()
	for part in ride.visual.get_children():
		if part != ride.rider:
			part.visible = false
	var model = load(PATH).instantiate()
	ride.visual.add_child(model)
	ride.rider.position.z += 0.2
	for wheel in ["wheel_rear", "wheel_front"]:
		var node = model.find_child(wheel, true, false)
		if node:
			wheels.append(node)

func _physics_process(delta: float) -> void:
	var ride = get_parent()
	if ride.paused:
		return
	var speed = ride.bike.get_state().speed
	for wheel in wheels:
		wheel.rotate_x(-speed / 0.29 * delta)
