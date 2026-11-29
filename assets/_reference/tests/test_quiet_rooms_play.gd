extends "res://assets/_reference/_lib/base_test.gd"
## Quiet rooms (floors.json quiet_rooms): normal rooms without enemies, either only traps or
## completely empty; never next to the start, never with the leader or a Mysterium.

var game: Node
var content: Script


func run() -> void:
	game = root.get_node("Game")
	content = script("res://scripts/core/content.gd")
	var rules: Dictionary = content.call("floors_extra", "quiet_rooms")
	check(float(rules.get("chance", 0.0)) > 0.0, "quiet rooms have a chance")
	var chance: float = float(rules.get("chance", 0.0))
	rules["chance"] = 1.0
	var dungeon: Node = await _start(1, 21)
	var quiet: int = 0
	var traps: int = 0
	for room: Node in (dungeon.get("rooms") as Dictionary).values():
		if String(room.get("type")) != "normal":
			continue
		var distance: int = int((dungeon.get("layout").get("distance") as Dictionary).get(room.get("cell"), 0))
		var kind: String = String(room.get("quiet"))
		if distance <= 1:
			check(kind.is_empty(), "never next to the start")
			continue
		if kind.is_empty():
			continue
		quiet += 1
		check((room.get("spawn_list") as Array).is_empty(), "quiet room %s: no enemies" % room.get("cell"))
		check(String(room.get("leader")).is_empty() and room.get("mystery") == null, "no leader, no Mysterium there")
		if kind == "traps":
			traps += 1
			var count: int = (room.get("hazards") as Array).size() + (room.get("spike_stones") as Array).size() + (room.get("arrow_traps") as Array).size()
			check(count > 0, "trap room %s: traps (%d)" % [room.get("cell"), count])
		else:
			check_eq(kind, "empty", "the other kind is empty")
	check(quiet > 0 and traps > 0, "with chance 1: quiet rooms with traps (%d of %d)" % [traps, quiet])
	await _stop()
	dungeon = await _start(0, 21)
	var any: bool = false
	for room: Node in (dungeon.get("rooms") as Dictionary).values():
		any = any or not String(room.get("quiet")).is_empty()
	check(not any, "not on the first floor")
	await _stop()
	rules["chance"] = chance


func _start(index: int, seed_value: int) -> Node:
	content.set("active_dungeon", "")
	var run_state: Object = script("res://scripts/systems/run_state.gd").new(seed_value)
	run_state.set("floor_index", index)
	game.set("run", run_state)
	var scene: Node = (load("res://scenes/run/run.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	await physics_frame
	await physics_frame
	return scene.get_node("%Dungeon")


func _stop() -> void:
	current_scene.queue_free()
	await process_frame
	await process_frame
