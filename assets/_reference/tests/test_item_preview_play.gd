extends "res://assets/_reference/_lib/base_test.gd"
## Item pedestals tell what the item does: near one (Pedestal.INFO_DISTANCE) its name and
## description float above it, and the HUD values list (StatList) shows the differences the item
## would make (green +, extra rows for hearts); nothing is taken by looking. Walking away hides
## both again.

var scene: Node
var dungeon: Node
var player: Node3D
var run_state: Object


func run() -> void:
	var game: Node = root.get_node("Game")
	run_state = script("res://scripts/systems/run_state.gd").new(11)
	game.set("run", run_state)
	scene = (load("res://scenes/run/run.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	await physics_frame
	await physics_frame
	dungeon = scene.get_node("%Dungeon")
	player = scene.get_node("%Player") as Node3D
	var hud: Node = scene.get_node("HUD")
	var list: Control = hud.call("get_stat_list")
	check(list != null and list.visible, "the values list is in the HUD")

	# Goldamulett: a heart more, more luck.
	var room: Node3D = (dungeon.get("rooms") as Dictionary)[dungeon.get("current_cell")]
	var pedestal: Node3D = script("res://scenes/objects/pedestal.gd").new()
	pedestal.call("setup", "goldamulett", "", 0, run_state, player)
	room.add_child(pedestal)
	pedestal.global_position = player.global_position + Vector3(1.8, 0, 0)
	var items_before: int = (run_state.get("items") as Array).size()
	check(await wait_until(func() -> bool: return list.call("get_preview_id") == "goldamulett", 2.0), "near the pedestal: the HUD previews its item")
	var info: Label3D = pedestal.call("get_info")
	check(info != null and info.visible, "the name and description float above it")
	check(info != null and info.text.contains("Goldamulett") and info.text.contains("Glück"), "with the item's name and description (%s)" % (info.text if info else ""))
	check(String(list.call("difference", "luck")).begins_with("+"), "luck shows a green plus")
	check_eq(list.call("difference", "hearts"), "+1", "the heart row appears with +1")
	check_eq(list.call("difference", "damage"), "", "unchanged values show no difference")
	check_eq((run_state.get("items") as Array).size(), items_before, "looking takes nothing")
	var stats: Object = run_state.get("stats")
	check_eq(float(stats.get("luck")), 0.0, "the run's values stay as they were")

	# Away again: preview and info gone.
	pedestal.global_position = player.global_position + Vector3(6.0, 0, 0)
	check(await wait_until(func() -> bool: return list.call("get_preview_id") == "", 2.0), "away: no preview")
	await physics_frame
	check(not info.visible, "away: the info is hidden")
	check_eq(list.call("difference", "hearts"), "", "away: no heart row difference")
