extends "res://assets/_reference/_lib/base_test.gd"
## Burning room (floors.json "fire_floors", FireFloor): the floor burns, three slabs wander in a
## loop from door to door and carry the player; standing in the fire hurts, on a slab or in a
## doorway it does not. Flame vents (hazard_types "flame_vent", Hazard look "vent"): harmless
## while off, the flame shoots up for the "on" seconds and hurts then.

var scene: Node
var dungeon: Node
var player: Node3D
var room: Node3D
var run_state: Object


func run() -> void:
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
	room = dungeon.call("get_room", dungeon.get("current_cell"))
	_loop_points()
	await _burning_room()
	await _vents()


## The loop: real doors at the wall, other directions near the middle.
func _loop_points() -> void:
	var fire_script: Script = script("res://scenes/objects/fire_floor.gd")
	var doors: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT]
	var points: Array = fire_script.call("loop_points", doors, Vector2(7.0, 5.0), 1.8)
	check_eq(points.size(), 4, "four turns")
	check(is_equal_approx((points[0] as Vector3).x, -6.1), "west door: at the wall (%s)" % points[0])
	check(is_equal_approx((points[2] as Vector3).x, 6.1), "east door: at the wall")
	check(absf((points[1] as Vector3).z) < 2.0, "no north door: turns near the middle")


func _burning_room() -> void:
	(dungeon.get("traps") as Object).call("admin_fire_floor")
	var fire: Node3D = room.get("fire_floor")
	check(fire != null, "the room burns")
	check_eq((fire.get("_tiles") as Array).size(), 3, "three slabs")
	var hp: int = int(run_state.get("health"))
	# In the fire: hurt.
	player.set("invulnerable", 0.0)
	player.global_position = room.global_position + _free_fire_spot(fire)
	await physics_frame
	await physics_frame
	check(int(run_state.get("health")) < hp, "standing in the fire hurts")
	# On a slab: safe, and it carries the player.
	player.set("invulnerable", 0.0)
	hp = int(run_state.get("health"))
	player.global_position = room.to_global(fire.call("tile_position", 0))
	var start: Vector3 = player.global_position
	for i in 30:
		await physics_frame
		player.set("invulnerable", 0.0)
	check_eq(int(run_state.get("health")), hp, "on a slab: no harm")
	check(player.global_position.distance_to(start) > 0.3, "the slab carries the player")
	check(fire.call("tile_under", room.to_local(player.global_position)) == 0, "still on the same slab")
	# In a doorway (outside the burning area): safe.
	check(not fire.call("burns_at", Vector3(7.2, 0, 0)), "the doorway does not burn")


## A spot in the burning area away from all slabs.
func _free_fire_spot(fire: Node3D) -> Vector3:
	for x: float in [-5.0, -3.0, 3.0, 5.0]:
		for z: float in [-3.5, 3.5]:
			if fire.call("burns_at", Vector3(x, 0, z)):
				return Vector3(x, 0, z)
	return Vector3(0, 0, 3.5)


func _vents() -> void:
	room.set("fire_floor", null)
	var hazards: Array = room.get("hazards")
	hazards.clear()
	var types: Dictionary = (script("res://scripts/core/content.gd").call("floors_extra", "hazard_types") as Dictionary)
	var vent: Node3D = script("res://scenes/objects/hazard.gd").new()
	vent.call("setup", "flame_vent", types["flame_vent"], 0.9, 0.0)
	room.add_child(vent)
	vent.position = Vector3(-2.0, 0, -2.0)
	hazards.append(vent)
	await physics_frame
	check(vent.call("is_vent"), "a flame vent")
	check(not vent.call("is_dangerous"), "off at first: harmless")
	check(not (vent.get("_flame") as Node3D).visible, "no flame")
	var cycle: Array = types["flame_vent"]["cycle"]
	check(await wait_until(func() -> bool: return int(vent.get("_vent_state")) == 1, float(cycle[0]) + 0.5), "it smokes just before")
	check(await wait_until(func() -> bool: return bool(vent.call("is_dangerous")), 1.5), "then the flame shoots up")
	check((vent.get("_flame") as Node3D).visible, "the flame is visible")
	check(vent.call("hurts_at", vent.global_position), "and hurts")
	check(await wait_until(func() -> bool: return not vent.call("is_dangerous"), float(cycle[1]) + 0.5), "after the burn it goes out")
