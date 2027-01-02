extends Node
# Swaps the placeholder box bike for the C50 model when the file is present.

const PATH := "res://models/c50.glb"

func _ready() -> void:
	if not ResourceLoader.exists(PATH):
		return
	var ride = get_parent()
	for part in ride.visual.get_children():
		if part != ride.rider:
			part.visible = false
	ride.visual.add_child(load(PATH).instantiate())
	ride.rider.position.z += 0.2
