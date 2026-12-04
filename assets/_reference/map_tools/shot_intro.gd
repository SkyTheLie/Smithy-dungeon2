extends SceneTree
## Screenshot of the intro stage (Egon, his stall, the rock wall, the glowing path) once it is
## light, for checking it by eye (not a test).
## Run with a window (bg_godot.sh): -s assets/_reference/map_tools/shot_intro.gd -- <out folder>


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "user://"
	root.size = Vector2i(1280, 720)
	(load("res://scripts/core/language.gd") as Script).call("set_current", "de")
	var intro: Control = (load("res://scenes/story/intro.gd") as Script).new()
	intro.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(intro)
	current_scene = intro
	await create_timer(2.2).timeout
	root.get_texture().get_image().save_png(out + "/intro.png")
	print("saved ", out + "/intro.png")
	quit()
