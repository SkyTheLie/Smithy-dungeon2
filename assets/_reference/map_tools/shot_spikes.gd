extends SceneTree
## Screenshot of the spike traps with their spikes up, a spike stone and Moppel, from about the
## player's eye height, for checking the pictures by eye (not a test).
## Run with a window (in the background):
##   sh assets/_reference/map_tools/bg_godot.sh -s assets/_reference/map_tools/shot_spikes.gd -- <out folder>

## Trap kind and the time offset at which its spikes are up one second later (cycle [down, up]).
const KINDS: Array = [["spikes", 0.9], ["ice_spikes", 0.7], ["hidden_spikes", 1.3]]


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
		var kind: String = KINDS[i][0]
		var hazard: Node3D = hazard_script.new()
		hazard.call("setup", kind, types[kind], 1.6, float(KINDS[i][1]))
		hazard.position = Vector3(i * 2.4 - 2.4, 0, -1.5)
		world.add_child(hazard)
	var stone: Node3D = (load("res://scenes/objects/spike_stone.gd") as Script).new()
	stone.set("texture_path", "res://assets/sprites/rocks/coal_rock.png")
	stone.position = Vector3(-1.8, 0, 1.0)
	world.add_child(stone)
	var stone_two: Node3D = (load("res://scenes/objects/spike_stone.gd") as Script).new()
	stone_two.set("texture_path", "res://assets/sprites/rocks/copper_rock.png")
	stone_two.position = Vector3(3.0, 0, -4.0)
	world.add_child(stone_two)
	var moppel: Node3D = (load("res://scenes/actors/fat_companion.gd") as Script).new()
	world.add_child(moppel)
	moppel.global_position = Vector3(1.2, 1.2, 1.2)
	var camera := Camera3D.new()
	camera.position = Vector3(0, 1.6, 4.4)
	camera.rotation_degrees = Vector3(-18, 0, 0)
	camera.fov = 70
	world.add_child(camera)
	camera.make_current()
	await create_timer(1.0).timeout
	root.get_texture().get_image().save_png(out + "/spikes.png")
	print("saved ", out + "/spikes.png")
	quit()
