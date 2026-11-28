extends "res://assets/_reference/_lib/base_test.gd"
## Mysterium-Räume (data/mystery_rooms.json, MysteryRoom): none on the first floor of the first
## dungeon, at most one later (a normal room, not the leader's); waves come one after another and
## end with the golden chest; the timed treasure fades when the time runs out; a dark room puts out
## its lights until it is beaten; a curse holds only during the fight; the altar of choice has two
## items and no enemies.

var game: Node
var content: Script
var scene: Node
var dungeon: Node
var player: Node3D
var run_state: Object


func run() -> void:
	game = root.get_node("Game")
	content = script("res://scripts/core/content.gd")
	_check_data()
	await _start(0, 7)
	_check_placement()
	await _waves()
	await _timed()
	await _dark()
	await _cursed()
	await _choice()
	scene.queue_free()
	await process_frame


func _check_data() -> void:
	var rules: Dictionary = content.call("get_file", "mystery_rooms")
	check(float(rules.get("chance", 0.0)) > 0.0, "mystery rooms have a chance")
	for entry: Array in rules.get("types", []):
		check(String(entry[0]) in ["waves", "timed", "dark", "cursed", "choice"], "known kind %s" % entry[0])
	var chests: Dictionary = (content.call("get_file", "chests") as Dictionary).get("kinds", {})
	check(chests.has("mystery") and not bool((chests["mystery"] as Dictionary).get("key", true)), "mystery chest opens without a key")


