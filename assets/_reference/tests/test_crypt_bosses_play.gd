extends "res://assets/_reference/_lib/base_test.gd"
## Totenbeschwörer: soul candles (SoulCandles) make him unhurtable while one burns; shot out (a
## shot hits a ShotTarget), he can be hurt, then he lights them again; a dead helper comes back as
## a ghost. Vampir: the blood band (BloodBond) only holds while both see each other (turning away
## breaks it), it sucks life; the bat form (BatSwarm) hides him, a bat shot down costs him life
## when he forms again where they gathered.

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
	await _candles()
	await _blood_bond()
	await _bats()


func _shoot_at(at: Vector3, velocity: Vector3) -> bool:
	return bool(script("res://scenes/objects/shot_target.gd").call("hit_any", self, at, 0.2, 3.0, velocity))


func _candles() -> void:
	player.global_position = room.global_position + Vector3(0, 0, 3.0)
	var boss: Node3D = dungeon.call("spawn_enemy", "lich", room.global_position + Vector3(0, 0, -2.0))
	await physics_frame
	await physics_frame
	var brain: Object = boss.call("brain")
	brain.set("_wait", 999.0)
	var candles: Node = brain.get("candles")
	check(candles != null, "the soul candles stand in the room")
	check_eq(int(candles.call("lit_count")), 4, "four candles burn")
	var hp: float = float(boss.get("hp"))
	boss.call("take_damage", 10.0, Vector3.ZERO, false)
	check_eq(float(boss.get("hp")), hp, "while a candle burns he cannot be hurt")
	# Shoot them out one by one.
	var list: Array = candles.get("_candles")
	check(_shoot_at((list[0] as Node3D).global_position + Vector3(0, 0.95, 0), Vector3.FORWARD), "a shot hits a candle flame")
	check_eq(int(candles.call("lit_count")), 3, "it went out")
	check(float(candles.call("relight_left")) > 0.0, "he will light it again")
	for i in range(1, list.size()):
		_shoot_at((list[i] as Node3D).global_position + Vector3(0, 0.95, 0), Vector3.FORWARD)
	check_eq(int(candles.call("lit_count")), 0, "all candles out")
	boss.call("take_damage", 10.0, Vector3.ZERO, false)
	check(float(boss.get("hp")) < hp, "now he can be hurt")
	candles.set("_relight_left", 0.1)
	check(await wait_until(func() -> bool: return int(candles.call("lit_count")) == 4, 1.0), "he lights them again")
	# A sword swing puts a candle out too (the Krieger has no shots).
	var candle_at: Vector3 = (list[0] as Node3D).global_position
	script("res://scenes/objects/shot_target.gd").call("hit_arc", self, candle_at + Vector3(0, 0, 1.2), Vector3.FORWARD, 2.0, PI, 3.0)
	check_eq(int(candles.call("lit_count")), 3, "a sword swing puts a candle out")
	candles.set("_relight_left", 0.1)
	check(await wait_until(func() -> bool: return int(candles.call("lit_count")) == 4, 1.0), "and he lights it again")
	# A helper that dies comes back as a ghost.
	var zombie: Node3D = dungeon.call("spawn_enemy", "zombie", room.global_position + Vector3(2.0, 0, 0))
	await physics_frame
	zombie.call("die_now")
	check(await wait_until(func() -> bool: return _count_alive("lich_ghost") >= 1, 3.0), "the dead helper comes back as a ghost")
	boss.call("die_now")
	await create_timer(0.5).timeout
	check(not is_instance_valid(candles) or candles.is_queued_for_deletion(), "with him the candles go out")
	# The ghosts would still fly at the player.
	for enemy: Variant in (dungeon.call("get_enemies") as Array).duplicate():
		if is_instance_valid(enemy):
			(enemy as Object).call("die_now")
	await create_timer(0.5).timeout


func _count_alive(id: String) -> int:
	var count: int = 0
	for enemy: Variant in dungeon.call("get_enemies"):
		if is_instance_valid(enemy) and String((enemy as Object).get("id")) == id and bool((enemy as Object).get("alive")):
			count += 1
	return count


func _find_effect(path: String) -> Node:
	var wanted: Script = script(path)
	for child: Node in (dungeon.get("effects") as Node).get_children():
		if child.get_script() == wanted and not child.is_queued_for_deletion():
			return child
	return null


func _look_at(target: Vector3) -> void:
	var flat := Vector3(target.x, player.global_position.y, target.z)
	player.look_at(flat, Vector3.UP)


func _blood_bond() -> void:
	player.global_position = room.global_position + Vector3(0, 0, 3.0)
	var boss: Node3D = dungeon.call("spawn_enemy", "vampire", room.global_position + Vector3(0, 0, -3.0))
	await physics_frame
	var brain: Object = boss.call("brain")
	brain.set("_wait", 999.0)
	boss.set("_speed", 0.0)
	boss.set("hp", float(boss.get("max_hp")) * 0.6)
	_look_at(boss.global_position)
	brain.set("_attack", "blood_bond")
	brain.call("_start", Vector3.BACK)
	var bond: Node = _find_effect("res://scenes/actors/blood_bond.gd")
	check(bond != null, "the blood band starts")
	var aim: float = float(((boss.get("data") as Dictionary).get("blood_bond", {}) as Dictionary).get("aim", 0.9))
	await create_timer(aim + 0.1).timeout
	check(bool(bond.call("linked")), "looking at him: the band holds")
	var health: int = int(run_state.get("health"))
	var boss_hp: float = float(boss.get("hp"))
	player.set("invulnerable", 0.0)
	check(await wait_until(func() -> bool: return int(run_state.get("health")) < health, 1.5), "it sucks life")
	check(float(boss.get("hp")) > boss_hp, "and he heals")
	player.set("invulnerable", 999.0)
	# Turning away breaks it.
	_look_at(player.global_position * 2.0 - boss.global_position)
	await physics_frame
	await physics_frame
	check(not bool(bond.call("linked")), "looking away: the band breaks")
	boss.call("die_now")
	await create_timer(0.5).timeout


func _bats() -> void:
	player.global_position = room.global_position + Vector3(-4.0, 0, 3.0)
	var boss: Node3D = dungeon.call("spawn_enemy", "vampire", room.global_position + Vector3(0, 0, -2.0))
	await physics_frame
	var brain: Object = boss.call("brain")
	brain.set("_wait", 999.0)
	brain.set("_attack", "bat_swarm")
	brain.call("_start", Vector3.BACK)
	var swarm: Node = _find_effect("res://scenes/actors/bat_swarm.gd")
	check(swarm != null, "he bursts into bats")
	check(bool(boss.get("hidden_phase")), "he is gone (cannot be hurt)")
	var count: int = int(swarm.call("bats_left"))
	check(count >= 5, "many bats fly")
	var bats: Array = swarm.get("_bats")
	check(_shoot_at((bats[0] as Node3D).global_position, Vector3.FORWARD), "a shot hits a bat")
	check_eq(int(swarm.call("bats_left")), count - 1, "it falls")
	var spot: Vector3 = swarm.call("spot")
	var hp: float = float(boss.get("hp"))
	var swarm_id: int = swarm.get_instance_id()
	check(await wait_until(func() -> bool: return not is_instance_id_valid(swarm_id), 5.0), "the bats gather again")
	check(not bool(boss.get("hidden_phase")), "he stands again")
	check(Vector2(boss.global_position.x - spot.x, boss.global_position.z - spot.z).length() < 0.6, "where the bats met")
	check(float(boss.get("hp")) < hp, "the bat shot down cost him life")
	boss.call("die_now")
	await create_timer(0.5).timeout
