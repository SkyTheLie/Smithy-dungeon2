extends SceneTree
## Screenshots of the title screen for checking it by eye (not a test): the cave outside, the walk
## in, the cave hall with the targets, an arrow in flight and stuck.
## Run with a window (bg_godot.sh): -s assets/_reference/map_tools/shot_title.gd -- <out folder>


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "user://"
	root.size = Vector2i(1280, 720)
	(load("res://scenes/ui/main_menu/main_menu.gd") as Script).set("slot_chosen", true)
	(load("res://scripts/core/language.gd") as Script).call("set_current", "de")
	var menu: Node = (load("res://scenes/ui/main_menu/main_menu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	current_scene = menu
	await create_timer(2.5).timeout
	_shot(out + "/1_outside.png")
	var backdrop: Node = menu.get_node("Backdrop")
	backdrop.call("enter")
	await create_timer(0.9).timeout
	_shot(out + "/2_walking.png")
	await create_timer(2.6).timeout
	_shot(out + "/3_menu.png")
	(menu.get_node("%SettingsButton") as Button).pressed.emit()
	await create_timer(0.15).timeout
	_shot(out + "/4_flying.png")
	await create_timer(0.3).timeout
	_shot(out + "/5_hit.png")
	# The coin at the top of its flight, with the flies around Egon.
	backdrop.call("_flip_coin", 0.5)
	await process_frame
	await process_frame
	_shot(out + "/6_coin.png")
	quit()


func _shot(path: String) -> void:
	root.get_texture().get_image().save_png(path)
	print("saved ", path)
