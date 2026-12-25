extends "res://assets/_reference/_lib/base_test.gd"
## Item room with the skill Zweite Wahl (RunState.item_choices): several items side by side, taking
## one lets the others sink; without it one item. And the fixed damage of items grows with what the
## hero brings from home (player.json effects.item_growth): the written value at the start, clearly
## more in a late dungeon, never less worth than before.


func run() -> void:
	_growth()
	for wanted: int in [1, 2, 3]:
		await _room(wanted)


func _room(wanted: int) -> void:
	script("res://scripts/core/content.gd").set("active_dungeon", "")
	var run_state: Object = script("res://scripts/systems/run_state.gd").new(9)
	run_state.set("floor_index", 1)
	run_state.set("item_choices", wanted)
	root.get_node("Game").set("run", run_state)
	if current_scene:
		current_scene.free()
	var scene: Node = (load("res://scenes/run/run.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	await physics_frame
	await physics_frame
	var dungeon: Node = scene.get_node("%Dungeon")
	var room: Node3D = null
	for one: Node3D in (dungeon.get("rooms") as Dictionary).values():
		if one.get("type") == "item":
			room = one
	check(room != null, "the floor has an item room")
	if room == null:
		return
	var pedestals: Array = (room.get("loot") as Array).duplicate()
	check_eq(pedestals.size(), wanted, "%d item(s) in it" % wanted)
	var ids: Dictionary = {}
	for pedestal: Node3D in pedestals:
		ids[pedestal.get("item_id")] = true
	check_eq(ids.size(), wanted, "all different")
	var first: Node3D = pedestals[0]
	var id: String = first.get("item_id")
	var player: Node3D = scene.get_node("%Player")
	player.global_position = first.global_position + Vector3(0, 0, 0.8)
	check(await wait_until(func() -> bool: return (run_state.get("items") as Array).has(id), 2.0), "walking against one takes it")
	check(await wait_until(func() -> bool: return pedestals.all(func(one: Node) -> bool: return one == first or not one.call("shows_item")), 3.0), "the others are gone")
	var count: int = (run_state.get("items") as Array).size()
	for other: Node3D in pedestals:
		player.global_position = Vector3(other.global_position.x, 0, other.global_position.z + 0.8)
		await physics_frame
		await physics_frame
	check_eq((run_state.get("items") as Array).size(), count, "only one may be taken")


func _growth() -> void:
	var stats_script: Script = script("res://scripts/systems/shot_stats.gd")
	check_near(float(stats_script.call("item_growth", 1.0)), 1.0, "at the start an item counts as written")
	var last: float = 0.0
	for home: float in [1.0, 2.5, 4.0, 7.0]:
		var run_state: Object = script("res://scripts/systems/run_state.gd").new(3)
		(run_state.get("gear_sources") as Array).append({"stats": {"damage": home - 1.0}})
		run_state.call("compute_stats")
		var before: float = float((run_state.get("stats") as Object).get("damage"))
		run_state.call("add_item", "schmiedehammer")
		var added: float = float((run_state.get("stats") as Object).get("damage")) - before
		check(added > last, "with %.1f damage from home the hammer gives %.2f" % [home, added])
		check(added / before > 0.2, "that is still %d %% more" % roundi(added / before * 100.0))
		last = added
