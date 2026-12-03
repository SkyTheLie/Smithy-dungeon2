extends SceneTree
## Screenshot of every floor trap (floors.json hazard_types) side by side on a stone floor, seen
## from about the player's eye height, for checking the trap pictures by eye (not a test).
## Run with a window: -s assets/_reference/map_tools/shot_traps.gd -- <out folder>

const KINDS: Array[String] = ["lava", "embers", "acid", "poison", "spikes", "ice_spikes", "snare",
		"flame_vent", "ember_crack", "ice_floor", "player_spikes", "hidden_spikes"]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "user://"
	root.size = Vector2i(1280, 720)
	var file := FileAccess.open("res://data/floors.json", FileAccess.READ)
	var types: Dictionary = (JSON.parse_string(file.get_as_text()) as Dictionary)["hazard_types"]
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.05, 0.04, 0.05)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.8, 0.75, 0.7)
	env.environment.ambient_light_energy = 0.9
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-60, 30, 0)
	sun.light_energy = 0.8
	world.add_child(sun)
	var floor := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(30, 20)
	floor.mesh = plane
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color(0.32, 0.3, 0.28)
	floor.material_override = floor_mat
	world.add_child(floor)
	var hazard_script: Script = load("res://scenes/objects/hazard.gd")
	for i in KINDS.size():
		var hazard: Node3D = hazard_script.new()
		hazard.call("setup", KINDS[i], types[KINDS[i]], 1.6, 9.9)
		hazard.position = Vector3((i % 6) * 2.2 - 5.5, 0, -2.5 - (i / 6) * 2.6)
		world.add_child(hazard)
	var camera := Camera3D.new()
	camera.position = Vector3(0, 3.2, 3.2)
	camera.rotation_degrees = Vector3(-38, 0, 0)
	camera.fov = 70
	world.add_child(camera)
	camera.make_current()
	await create_timer(1.0).timeout
	root.get_texture().get_image().save_png(out + "/traps.png")
	print("saved ", out + "/traps.png")
	quit()
