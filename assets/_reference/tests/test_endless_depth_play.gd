extends "res://assets/_reference/_lib/base_test.gd"
## Playing the endless dungeon: a deeper start with free items, after the boss two holes and a rope,
## a hole leads to the place and the dangers written over it, no floor is the last, and the way
## home at the rope keeps the record.

var game: Node


func run() -> void:
	game = root.get_node("Game")
	script("res://scripts/systems/meta_state.gd").call("win_dungeon", "glut")
	var run_state: Object = await _enter(6, {"from": "glut", "index": 2, "dangers": [], "reward": ""})
	var dungeon: Node = current_scene.get_node("%Dungeon")
	var player: Node3D = current_scene.get_node("%Player")
	var start: Node3D = (dungeon.get("rooms") as Dictionary)[dungeon.get("current_cell")]
	check_eq(_pedestals(start), 2, "free items for the floors left out")
	check(not dungeon.call("is_last_floor"), "never the last floor")
	var boss_room: Node3D = null
	for room: Node3D in (dungeon.get("rooms") as Dictionary).values():
		if room.get("type") == "boss":
			boss_room = room
	player.global_position = boss_room.position
	dungeon.call("_boss_rewards", boss_room, Vector3.ZERO, true)
	var holes: Array = [boss_room.get_node_or_null("Way0"), boss_room.get_node_or_null("Way1")]
	check(holes[0] != null and holes[1] != null, "two holes")
	check(boss_room.has_node("EscapeRope"), "and the rope home")
	for hole: Node3D in holes:
		check((hole.get("sign_lines") as Array).size() >= 3, "place, danger and reward stand over it")
	player.global_position = holes[1].global_position
	await wait_frames_physics(90)
	check(not dungeon.is_queued_for_deletion() and int(run_state.get("floor_index")) == 5, "who stands there when it opens does not fall in")
	player.global_position = boss_room.position + Vector3(0, 0, 3)
	await wait_frames_physics(5)
	player.global_position = holes[1].global_position
	check(await wait_until(func() -> bool: return int(run_state.get("floor_index")) == 6, 4.0), "stepping in leads down")
	check_eq((run_state.get("depth") as Dictionary).get("dangers", []).size(), 1, "into the floor with its danger")
	# A floor with every danger at once and a rest.
	run_state = await _enter(8, {"from": "glut", "index": 0, "dangers": ["schnell", "zaeh", "hart", "viele", "fallen", "dunkel", "trocken"], "reward": "werkzeug"}, 1)
	check(run_state.get("heal_blocked"), "nothing heals")
	check(current_scene.get_node("HUD").find_child("DepthLine", true, false) != null, "the HUD names the dangers")
	run_state.set("depth", {"from": "glut", "index": 1, "dangers": [], "reward": "rast"})
	run_state = await _enter(9, {"from": "glut", "index": 1, "dangers": [], "reward": "rast"}, 1, 2)
	check(not run_state.get("heal_blocked"), "healing works again")
	check(int(run_state.get("health")) > 2, "the rest heals")
	current_scene.call("_end_day", [] as Array[Dictionary])
	check_eq(script("res://scripts/systems/meta_state.gd").call("depth_record"), 9, "the record is kept")


func _enter(number: int, plan: Dictionary, start: int = -1, health: int = -1) -> Object:
	script("res://scripts/core/content.gd").set("active_dungeon", "tiefe")
	var run_state: Object = script("res://scripts/systems/run_state.gd").new(number)
	run_state.call("start_depth", plan, number, 0)
	if start > 0:
		run_state.set("start_floor", start)
	if health > 0:
		run_state.set("health", health)
	game.set("run", run_state)
	if current_scene:
		current_scene.free()
	var scene: Node = (load("res://scenes/run/run.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	await physics_frame
	await physics_frame
	return run_state


func _pedestals(room: Node3D) -> int:
	return room.get_children().filter(func(child: Node) -> bool: return child.has_method("shows_item")).size()


func wait_frames_physics(count: int) -> void:
	for i in count:
		await physics_frame
