extends SceneTree
# CI check: menu loads, a ride starts, the bike moves and stays between the barriers.

var scene: Node
var frames := 0
var widest := 0.0
var fastest := 0.0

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
	if frames == 2:
		scene.start_ride()
		scene.ride.set_physics_process(false)
	if frames <= 2:
		return false
	var bike = scene.ride.bike
	bike.step(1.0, 0.0, 0.0, 0.6 if frames > 200 else 0.0, 1.0 / 60.0, 1.0)
	bike.keep_on_road(scene.ride.HALF, 1.0 / 60.0)
	var state = bike.get_state()
	widest = maxf(widest, absf(state.y))
	fastest = maxf(fastest, state.speed)
	if frames > 900:
		scene.ride._physics_process(1.0 / 60.0)
		print("smoke: fastest ", fastest, " widest ", widest)
		quit(0 if fastest > 5.0 and widest > 5.0 and widest < 7.61 else 1)
	return false
