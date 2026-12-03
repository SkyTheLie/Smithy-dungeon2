extends "res://assets/_reference/_lib/base_test.gd"
## Minotaurus chain (BossBrain "chain", BossChain, enemies.json minotaur "chain"): in the real run
## scene the hook catches a player who stands still and chains them (pulled in to "length", cannot
## get farther away); a shot straight ahead does not reach the chain, a fireball aimed down at the
## ankle does; at 0 life the chain breaks and the player is free. Stepping aside after the line
## locks dodges it. When the boss dies the chain falls off.

var scene: Node
var dungeon: Node
var player: Node3D
var run_state: Object
var room: Node3D
var boss: Node3D
var brain: Object
var rules: Dictionary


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
	rules = (script("res://scripts/core/content.gd").call("enemy", "minotaur") as Dictionary).get("chain", {})
	check(not rules.is_empty(), "the minotaur has chain values")
	check(((script("res://scripts/core/content.gd").call("enemy", "minotaur") as Dictionary).get("attacks", []) as Array).has("chain"), "and throws it")
	player.global_position = room.global_position + Vector3(-3.0, 0, 0)
	boss = dungeon.call("spawn_enemy", "minotaur", room.global_position + Vector3(3.0, 0, 0))
	await physics_frame
	brain = boss.get("_brain")
	brain.set("_wait", 999.0)
	await _caught()
	await _shoot_off()
	await _dodge()
	await _boss_dies()


func _chains() -> Array:
	return root.get_tree().get_nodes_in_group(&"boss_chains")


func _throw() -> void:
	player.set("invulnerable", 0.0)
	brain.set("_attack", "chain")
	brain.call("_start", Vector3.LEFT)


func _caught() -> void:
	_throw()
	check_eq(_chains().size(), 1, "a chain is out")
	check(not player.call("is_tethered"), "while it aims, the player is free")
	check(await wait_until(func() -> bool: return player.call("is_tethered"), 2.5), "standing still, the player is caught")
	var length: float = float(rules.get("length", 3.5))
	check(await wait_until(func() -> bool: return _flat_distance() <= length + 0.15, 2.0), "pulled in to the chain's length (%.1f m)" % _flat_distance())
	# Trying to get away: pulled back again.
	player.global_position = boss.global_position + Vector3(-length - 2.0, 0, 0)
	check(await wait_until(func() -> bool: return _flat_distance() <= length + 0.15, 1.5), "cannot get farther away")
	player.set("invulnerable", 999.0)


func _shoot_off() -> void:
	var chain: Object = _chains()[0]
	var hp: float = float(chain.get("hp"))
	check(is_equal_approx(hp, float(rules.get("hp", 6.0))), "the chain has its life")
	# Straight ahead at body height (at the boss): passes over the chain.
	var eye: Vector3 = player.global_position + Vector3(0, 1.3, 0)
	var ahead: Vector3 = ((boss.global_position - player.global_position) * Vector3(1, 0, 1)).normalized()
	check(not script("res://scenes/actors/boss_chain.gd").call("hit_segment", root.get_tree(), eye, eye + ahead * 3.0, 0.16, 1.0), "a shot straight ahead does not reach it")
	# A real fireball, aimed down at the ankle.
	var ankle: Vector3 = chain.call("ankle")
	var from: Vector3 = player.global_position + Vector3(0, 1.28, 0)
	dungeon.call("spawn_projectile", from, (ankle - from).normalized(), run_state.get("stats"), 0.0, false, [])
	check(await wait_until(func() -> bool: return float(chain.get("hp")) < hp, 1.0), "a fireball aimed down at the ankle hits the chain")
	check(player.call("is_tethered"), "one hit does not break it")
	for i in 20:
		if not player.call("is_tethered"):
			break
		chain.call("take_hit", 1.0)
	check(not player.call("is_tethered"), "at 0 life the chain breaks, the player is free")
	check(await wait_until(func() -> bool: return _chains().is_empty(), 1.0), "and it is pulled back")


func _dodge() -> void:
	player.global_position = boss.global_position + Vector3(-5.0, 0, 0)
	await physics_frame
	_throw()
	var aim: float = float(rules.get("aim", 0.85))
	var lock: float = float(rules.get("lock", 0.3))
	# After the line locked: two steps aside.
	check(await wait_until(func() -> bool: return float((_chains()[0] as Object).get("_time")) > aim - lock + 0.05, 2.0), "the line locks")
	player.global_position += Vector3(0, 0, 2.0)
	check(await wait_until(func() -> bool: return _chains().is_empty(), 2.5), "the hook misses and comes back")
	check(not player.call("is_tethered"), "stepped aside: not caught")


func _boss_dies() -> void:
	player.global_position = boss.global_position + Vector3(-4.0, 0, 0)
	await physics_frame
	_throw()
	check(await wait_until(func() -> bool: return player.call("is_tethered"), 2.5), "caught again")
	boss.call("take_damage", 99999.0, Vector3.ZERO, false)
	check(await wait_until(func() -> bool: return not player.call("is_tethered"), 2.0), "the boss dies: the chain falls off")


func _flat_distance() -> float:
	return Vector2(player.global_position.x - boss.global_position.x, player.global_position.z - boss.global_position.z).length()