func _start(index: int, seed_value: int) -> void:
	content.set("active_dungeon", "")
	run_state = script("res://scripts/systems/run_state.gd").new(seed_value)
	run_state.set("floor_index", index)
	game.set("run", run_state)
	scene = (load("res://scenes/run/run.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	await physics_frame
	await physics_frame
	dungeon = scene.get_node("%Dungeon")
	player = scene.get_node("%Player") as Node3D
	run_state.set("max_hearts", 40)
	run_state.set("health", 80)


func _mystery_count() -> int:
	var count: int = 0
	for room: Node in (dungeon.get("rooms") as Dictionary).values():
		if room.get("mystery") != null:
			count += 1
	return count


func _check_placement() -> void:
	var rules: Dictionary = content.call("get_file", "mystery_rooms")
	var chance: float = float(rules.get("chance", 0.0))
	rules["chance"] = 1.0
	for room: Node in (dungeon.get("rooms") as Dictionary).values():
		room.set("mystery", null)
	dungeon.call("_place_mystery")
	check_eq(_mystery_count(), 0, "none on the first floor of the first dungeon")
	dungeon.set("floor_index", 1)
	dungeon.call("_place_mystery")
	check(_mystery_count() <= 1, "at most one per floor")
	for room: Node in (dungeon.get("rooms") as Dictionary).values():
		if room.get("mystery") != null:
			check_eq(String(room.get("type")), "normal", "in a normal room")
			check(String(room.get("leader")).is_empty(), "not the leader's room")
			(room.get("mystery") as Node).queue_free()
			room.set("mystery", null)
	dungeon.set("floor_index", 0)
	rules["chance"] = chance


## A normal room that is not the start, fresh for a test (enemies rolled again).
func _fresh_room(kind: String) -> Node:
	var start: Vector2i = dungeon.get("current_cell")
	var chosen: Node = null
	for cell: Vector2i in (dungeon.get("rooms") as Dictionary):
		var room: Node = (dungeon.get("rooms") as Dictionary)[cell]
		if String(room.get("type")) == "normal" and cell != start and String(room.get("leader")).is_empty():
			chosen = room
			break
	chosen.set("cleared", false)
	chosen.set("visited", false)
	(chosen.get("spawn_list") as Array).clear()
	(chosen.get("chests") as Array).clear()
	(chosen.get("loot") as Array).clear()
	dungeon.call("_roll_enemies", chosen)
	if (chosen.get("spawn_list") as Array).is_empty():
		(chosen.get("spawn_list") as Array).append("rat")
	dungeon.call("make_mystery", chosen, kind, 11)
	return chosen


func _walk_in(room: Node) -> void:
	player.set("invulnerable", 999.0)
	# Out first (back to the start), so walking in counts as entering.
	dungeon.set("current_cell", Vector2i(-50, -50))
	dungeon.call("teleport_to_cell", room.get("cell"))
	await physics_frame
	await physics_frame


func _kill_all() -> void:
	for i in 30:
		var enemies: Array = dungeon.call("get_enemies")
		if enemies.is_empty():
			return
		for enemy: Node in enemies.duplicate():
			if is_instance_valid(enemy):
				enemy.call("take_damage", 99999.0, Vector3.ZERO, false)
		await physics_frame
		await physics_frame


func _mystery_chests(room: Node) -> int:
	var count: int = 0
	for chest: Node in room.get("chests"):
		if String(chest.get("kind")) == "mystery":
			count += 1
	return count


func _waves() -> void:
	var room: Node = _fresh_room("waves")
	await _walk_in(room)
	check(not (dungeon.call("get_enemies") as Array).is_empty(), "waves: the first enemies come")
	for wave in 2:
		await _kill_all()
		await wait_until(func() -> bool: return (dungeon.call("get_enemies") as Array).is_empty(), 3.0)
		check(not bool(room.get("cleared")), "waves: not done after wave %d" % (wave + 1))
		await wait_until(func() -> bool: return not (dungeon.call("get_enemies") as Array).is_empty(), 3.0)
		check(not (dungeon.call("get_enemies") as Array).is_empty(), "waves: wave %d comes" % (wave + 2))
	await _kill_all()
	await wait_until(func() -> bool: return bool(room.get("cleared")), 3.0)
	check(bool(room.get("cleared")), "waves: done after the third")
	check_eq(_mystery_chests(room), 1, "waves: the golden chest")


func _timed() -> void:
	var room: Node = _fresh_room("timed")
	await _walk_in(room)
	var mystery: Node = room.get("mystery")
	check(mystery.get("_ghost") != null, "timed: the treasure floats in the room")
	mystery.set("_time_left", 0.02)
	await physics_frame
	await physics_frame
	check(bool(mystery.get("_failed")), "timed: too late")
	check(mystery.get("_ghost") == null, "timed: the treasure is gone")
	await _kill_all()
	await wait_until(func() -> bool: return bool(room.get("cleared")), 3.0)
	check_eq(_mystery_chests(room), 0, "timed: no chest when too late")


func _lights_on(room: Node) -> int:
	var count: int = 0
	for child: Node in room.get_children():
		if child is Node3D and child.is_in_group(&"room_light") and (child as Node3D).visible:
			count += 1
	return count


func _dark() -> void:
	var room: Node = _fresh_room("dark")
	var holder: WorldEnvironment = scene.get_node_or_null("Environment") as WorldEnvironment
	var energy: float = holder.environment.ambient_light_energy if holder else 0.0
	check(_lights_on(room) > 0, "dark: lights before")
	await _walk_in(room)
	check_eq(_lights_on(room), 0, "dark: lights out")
	if holder:
		check(holder.environment.ambient_light_energy < energy, "dark: the view is darker")
	await _kill_all()
	await wait_until(func() -> bool: return bool(room.get("cleared")), 3.0)
	check(_lights_on(room) > 0, "dark: lights again after the fight")
	if holder:
		check(is_equal_approx(holder.environment.ambient_light_energy, energy), "dark: the view is back")
	check_eq(_mystery_chests(room), 1, "dark: the golden chest")


func _cursed() -> void:
	var room: Node = _fresh_room("cursed")
	var mystery: Node = room.get("mystery")
	mystery.set("curse", "double")
	await _walk_in(room)
	check(is_equal_approx(float(dungeon.get("curse_damage_mult")), 2.0), "cursed: double damage in the fight")
	await _kill_all()
	await wait_until(func() -> bool: return bool(room.get("cleared")), 3.0)
	check(is_equal_approx(float(dungeon.get("curse_damage_mult")), 1.0), "cursed: lifted after the fight")
	check_eq(_mystery_chests(room), 1, "cursed: the golden chest")
	# no_heal: healing does nothing while it holds.
	var other: Node = _fresh_room("cursed")
	other.get("mystery").set("curse", "no_heal")
	await _walk_in(other)
	run_state.set("health", 4)
	check(not bool(run_state.call("heal", 2)), "cursed: no healing")
	await _kill_all()
	await wait_until(func() -> bool: return bool(other.get("cleared")), 3.0)
	check(bool(run_state.call("heal", 2)), "cursed: healing again")


func _choice() -> void:
	var room: Node = _fresh_room("choice")
	await _walk_in(room)
	check((dungeon.call("get_enemies") as Array).is_empty(), "choice: no enemies")
	check(bool(room.get("cleared")), "choice: room open")
	var pedestals: Array = []
	for thing: Variant in room.get("loot"):
		if is_instance_valid(thing) and (thing as Node).get_script() == script("res://scenes/objects/pedestal.gd"):
			pedestals.append(thing)
	check(pedestals.size() >= 2, "choice: two items")
	if pedestals.size() >= 2:
		(pedestals[0] as Node).emit_signal("taken", pedestals[0])
		await wait_until(func() -> bool: return String((pedestals[1] as Node).get("item_id")).is_empty(), 3.0)
		check(String((pedestals[1] as Node).get("item_id")).is_empty(), "choice: the other one sinks")
