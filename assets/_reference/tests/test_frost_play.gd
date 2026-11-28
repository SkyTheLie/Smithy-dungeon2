extends "res://assets/_reference/_lib/base_test.gd"
## Frostgipfel (floors.json): Glatteis (hazard "slide") never hurts and makes the player slide
## (keeps speed much longer than on normal floor); in the Eishöhle the rocks are ice
## ("rock_melt"): fireballs melt them, arrows do not.

var game: Node
var content: Script


func run() -> void:
	game = root.get_node("Game")
	content = script("res://scripts/core/content.gd")
	var cave: Dictionary = content.call("floor_data", 2, "frost")
	check(int(cave.get("rock_melt", 0)) > 0, "Eishöhle rocks melt")
	check(_ids(cave.get("hazards", [])).has("ice_floor"), "Eishöhle has Glatteis")
	content.set("active_dungeon", "frost")
	var run_state: Object = script("res://scripts/systems/run_state.gd").new(11)
	run_state.set("floor_index", 2)
	game.set("run", run_state)
	var scene: Node = (load("res://scenes/run/run.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	await physics_frame
	var dungeon: Node = scene.get_node("%Dungeon")
	await _check_ice(dungeon)
	await _check_melt(dungeon)
	scene.queue_free()
	await process_frame
	content.set("active_dungeon", "")


func _check_ice(dungeon: Node) -> void:
	var types: Dictionary = content.call("floors_extra", "hazard_types")
	var player: CharacterBody3D = dungeon.get("player")
	# A Glatteis patch in the start room (made here, the start room has no traps of its own).
	var room: Node3D = (dungeon.get("rooms") as Dictionary)[dungeon.get("current_cell")]
	var ice: Node3D = script("res://scenes/objects/hazard.gd").new()
	ice.call("setup", "ice_floor", types["ice_floor"], 6.0, 0.0)
	room.add_child(ice)
	ice.global_position = room.global_position
	(room.get("hazards") as Array).append(ice)
	player.global_position = room.global_position
	await physics_frame
	check(not ice.call("hurts_at", player.global_position), "Glatteis never hurts")
	check(float(dungeon.call("floor_grip", player.global_position)) < 0.5, "on Glatteis the feet slip")
	player.velocity = Vector3(5, 0, 0)
	for i in 6:
		await physics_frame
	check(player.velocity.length() > 3.0, "on ice the player slides on (%.2f)" % player.velocity.length())
	(room.get("hazards") as Array).erase(ice)
	ice.queue_free()
	await physics_frame
	player.global_position = room.global_position
	player.velocity = Vector3(5, 0, 0)
	for i in 6:
		await physics_frame
	check(player.velocity.length() < 2.0, "on normal floor the player stops quickly (%.2f)" % player.velocity.length())


func _check_melt(dungeon: Node) -> void:
	var rock: Node3D = null
	var rock_room: Node = null
	for room: Node in (dungeon.get("rooms") as Dictionary).values():
		for candidate: Variant in room.get("rocks"):
			rock = candidate
			rock_room = room
			break
		if rock:
			break
	check(rock != null, "the Eishöhle has rocks")
	if rock == null:
		return
	var hits: int = int(rock.get("melt_hits"))
	check(hits >= 2, "ice rocks need several fireballs")
	# One real fireball.
	var shot_script: Script = script("res://scenes/actors/projectile.gd")
	var stats: Object = (game.get("run") as Object).get("stats")
	var target: Vector3 = rock.global_position + Vector3(0, 1.0, 0)
	var inward: Vector3 = (((rock_room as Node3D).global_position - target) * Vector3(1, 0, 1)).normalized()
	var shot: Node3D = shot_script.new()
	shot.call("setup", dungeon, dungeon.get("player"), stats, -inward, 0.0, false)
	(dungeon.get("effects") as Node).add_child(shot)
	shot.global_position = target + inward * 1.2
	await wait_until(func() -> bool: return int(rock.get("melt_hits")) < hits, 2.0)
	check_eq(int(rock.get("melt_hits")), hits - 1, "a fireball melts the ice rock a bit")
	for i in hits - 1:
		dungeon.call("melt_rock", rock)
	check(not (rock_room.get("rocks") as Array).has(rock), "melted away after its last hit")


func _ids(parts: Array) -> Array:
	return parts.map(func(part: Array) -> String: return String(part[0]))
