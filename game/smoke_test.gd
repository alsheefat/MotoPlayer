extends SceneTree
# CI check: the extension loads, the main scene runs and the bike moves.

var scene: Node
var frames := 0

func _initialize() -> void:
	if not ClassDB.class_exists("MotoBike"):
		printerr("MotoBike extension did not load")
		quit(1)
		return
	scene = load("res://main.tscn").instantiate()
	root.add_child(scene)

func _process(_delta: float) -> bool:
	if scene == null:
		return false
	frames += 1
	scene.bike.step(1.0, 0.0, 0.0, 0.0, 1.0 / 60.0, 1.0)
	if frames > 300:
		var speed = scene.bike.get_state().speed
		print("smoke test speed m/s: ", speed)
		quit(0 if speed > 5.0 else 1)
	return false
