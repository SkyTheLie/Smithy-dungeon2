extends "res://assets/_reference/_lib/base_test.gd"
## Grimbald Eisenfaust's vertical stroke (BossBrain "slash", BossSlash, enemies.json bandit_grimbald
## "slash"): in the real run scene the line runs to the wall, so the stroke hits a player standing
## far away; stepping aside after the line locks dodges it. Phase 2+: more strokes at once.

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
	var data: Dictionary = script("res://scripts/core/content.gd").call("enemy", "bandit_grimbald")
	rules = data.get("slash", {})
	check(not rules.is_empty(), "Grimbald has slash values")
	check((data.get("attacks", []) as Array).has("slash"), "and strikes with it")
	run_state.set("max_hearts", 20)
	run_state.set("health", 40)
	# The boss at one wall, the player far away at the other.
	boss = dungeon.call("spawn_enemy", "bandit_grimbald", room.global_position + Vector3(5.0, 0, 0))
	player.global_position = room.global_position + Vector3(-5.5, 0, 0)
	await physics_frame
	brain = boss.get("_brain")
	brain.set("_wait", 999.0)
	await _far_hit()
	await _dodge()
	await _angry()


func _slashes() -> Array:
	return root.get_tree().get_nodes_in_group(&"boss_slashes")


func _strike() -> void:
	player.set("invulnerable", 0.0)
	brain.set("_attack", "slash")
	brain.call("_start", Vector3.LEFT)
	# The attack stays "running", so the brain does nothing else.
	brain.set("_left", 999.0)


func _far_hit() -> void:
	var distance: float = Vector2(player.global_position.x - boss.global_position.x, player.global_position.z - boss.global_position.z).length()
	check(distance > 9.0, "the player stands far away (%.1f m)" % distance)
	var health: int = int(run_state.get("health"))
	_strike()
	check_eq(_slashes().size(), 1, "one stroke in phase 1")
	var slash: Object = _slashes()[0]
	check(float(slash.get("length")) > distance, "the line runs past the player to the wall")
	check_eq(int(run_state.get("health")), health, "while charging, nothing happens")
	check(await wait_until(func() -> bool: return int(run_state.get("health")) < health, 3.0), "the stroke hits the player far away")
	check(await wait_until(func() -> bool: return _slashes().is_empty(), 3.0), "and it is over")


func _dodge() -> void:
	player.set("invulnerable", 0.0)
	var health: int = int(run_state.get("health"))
	_strike()
	var slash: Object = _slashes()[0]
	var charge: float = float(rules.get("charge", 0.9))
	var lock: float = float(rules.get("lock", 0.35))
	check(await wait_until(func() -> bool: return float(slash.get("_time")) > charge - lock + 0.05, 2.0), "the line locks")
	player.global_position += Vector3(0, 0, float(rules.get("width", 1.2)) + 1.0)
	check(await wait_until(func() -> bool: return _slashes().is_empty(), 3.0), "the stroke comes and goes")
	check_eq(int(run_state.get("health")), health, "stepped aside: not hit")


func _angry() -> void:
	brain.set("phase", 2)
	_strike()
	check_eq(_slashes().size(), int(rules.get("fan_angry", 3)), "angry: more strokes at once")
