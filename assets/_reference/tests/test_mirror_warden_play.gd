extends "res://assets/_reference/_lib/base_test.gd"
## Kristallkoloss "mirrors" (CrystalMirror): crystal mirrors grow in front of it; a shot of the
## player that flies into one comes back at the player as an enemy shot and hurts; after "hits"
## bounces the mirror shatters. Wildhüter: "lead" aims ahead along the way the player walks,
## "shot_swerve" turns a shot once at the player when it passes close beside them.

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
	await _mirrors()
	await _warden()


func _mirror_nodes() -> Array:
	return root.get_tree().get_nodes_in_group(&"crystal_mirrors")


func _mirrors() -> void:
	player.set("invulnerable", 999.0)
	player.global_position = room.global_position + Vector3(0, 0, 4.0)
	var boss: Node3D = dungeon.call("spawn_enemy", "crystal_colossus", room.global_position + Vector3(0, 0, -3.0))
	await physics_frame
	var brain: Object = boss.get("_brain")
	brain.set("_wait", 999.0)
	brain.set("_attack", "mirrors")
	brain.call("_start", Vector3.BACK)
	var rules: Dictionary = (boss.get("data") as Dictionary).get("mirrors", {})
	check_eq(_mirror_nodes().size(), int(rules.get("count", 2)), "mirrors grow in front of it")
	var mirror: Node3D = _mirror_nodes()[0]
	check(mirror.global_position.z > boss.global_position.z, "between the boss and the player")
	check(await wait_until(func() -> bool: return mirror.call("standing"), 2.0), "then they stand")
	# A fireball of the player straight at the mirror: it comes back at the player.
	player.set("invulnerable", 0.0)
	var health: int = int(run_state.get("health"))
	var hits: int = int(rules.get("hits", 4))
	var mirror_id: int = mirror.get_instance_id()
	var origin: Vector3 = Vector3(mirror.global_position.x, 1.0, player.global_position.z - 0.6)
	dungeon.call("spawn_projectile", origin, Vector3.FORWARD, run_state.get("stats"), 0.0, false, [])
	check(await wait_until(func() -> bool: return int(run_state.get("health")) < health, 3.0), "the shot bounces back and hurts the player")
	check(boss.get("hp") == boss.get("max_hp"), "the boss took nothing")
	# More bounces: at "hits" it shatters.
	for i in hits:
		player.set("invulnerable", 999.0)
		if not is_instance_id_valid(mirror_id):
			break
		dungeon.call("spawn_projectile", origin, Vector3.FORWARD, run_state.get("stats"), 0.0, false, [])
		await create_timer(0.5).timeout
	check(not is_instance_id_valid(mirror_id), "after %d bounces it shatters" % hits)
	boss.call("take_damage", 99999.0, Vector3.ZERO, false)
	check(await wait_until(func() -> bool: return _mirror_nodes().is_empty(), 2.0), "the boss dies: its mirrors shatter")
	for shot: Node in root.get_tree().get_nodes_in_group(&"enemy_shots"):
		shot.queue_free()
	await physics_frame


func _warden() -> void:
	player.set("invulnerable", 999.0)
	player.global_position = room.global_position + Vector3(0, 0, 3.0)
	var boss: Node3D = dungeon.call("spawn_enemy", "wild_warden", room.global_position + Vector3(0, 0, -5.0))
	await physics_frame
	var brain: Object = boss.get("_brain")
	brain.set("_wait", 999.0)
	# Lead: the player walks to the right (+x): it aims to the right of them.
	player.set("velocity", Vector3(4.0, 0, 0))
	var aim: Vector3 = brain.call("_lead_aim", 1.0)
	player.set("velocity", Vector3.ZERO)
	var straight: Vector3 = ((player.global_position - boss.global_position) * Vector3(1, 0, 1)).normalized()
	check(aim.x > straight.x + 0.1, "it shoots where the player walks to (%.2f vs %.2f)" % [aim.x, straight.x])
	# Swerve: a shot passing 0.8 m beside the player turns at them once.
	var shot_script: Script = script("res://scenes/actors/enemy_shot.gd")
	var shot: Node3D = shot_script.new()
	shot.set("velocity", Vector3(0, 0, 6.0))
	shot.set("player", player)
	shot.set("swerve", float((boss.get("data") as Dictionary).get("shot_swerve", 0.0)))
	(dungeon.get("effects") as Node).add_child(shot)
	shot.global_position = Vector3(player.global_position.x + 0.8 + float(player.call("hit_radius")), 0.8, player.global_position.z - 3.0)
	var shot_id: int = shot.get_instance_id()
	# By id: the shot may be gone (hit the player) while we wait.
	check(await wait_until(func() -> bool: return is_instance_id_valid(shot_id) and bool(instance_from_id(shot_id).get("_swerved")), 2.0), "passing close by, it turns")
	if is_instance_id_valid(shot_id):
		var velocity: Vector3 = instance_from_id(shot_id).get("velocity")
		check(velocity.x < -1.0, "towards the player")
