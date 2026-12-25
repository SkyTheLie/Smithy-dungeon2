extends "res://assets/_reference/_lib/base_test.gd"
## Walking enemies find the way around rocks (scripts/systems/room_paths.gd): behind a wall of rocks,
## in a corner of rocks open to the wrong side, and after a rock was blown up; without a rock in
## between they still walk straight at the player; closed in completely nothing breaks.

var scene: Node
var dungeon: Node
var player: Node3D
var room: Node3D


func run() -> void:
	script("res://scripts/core/content.gd").set("active_dungeon", "glut")
	var run_state: Object = script("res://scripts/systems/run_state.gd").new(77)
	run_state.set("floor_index", 1)
	root.get_node("Game").set("run", run_state)
	scene = (load("res://scenes/run/run.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	await physics_frame
	await physics_frame
	dungeon = scene.get_node("%Dungeon")
	player = scene.get_node("%Player") as Node3D
	room = (dungeon.get("rooms") as Dictionary)[dungeon.get("current_cell")]
	# Hits must not push or kill the player while the enemies come.
	player.set("invulnerable", 9999.0)

	var straight: Array[Vector3] = []
	await _comes("no rocks", straight, Vector3(0, 0, -3.5), Vector3(0, 0, 3.0), 6.0)
	var wall: Array[Vector3] = []
	for x in range(-3, 4):
		wall.append(Vector3(x, 0, 0))
	await _comes("behind a wall", wall, Vector3(0, 0, -3.0), Vector3(0, 0, 3.0), 12.0)
	# A cup open to the back: walking straight ahead ends in it.
	var cup: Array[Vector3] = []
	cup.append_array(wall)
	for z in range(-2, 0):
		cup.append(Vector3(-3, 0, z))
		cup.append(Vector3(3, 0, z))
	await _comes("in a cup of rocks", cup, Vector3(0, 0, -1.4), Vector3(0, 0, 3.0), 14.0)
	await _straight_and_closed(cup)


## An enemy at `from` has to reach the player at `to` (both in the room) within `seconds`.
func _comes(what: String, rocks: Array[Vector3], from: Vector3, to: Vector3, seconds: float) -> void:
	_place_rocks(rocks)
	player.global_position = room.global_position + to
	var enemy: Node3D = dungeon.call("spawn_enemy", "goblin", room.global_position + from)
	await physics_frame
	var there: bool = await wait_until(func() -> bool: return enemy.global_position.distance_to(player.global_position) < 1.3, seconds)
	check(there, "%s: the enemy reaches the player (%.1f m away)" % [what, enemy.global_position.distance_to(player.global_position)])
	(dungeon.get("enemies") as Array).erase(enemy)
	enemy.queue_free()
	await physics_frame


func _straight_and_closed(rocks: Array[Vector3]) -> void:
	var paths: Object = dungeon.get("paths")
	var base: Vector3 = room.global_position
	_place_rocks(rocks)
	await physics_frame
	check(not (paths.call("next_point", base + Vector3(-5, 0, 3), base + Vector3(5, 0, 3), 0.4, 0.8) as Vector3).is_finite(), "nothing in between: straight")
	var around: Vector3 = paths.call("next_point", base + Vector3(0, 0, -3), base + Vector3(0, 0, 3), 0.4, 0.8)
	check(around.is_finite() and absf(around.x - base.x) > 1.0, "a wall in between: the way goes sideways (%s)" % around)
	# Blown up rocks open the way at once.
	for rock: Node3D in (room.get("rocks") as Array).duplicate():
		dungeon.call("_break_rock", room, rock)
	await physics_frame
	check(not (paths.call("next_point", base + Vector3(0, 0, -3), base + Vector3(0, 0, 3), 0.4, 0.8) as Vector3).is_finite(), "rocks gone: straight again")
	# Rocks all around: no way, but an answer without errors.
	var ring: Array[Vector3] = []
	for i in 12:
		ring.append(Vector3(cos(TAU * i / 12.0) * 1.8, 0, sin(TAU * i / 12.0) * 1.8))
	_place_rocks(ring)
	await physics_frame
	paths.call("next_point", base, base + Vector3(0, 0, 4), 0.4, 0.8)
	check((room.get("rocks") as Array).size() == 12, "closed in: no way, no error")


func _place_rocks(spots: Array[Vector3]) -> void:
	for rock: Node in (room.get("rocks") as Array).duplicate():
		room.call("remove_rock", rock)
		rock.free()
	for spot: Vector3 in spots:
		dungeon.call("place_rock", room, spot, {"texture": "res://assets/sprites/rocks/coal_rock.png"})
