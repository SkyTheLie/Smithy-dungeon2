extends "res://assets/_reference/_lib/base_test.gd"
## Companions (Weapon, player.json effects helper_* / guardian_*): spark helpers circle the player
## (no longer trail behind) and an enemy shot touching one bursts on it; Moppel (item "moppel",
## stat "guardians", FatCompanion) circles slowly and his fat belly catches enemy shots meant for
## the player, who is not hurt.

var scene: Node
var dungeon: Node
var player: Node3D
var run_state: Object
var weapon: Node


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
	weapon = player.get("weapon")
	var effects: Dictionary = (script("res://scripts/core/content.gd").call("player") as Dictionary).get("effects", {})
	check_eq(int((run_state.get("stats") as Object).get("guardians")), 0, "no Moppel at first")
	run_state.call("add_item", "funkenstein")
	run_state.call("add_item", "moppel")
	check_eq(int((run_state.get("stats") as Object).get("guardians")), 1, "the item gives one Moppel")
	check(await wait_until(func() -> bool: return (weapon.call("get_guardians") as Array).size() == 1 and (weapon.call("get_helpers") as Array).size() == 1, 1.0), "a spark and Moppel are there")
	await _circle(weapon.call("get_helpers")[0] as Node3D, float(effects.get("helper_orbit", 1.8)), "the spark")
	await _circle(weapon.call("get_guardians")[0] as Node3D, float(effects.get("guardian_orbit", 1.5)), "Moppel")
	await _blocks(weapon.call("get_helpers")[0] as Node3D, "the spark's body")
	var moppel: Node3D = weapon.call("get_guardians")[0]
	await _blocks(moppel, "Moppel's belly")
	check(int(moppel.get("blocked")) >= 1, "Moppel counts the caught shot")


## The companion stays on its circle around the player and moves along it.
func _circle(companion: Node3D, radius: float, what: String) -> void:
	await create_timer(0.8).timeout
	var flat: Vector3 = (companion.global_position - player.global_position) * Vector3(1, 0, 1)
	check(absf(flat.length() - radius) < 0.35, "%s circles the player (%.2f m, wanted %.2f)" % [what, flat.length(), radius])
	var before: Vector3 = flat.normalized()
	await create_timer(0.5).timeout
	var after: Vector3 = ((companion.global_position - player.global_position) * Vector3(1, 0, 1)).normalized()
	check(before.angle_to(after) > 0.2, "%s moves around (%.2f rad)" % [what, before.angle_to(after)])


## An enemy shot flying at the companion bursts on it; the player is not hurt.
func _blocks(companion: Node3D, what: String) -> void:
	# Only this companion near the shot: wait until the spark and Moppel are apart.
	await wait_until(func() -> bool: return (weapon.call("get_helpers")[0] as Node3D).global_position.distance_to((weapon.call("get_guardians")[0] as Node3D).global_position) > 1.4, 5.0)
	var health: int = int(run_state.get("health"))
	var shot: Node3D = script("res://scenes/actors/enemy_shot.gd").new()
	var at: Vector3 = companion.global_position
	var toward: Vector3 = ((player.global_position + Vector3(0, at.y - player.global_position.y, 0)) - at).normalized()
	shot.set("velocity", toward * 2.0)
	shot.set("player", player)
	(dungeon.get("effects") as Node3D).add_child(shot)
	shot.global_position = at - toward * 0.2
	var id: int = shot.get_instance_id()
	check(await wait_until(func() -> bool: return not is_instance_id_valid(id) or (instance_from_id(id) as Node).is_queued_for_deletion(), 0.5), "%s stops an enemy shot" % what)
	check_eq(int(run_state.get("health")), health, "the player is not hurt")
