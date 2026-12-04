extends "res://assets/_reference/_lib/base_test.gd"
## Frostgolem "ice_wall" (IceWall): an ice ball rolls at the player, ice pillars grow behind it
## (rocks of the room, never on the player), they thaw away after "life". Frostmähne "trail":
## where it walks, Raureif stays (hazard "slow"); standing on it slows the player; faded patches
## are taken away.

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
	room = dungeon.call("get_room", dungeon.get("current_cell"))
	player.set("invulnerable", 999.0)
	await _ice_wall()
	await _frost_trail()


func _ice_wall() -> void:
	player.global_position = room.global_position + Vector3(0, 0, 4.5)
	var boss: Node3D = dungeon.call("spawn_enemy", "frost_golem", room.global_position + Vector3(0, 0, -4.5))
	await physics_frame
	var brain: Object = boss.get("_brain")
	brain.set("_wait", 999.0)
	var rocks_before: int = (room.get("rocks") as Array).size()
	brain.set("_attack", "ice_wall")
	brain.call("_start", Vector3.BACK)
	var wall_script: Script = script("res://scenes/objects/ice_wall.gd")
	var wall: Node = null
	for child: Node in (dungeon.get("effects") as Node).get_children():
		if child.get_script() == wall_script:
			wall = child
	check(wall != null, "it winds up an ice wall")
	var wall_id: int = wall.get_instance_id()
	check(await wait_until(func() -> bool: return is_instance_id_valid(wall_id) and int(instance_from_id(wall_id).call("pillars")) >= 3, 4.0), "ice pillars grow behind the ball")
	await create_timer(1.0).timeout
	check((room.get("rocks") as Array).size() > rocks_before, "they are rocks of the room (they block)")
	for rock: Variant in (room.get("rocks") as Array):
		if is_instance_valid(rock):
			var at: Vector3 = (rock as Node3D).global_position
			check(Vector2(at.x - player.global_position.x, at.z - player.global_position.z).length() > 1.0, "no pillar right on the player")
	# Their time is up: they thaw away.
	wall.set("_life", 0.2)
	check(await wait_until(func() -> bool: return not is_instance_id_valid(wall_id), 2.0), "after a while they thaw")
	check_eq((room.get("rocks") as Array).size(), rocks_before, "and are gone from the room")
	boss.call("take_damage", 99999.0, Vector3.ZERO, false)
	await create_timer(0.3).timeout


func _patches() -> Array:
	var list: Array = []
	for hazard: Variant in (room.get("hazards") as Array):
		if is_instance_valid(hazard) and (hazard as Object).call("slows"):
			list.append(hazard)
	return list


func _frost_trail() -> void:
	player.global_position = room.global_position + Vector3(4.0, 0, 4.0)
	var boss: Node3D = dungeon.call("spawn_enemy", "frost_mane", room.global_position + Vector3(-4.0, 0, -3.0))
	await physics_frame
	var brain: Object = boss.get("_brain")
	brain.set("_wait", 999.0)
	# It stands still; the test moves it.
	boss.set("_speed", 0.0)
	for i in 5:
		boss.call("move_to", room.global_position + Vector3(-4.0 + i * 1.2, 0, -3.0))
		await physics_frame
		await physics_frame
	check(_patches().size() >= 3, "Raureif stays where it walked (%d)" % _patches().size())
	# On a patch: slowed.
	var patch: Node3D = _patches()[0]
	check_eq(float(player.get("_slow_left")), 0.0, "not slowed before")
	player.global_position = patch.global_position
	await physics_frame
	await physics_frame
	check(float(player.get("_slow_left")) > 0.0, "standing on Raureif slows the player")
	# Faded patches are taken away again.
	var life: float = float(((boss.get("data") as Dictionary).get("trail", {}) as Dictionary).get("life", 5.0))
	boss.call("move_to", room.global_position + Vector3(-4.0, 0, 3.0))
	brain.set("_trail_last", room.global_position + Vector3(-4.0, 0, 3.0))
	check(await wait_until(func() -> bool: return _patches().size() <= 1, life + 2.0), "faded patches are taken away")
