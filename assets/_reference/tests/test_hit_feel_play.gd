extends "res://assets/_reference/_lib/base_test.gd"
## Hit feel (HitFeel, player.json "feel"): a kill freezes the game for a moment (Engine.time_scale),
## then it runs on; the setting switches it and the shaking off; the player's view shakes when hit;
## coins one after another sound higher; loot close by flies to the player.

var scene: Node
var dungeon: Node
var player: Node3D
var run_state: Object


func run() -> void:
	var feel: Script = script("res://scripts/systems/hit_feel.gd")
	var layout: Script = script("res://scripts/core/window_layout.gd")
	layout.call("set_setting", "ui", "hit_feel", true)
	var game: Node = root.get_node("Game")
	script("res://scripts/core/content.gd").set("active_dungeon", "")
	run_state = script("res://scripts/systems/run_state.gd").new(5)
	game.set("run", run_state)
	scene = (load("res://scenes/run/run.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	await physics_frame
	await physics_frame
	dungeon = scene.get_node("%Dungeon")
	player = scene.get_node("%Player") as Node3D
	var room: Node3D = dungeon.call("get_room", dungeon.get("current_cell"))

	# A kill freezes the game for a moment, then it runs on.
	var rat: Node3D = dungeon.call("spawn_enemy", "rat", room.global_position + Vector3(2.0, 0, 0))
	await physics_frame
	rat.call("take_damage", 999.0, Vector3.ZERO, false)
	check(Engine.time_scale < 0.5, "a kill freezes the game for a moment")
	check(await wait_until(func() -> bool: return is_equal_approx(Engine.time_scale, 1.0), 1.0), "then it runs on")

	# Setting off: no freeze, no shaking.
	layout.call("set_setting", "ui", "hit_feel", false)
	var rat2: Node3D = dungeon.call("spawn_enemy", "rat", room.global_position + Vector3(2.0, 0, 1.0))
	await physics_frame
	rat2.call("take_damage", 999.0, Vector3.ZERO, false)
	check(is_equal_approx(Engine.time_scale, 1.0), "setting off: no freeze")
	player.call("shake", 1.0)
	check(float(player.get("_shake_left")) <= 0.0, "setting off: the view stays still")
	layout.call("set_setting", "ui", "hit_feel", true)

	# Hit: the view shakes.
	player.set("invulnerable", 0.0)
	player.call("take_hit", 1)
	check(float(player.get("_shake_left")) > 0.0, "a hit shakes the view")

	# Coins one after another sound higher.
	var first: float = feel.call("coin_pitch")
	var second: float = feel.call("coin_pitch")
	check(second > first, "the next coin sounds higher")

	# Loot close by flies to the player.
	player.global_position = room.global_position
	player.set("invulnerable", 999.0)
	var pickup: Node3D = dungeon.call("drop_gold", room, room.global_position + Vector3(1.2, 0, 0), 3)
	var gold_before: int = int(run_state.get("coins"))
	# After its short pause (0.4 s) it flies the last metre and is taken.
	check(await wait_until(func() -> bool: return int(run_state.get("coins")) > gold_before, 2.0), "loot close by flies to the player")
