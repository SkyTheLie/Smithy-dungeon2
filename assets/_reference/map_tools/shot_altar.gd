extends SceneTree
## Screenshot of the Blutaltar (BloodAltar) from the player's eye height, for checking it by eye
## (not a test).
## Run with a window (in the background):
##   sh assets/_reference/map_tools/bg_godot.sh -s assets/_reference/map_tools/shot_altar.gd -- <out folder>

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "user://"
	root.size = Vector2i(1280, 720)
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
	var altar: Node3D = (load("res://scenes/objects/blood_altar.gd") as Script).new()
	world.add_child(altar)
	altar.call("set_fill", 0.5, 0.7, 0.6)
	var camera := Camera3D.new()
	camera.position = Vector3(0.5, 1.4, 3.4)
	camera.rotation_degrees = Vector3(-12, 0, 0)
	camera.fov = 70
	world.add_child(camera)
	camera.make_current()
	await create_timer(1.0).timeout
	root.get_texture().get_image().save_png(out + "/altar.png")
	print("saved ", out + "/altar.png")
	quit()
