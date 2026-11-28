extends "res://assets/_reference/_lib/base_test.gd"
## Torwächter (enemies.json "gate_warden", "orb_guard", BossBrain return_orb, ReturnOrb): in phase 1
## normal hits hurt it; from phase 2 a shield holds (hits bounce off). Its big orb grows, then
## flies at the player; a fireball bats it away along the hit (middle = straight back), it turns
## gold, and a gold orb that hits the boss hurts it and leaves it dazed (shield down). A gold orb
## bounces off walls; the red one bursts into shots at a wall.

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
	player.set("invulnerable", 999.0)
	room = dungeon.call("get_room", dungeon.get("current_cell"))
	player.global_position = room.global_position + Vector3(-4.0, 0, 0)
	var boss: Node3D = dungeon.call("spawn_enemy", "gate_warden", room.global_position + Vector3(3.0, 0, 0))
	await physics_frame
	var brain: Object = boss.get("_brain")
	brain.set("_wait", 99.0)

	# Phase 1: no shield.
	var max_hp: float = float(boss.get("max_hp"))
	boss.call("take_damage", 5.0, Vector3.ZERO, false)
	check(is_equal_approx(float(boss.get("hp")), max_hp - 5.0), "phase 1: hits hurt it")
	check(not brain.call("guarded"), "phase 1: no shield")

	# Phase 2: the shield holds.
	boss.set("hp", max_hp * 0.45)
	check(await wait_until(func() -> bool: return int(brain.get("phase")) == 2 and not brain.call("in_transition"), 3.0), "below half: phase 2")
	brain.set("_wait", 99.0)
	check(brain.call("guarded"), "phase 2: the shield holds")
	check((brain.get("_attacks") as Array).has("return_orb"), "phase 2 brings the orb")
	var hp: float = float(boss.get("hp"))
	boss.call("take_damage", 5.0, Vector3.ZERO, false)
	check(is_equal_approx(float(boss.get("hp")), hp), "hits bounce off the shield")

	# The orb grows, then flies at the player.
	brain.set("_attack", "return_orb")
	brain.call("_start", Vector3.LEFT)
	var orb: Node3D = brain.get("_orb")
	check(orb != null and orb.call("charging"), "the orb grows in front of it")
	check(await wait_until(func() -> bool: return not orb.call("charging"), 2.0), "then it flies")
	var start: float = orb.global_position.distance_to(player.global_position)
	await create_timer(0.3).timeout
	check(orb.global_position.distance_to(player.global_position) < start, "at the player")
	check(not orb.get("batted"), "red: the boss's orb")

	# A fireball in the middle bats it straight back: it turns gold and hits the boss.
	var stats: Object = run_state.get("stats")
	var aim: Vector3 = ((orb.global_position - player.global_position) * Vector3(1, 0, 1)).normalized()
	dungeon.call("spawn_projectile", orb.global_position - aim * 1.2, aim, stats, 0.0, false, [])
	check(await wait_until(func() -> bool: return bool(orb.get("batted")), 1.5), "a fireball bats it: gold")
	var velocity: Vector3 = orb.get("velocity")
	var to_boss: Vector3 = ((boss.global_position - orb.global_position) * Vector3(1, 0, 1)).normalized()
	check(velocity.normalized().dot(to_boss) > 0.8, "hit in the middle: straight back at the boss")
	hp = float(boss.get("hp"))
	check(await wait_until(func() -> bool: return float(boss.get("hp")) < hp, 4.0), "the gold orb hurts the boss")
	check(float(boss.get("stun_left")) > 0.0, "the boss is dazed")
	check(not brain.call("guarded"), "dazed: the shield is down")
	hp = float(boss.get("hp"))
	boss.call("take_damage", 2.0, Vector3.ZERO, false)
	check(float(boss.get("hp")) < hp - 3.0, "dazed: normal hits hurt double")
	await wait_until(func() -> bool: return float(boss.get("stun_left")) <= 0.0, 4.0)
	check(brain.call("guarded"), "afterwards the shield is back")

	# Billiards: a hit at the side sends it off to the side.
	var orb_script: Script = script("res://scenes/actors/return_orb.gd")
	var side_orb: Node3D = orb_script.new()
	side_orb.call("setup", boss, (boss.get("data") as Dictionary)["orb_guard"], 2)
	dungeon.get("effects").add_child(side_orb)
	side_orb.set("_charge_left", 0.0)
	side_orb.global_position = room.global_position + Vector3(0, 0.9, 0)
	side_orb.set("velocity", Vector3(-3.2, 0, 0))
	side_orb.call("bat", Vector3(1, 0, 1).normalized(), Vector3(1, 0, 0))
	var out: Vector3 = side_orb.get("velocity")
	check(out.x > 0.0 and absf(out.z) > 1.0, "hit at the side: off at an angle (%s)" % out)
	side_orb.call("pop", false)

	# The red orb bursts into shots at a wall; the gold one bounces.
	var shots_before: int = get_nodes_in_group("enemy_shots").size()
	var wall_orb: Node3D = orb_script.new()
	wall_orb.call("setup", boss, (boss.get("data") as Dictionary)["orb_guard"], 2)
	dungeon.get("effects").add_child(wall_orb)
	wall_orb.set("_charge_left", 0.0)
	wall_orb.global_position = room.global_position + Vector3(-1.5, 0.9, 0)
	wall_orb.set("velocity", Vector3(0, 0, 6.0))
	var wall_ref: WeakRef = weakref(wall_orb)
	check(await wait_until(func() -> bool: return wall_ref.get_ref() == null, 4.0), "the red orb ends at the wall")
	check(get_nodes_in_group("enemy_shots").size() > shots_before, "and bursts into shots")

	var gold_orb: Node3D = orb_script.new()
	gold_orb.call("setup", boss, (boss.get("data") as Dictionary)["orb_guard"], 2)
	dungeon.get("effects").add_child(gold_orb)
	gold_orb.set("_charge_left", 0.0)
	gold_orb.global_position = room.global_position + Vector3(-1.5, 0.9, -1.0)
	gold_orb.set("velocity", Vector3(0, 0, 6.0))
	gold_orb.call("bat", Vector3(0, 0, -1), Vector3(0, 0, -1))
	gold_orb.set("velocity", Vector3(0, 0, 6.0))
	var gold_ref: WeakRef = weakref(gold_orb)
	check(await wait_until(func() -> bool: return gold_ref.get_ref() != null and (gold_orb.get("velocity") as Vector3).z < 0.0, 3.0), "the gold orb bounces off the wall")
	if gold_ref.get_ref() != null:
		gold_orb.call("pop", false)

	boss.call("take_damage", 99999.0, Vector3.ZERO, false)
	await physics_frame
	await physics_frame
