extends SceneTree
# CI screenshots of one frozen scene at each graphics level, with render counts.

var scene: Node
var frames := 0
var stats := ""

func _initialize() -> void:
	scene = load("res://main.tscn").instantiate()
	root.add_child(scene)

func _process(_delta: float) -> bool:
	frames += 1
	if frames == 3:
		scene.start_ride()
		scene.ride.bike.set_traffic(16, 7)
		for i in 420:
			scene.ride.bike.step(0.7, 0.0, 0.0, 0.0, 1.0 / 60.0, 1.0)
			scene.ride.bike.step_traffic(1.0 / 60.0)
	if frames == 30:
		scene.ride.paused = true
	var folder := OS.get_environment("SHOTS")
	for level in 2:
		if frames == 35 + level * 20:
			scene.ride.get_children().back().set_level(level)
		if frames == 50 + level * 20:
			root.get_texture().get_image().save_png("%s/level%d.png" % [folder, level])
			stats += "Level %d: %d draw calls, %d primitives\n" % [level,
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)]
	if frames > 75:
		FileAccess.open(folder + "/stats.txt", FileAccess.WRITE).store_string(stats)
		return true
	return false
