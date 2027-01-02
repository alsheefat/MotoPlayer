extends SceneTree
# CI check: barriers hold, traffic keeps its lanes without overlapping, and can hit the bike.

const DT := 1.0 / 60.0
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
	frames += 1
	if frames == 3 and scene != null:
		var barriers := _barriers()
		var traffic := _traffic()
		quit(0 if barriers and traffic else 1)
	return false

func _barriers() -> bool:
	scene.settings["traffic"] = 0
	scene.start_ride()
	var bike = scene.ride.bike
	var widest := 0.0
	for i in 900:
		bike.step(1.0, 0.0, 0.0, 0.6 if i > 200 else 0.0, DT, 1.0)
		bike.keep_on_road(scene.ride.HALF, DT)
		widest = maxf(widest, absf(bike.get_state().y))
	scene.ride._physics_process(DT)
	scene.end_ride()
	print("smoke: widest ", widest)
	return widest > 5.0 and widest < 7.61

func _traffic() -> bool:
	scene.settings["traffic"] = 3
	scene.start_ride()
	var bike = scene.ride.bike
	bike.set_traffic(28, 7)
	var overlaps := 0
	var strays := 0
	var hits := 0
	for i in 3600:
		var state = bike.get_state()
		bike.step(1.0, 0.0, 0.0, 0.3 if state.y < 1.5 and i < 600 else 0.0, DT, 1.0)
		bike.keep_on_road(scene.ride.HALF, DT)
		if bike.step_traffic(DT):
			hits += 1
		var d: PackedFloat32Array = bike.get_traffic()
		for a in range(0, d.size(), 4):
			if absf(d[a + 1]) > 5.26:
				strays += 1
			for b in range(a + 4, d.size(), 4):
				var reach := (8.0 if d[a + 3] > 0.5 else 4.2) / 2 + (8.0 if d[b + 3] > 0.5 else 4.2) / 2
				if absf(d[a + 1] - d[b + 1]) < 1.5 and absf(d[a] - d[b]) < reach - 0.5:
					overlaps += 1
	print("smoke: overlaps ", overlaps, " strays ", strays, " hits ", hits)
	return overlaps == 0 and strays == 0 and hits > 0
