extends SceneTree
## Screenshot of the real sacrifice room of floor 1 in the run scene (the player stands before the
## Blutaltar, the bowl and the basket half full), to check how it looks with the room's own light
## (not a test).
## Run with a window (bg_godot.sh): -s assets/_reference/map_tools/shot_altar_room.gd -- <out folder>


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "user://"
	root.size = Vector2i(1280, 720)
	var game: Node = root.get_node("Game")
	(load("res://scripts/core/content.gd") as Script).set("active_dungeon", "")
	var run_state: Object = (load("res://scripts/systems/run_state.gd") as Script).new(5)
	game.set("run", run_state)
	var scene: Node = (load("res://scenes/run/run.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	await physics_frame
	await physics_frame
	var dungeon: Node = scene.get_node("%Dungeon")
	var player: Node3D = scene.get_node("%Player") as Node3D
	var cell: Vector2i = (dungeon.get("layout") as Object).call("cell_of", "sacrifice")
	dungeon.call("teleport_to_cell", cell)
	await physics_frame
	var extra: Object = dungeon.get("extra_rooms")
	var altar: Node3D = extra.get("altar")
	altar.call("set_fill", 0.5, 0.6, 0.55)
	player.global_position = altar.global_position + Vector3(0.3, player.global_position.y, 3.2)
	player.rotation.y = 0.0
	await create_timer(1.5).timeout
	root.get_texture().get_image().save_png(out + "/altar_room.png")
	print("saved ", out + "/altar_room.png")
	quit()
