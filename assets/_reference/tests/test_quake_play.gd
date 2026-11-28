extends "res://assets/_reference/_lib/base_test.gd"
## Erdbeben im Glutschlund (scenes/run/quake.gd, floors.json "quake"): only in themes with
## "quake": true; a quake drops stones, the first next to the player, and a stone that lands on
## the player costs half hearts; it also hurts enemies.

var game: Node
var content: Script


func run() -> void:
	game = root.get_node("Game")
	content = script("res://scripts/core/content.gd")
	var rules: Dictionary = content.call("floors_extra", "quake")
	check(int(rules.get("damage", 0)) > 0 and float(rules.get("warn", 0.0)) > 0.5, "quake rules set")
	check(ResourceLoader.exists(String(rules.get("stone", ""))), "stone picture exists")
	check(await _has_quake("", 0) == false, "no quake in the Glut")
	check(await _has_quake("vulkan", 0), "quake in the Glutschlund")
	await _check_stones()
	content.set("active_dungeon", "")


func _start(dungeon_id: String, index: int) -> Node:
	content.set("active_dungeon", dungeon_id)
	var run_state: Object = script("res://scripts/systems/run_state.gd").new(21)
	run_state.set("floor_index", index)
	game.set("run", run_state)
	var scene: Node = (load("res://scenes/run/run.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	await physics_frame
	return scene


func _has_quake(dungeon_id: String, index: int) -> bool:
	var scene: Node = await _start(dungeon_id, index)
	var found: bool = scene.get_node("%Dungeon").get_node_or_null("Quake") != null
	scene.queue_free()
	await process_frame
	return found


func _check_stones() -> void:
	var scene: Node = await _start("vulkan", 0)
	var dungeon: Node = scene.get_node("%Dungeon")
	var quake: Node = dungeon.get_node("Quake")
	var player: Node3D = dungeon.get("player")
	var run_state: Object = game.get("run")
	var rules: Dictionary = content.call("floors_extra", "quake")
	var spots: Array = quake.call("shake")
	check(spots.size() >= int((rules["stones"] as Array)[0]), "several stones fall")
	if spots.is_empty():
		scene.queue_free()
		return
	var first: Vector3 = spots[0]
	check(Vector2(first.x - player.global_position.x, first.z - player.global_position.z).length() < 1.0, "the first one lands next to the player")
	player.set("invulnerable", 0.0)
	var before: int = int(run_state.get("health")) + int(run_state.get("shield")) + int(run_state.get("blue"))
	player.global_position = Vector3(first.x, 0, first.z)
	# Keep standing in the shadow until it lands.
	await wait_until(func() -> bool:
		player.global_position = Vector3(first.x, 0, first.z)
		return int(run_state.get("health")) + int(run_state.get("shield")) + int(run_state.get("blue")) < before, float(rules["warn"]) + 1.5)
	var after: int = int(run_state.get("health")) + int(run_state.get("shield")) + int(run_state.get("blue"))
	check_eq(before - after, int(rules["damage"]), "a stone on the head costs damage")
	# Enemies under a stone get hurt too.
	var enemy: Node3D = dungeon.call("spawn_enemy", "fire_salamander", player.global_position + Vector3(3, 0, 0))
	var hp_before: float = float(enemy.get("hp"))
	quake.call("land", enemy.global_position)
	check(float(enemy.get("hp")) < hp_before, "a stone hurts enemies")
	scene.queue_free()
	await process_frame
