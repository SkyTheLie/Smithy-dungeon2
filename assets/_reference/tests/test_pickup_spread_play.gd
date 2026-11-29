extends "res://assets/_reference/_lib/base_test.gd"
## Pickups on the floor (Pickup._spread): two dropped on the same spot slide apart; loot dropped
## on the hole down (DungeonRoom.trapdoor) slides off it; nothing slides into a rock.

var scene: Node
var dungeon: Node
var player: Node3D
var room: Node3D


func run() -> void:
	var game: Node = root.get_node("Game")
	script("res://scripts/core/content.gd").set("active_dungeon", "")
	game.set("run", script("res://scripts/systems/run_state.gd").new(5))
	scene = (load("res://scenes/run/run.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	await physics_frame
	await physics_frame
	dungeon = scene.get_node("%Dungeon")
	player = scene.get_node("%Player") as Node3D
	room = dungeon.call("get_room", dungeon.get("current_cell"))
	# The player stands far away, so nothing is picked up or pulled.
	player.global_position = room.global_position + Vector3(-5.5, 0, -4.0)
	await physics_frame
	await _same_spot()
	await _hole()


func _distance(a: Node3D, b: Node3D) -> float:
	return ((a.global_position - b.global_position) * Vector3(1, 0, 1)).length()


func _same_spot() -> void:
	var at: Vector3 = room.global_position + Vector3(3.0, 0, 2.0)
	var first: Node3D = dungeon.call("_drop_loot", room, at, "bomb", 1, false)
	var second: Node3D = dungeon.call("_drop_loot", room, at, "rat_fur", 1, false)
	check(first != null and second != null, "two pickups dropped on one spot")
	if first == null or second == null:
		return
	check(_distance(first, second) < 0.05, "at first they lie on each other")
	check(await wait_until(func() -> bool: return _distance(first, second) >= 0.55, 3.0), "they slide apart")
	first.queue_free()
	second.queue_free()
	await physics_frame


func _hole() -> void:
	var hole: Node3D = script("res://scenes/objects/trapdoor.gd").new()
	room.add_child(hole)
	hole.position = Vector3(2.0, 0, -2.0)
	room.set("trapdoor", hole)
	var pickup: Node3D = dungeon.call("_drop_loot", room, hole.global_position + Vector3(0.1, 0, 0.0), "bomb", 1, false)
	check(pickup != null, "loot dropped on the hole")
	if pickup == null:
		return
	check(await wait_until(func() -> bool: return _distance(pickup, hole) >= 1.35, 4.0), "it slides off the hole")
	var resting: Vector3 = pickup.global_position
	await physics_frame
	await physics_frame
	check(pickup.global_position.distance_to(resting) < 0.05, "then it lies still")
