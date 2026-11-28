extends "res://assets/_reference/_lib/base_test.gd"
## Moormutter (enemies.json "bog_mother", BossBrain wall_toss): she throws worms ("wall_worm",
## ai "wall", speed 0) onto the walls; they stick there (up on the wall, they do not move) and
## shoot only at medium range ("range"); their shots fade after "shot_range" metres.

var scene: Node
var dungeon: Node
var player: Node3D
var run_state: Object
var room: Node3D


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
	player.set("invulnerable", 999.0)
	room = dungeon.call("get_room", dungeon.get("current_cell"))
	for enemy: Variant in (dungeon.get("enemies") as Array).duplicate():
		if is_instance_valid(enemy):
			(enemy as Node).call("take_damage", 99999.0, Vector3.ZERO, false)
	await physics_frame
	await physics_frame
	player.global_position = room.global_position + Vector3(-3.0, 0, 0)
	var mother: Node3D = dungeon.call("spawn_enemy", "bog_mother", room.global_position + Vector3(3.0, 0, 0))
	await physics_frame
	var brain: Object = mother.get("_brain")
	brain.set("_wait", 99.0)
	var before: int = int(dungeon.call("helper_count"))
	brain.set("_attack", "wall_toss")
	brain.call("_start", Vector3.LEFT)
	check(await wait_until(func() -> bool: return int(dungeon.call("helper_count")) >= before + 2, 4.0), "she throws two worms")
	var worms: Array = []
	for enemy: Variant in dungeon.get("enemies"):
		if is_instance_valid(enemy) and String((enemy as Node).get("id")) == "wall_worm":
			worms.append(enemy)
	check(worms.size() >= 2, "the helpers are wall worms")
	await physics_frame
	await physics_frame
	var rect: Rect2 = dungeon.call("room_rect", 0.5)
	for worm: Node3D in worms:
		var at: Vector3 = worm.global_position
		var on_wall: bool = at.x < rect.position.x or at.x > rect.end.x or at.z < rect.position.y or at.z > rect.end.y
		check(on_wall, "a worm sticks on the wall")
		check(at.y > 0.8, "up on the wall")
	var first: Node3D = worms[0]
	var stuck: Vector3 = first.global_position
	for i in 30:
		await physics_frame
	check(first.global_position.distance_to(stuck) < 0.01, "it does not crawl around")
	# Medium range: far away it does not shoot.
	var moves: Object = first.get("_moves")
	var shots_before: int = _shots()
	moves.set("_timer", 0.6)
	moves.call("_fire_when_ready", 0.2, 12.0)
	moves.call("_fire_when_ready", 0.5, 12.0)
	check_eq(_shots(), shots_before, "the player too far away: no shot")
	moves.set("_timer", 0.6)
	moves.call("_fire_when_ready", 0.2, 4.0)
	moves.call("_fire_when_ready", 0.5, 4.0)
	check(_shots() > shots_before, "within range it shoots")
	var shot: Node = null
	for child: Node in dungeon.get("effects").get_children():
		if child.get_script() == script("res://scenes/actors/enemy_shot.gd"):
			shot = child
	check(shot != null and float(shot.get("lifetime")) < 2.5, "its shots fade after a few metres")
	mother.call("take_damage", 99999.0, Vector3.ZERO, false)
	await physics_frame
	await physics_frame


func _shots() -> int:
	var count: int = 0
	for child: Node in dungeon.get("effects").get_children():
		if child.get_script() == script("res://scenes/actors/enemy_shot.gd"):
			count += 1
	return count
