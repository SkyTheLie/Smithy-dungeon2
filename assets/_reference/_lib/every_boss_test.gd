extends "res://assets/_reference/_lib/base_test.gd"
## Every boss fights a few seconds in the boss room of the real run scene without errors (the
## player cannot die). The bosses are split over PARTS test files (test_every_boss_<n>_play.gd),
## so they run side by side; each file sets `part` (0 .. PARTS - 1) and fights every PARTS-th boss.

const PARTS := 3
const FIGHT_FRAMES := 240

var part: int = 0


func run() -> void:
	var game: Node = root.get_node("Game")
	var run_state: Object = script("res://scripts/systems/run_state.gd").new(77)
	run_state.set("floor_index", 1)
	game.set("run", run_state)
	var scene: Node = (load("res://scenes/run/run.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	await physics_frame
	await physics_frame
	var dungeon: Node = scene.get_node("%Dungeon")
	var player: Node = scene.get_node("%Player")
	var layout: Object = dungeon.get("layout")
	check(layout != null, "floor built")
	var cell: Vector2i = layout.call("cell_of", "boss")
	var center: Vector3 = (dungeon.get("rooms") as Dictionary)[cell].global_position
	(player as Node3D).global_position = center + Vector3(0, 0, 3.0)
	var enemies: Dictionary = script("res://scripts/core/content.gd").call("enemies")
	var bosses: Array[String] = []
	for id: String in enemies:
		if enemies[id].get("ai", "") == "boss":
			bosses.append(id)
	bosses.sort()
	check(bosses.size() > 0, "there are bosses")
	for i in bosses.size():
		if i % PARTS != part:
			continue
		var id: String = bosses[i]
		var boss: Node3D = dungeon.call("spawn_enemy", id, center + Vector3(0, 0, -3.0))
		for f in FIGHT_FRAMES:
			player.set("invulnerable", 10.0)
			await physics_frame
		check(is_instance_valid(boss), "boss %s fought for 4 seconds" % id)
		for other: Node in (dungeon.call("get_enemies") as Array).duplicate():
			other.set("hidden_phase", false)
			other.call("take_damage", 99999.0, Vector3.ZERO, false)
		await physics_frame
	player.set("invulnerable", 0.0)
