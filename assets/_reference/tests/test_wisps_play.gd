extends "res://assets/_reference/_lib/base_test.gd"
## Irrlichter in the moor (scenes/objects/wisp_lure.gd, floors.json "wisps"): only in themes with
## "wisps": true; they wait until the room is beaten, fly off when the player comes near, and at
## the last spot leave coins (treasure) or start an ambush (doors shut, enemies).

var game: Node
var content: Script


func run() -> void:
	game = root.get_node("Game")
	content = script("res://scripts/core/content.gd")
	var rules: Dictionary = content.call("floors_extra", "wisps")
	check(float(rules.get("chance", 0.0)) > 0.0 and int(rules.get("spots", 0)) > 0, "wisps rules set")
	var enemies: Dictionary = content.call("enemies")
	for id: Variant in rules.get("ambush", []):
		check(enemies.has(String(id)), "ambush enemy %s exists" % id)
	check(not bool((content.call("floor_data", 0, "glut") as Dictionary).get("wisps", false)), "no wisps in the Glut")
	check(bool((content.call("floor_data", 0, "moor") as Dictionary).get("wisps", false)), "wisps in the moor")
	await _follow(true)
	await _follow(false)
	content.set("active_dungeon", "")


## Finds a moor run with an Irrlicht, follows it to the end; `treasure` decides what it leads to.
func _follow(treasure: bool) -> void:
	content.set("active_dungeon", "moor")
	for seed_value in range(1, 30):
		game.set("run", script("res://scripts/systems/run_state.gd").new(seed_value))
		var scene: Node = (load("res://scenes/run/run.tscn") as PackedScene).instantiate()
		root.add_child(scene)
		current_scene = scene
		await physics_frame
		var dungeon: Node = scene.get_node("%Dungeon")
		var lure: Node3D = null
		for room: Node in (dungeon.get("rooms") as Dictionary).values():
			var found: Node = room.get_node_or_null("WispLure")
			if found:
				lure = found
				break
		if lure == null:
			scene.queue_free()
			await process_frame
			continue
		lure.set("treasure", treasure)
		var room: Node3D = lure.get("room")
		var cell: Vector2i = room.get("cell")
		var start: Vector3 = lure.global_position
		# Not yet beaten: it stays.
		dungeon.call("teleport_to_cell", cell)
		dungeon.call("end_fight_now")
		for enemy: Node in (dungeon.call("get_enemies") as Array).duplicate():
			enemy.call("take_damage", 99999.0, Vector3.ZERO, false)
		await wait_until(func() -> bool: return (dungeon.call("get_enemies") as Array).is_empty(), 3.0)
		room.set("cleared", false)
		var player: Node3D = dungeon.get("player")
		player.global_position = Vector3(start.x + 0.5, 0, start.z)
		await physics_frame
		await physics_frame
		check(lure.global_position.distance_to(start) < 0.01, "waits while the room is not beaten")
		room.set("cleared", true)
		var loot_before: int = (room.get("loot") as Array).size()
		# By id: the lure is freed at its last spot (a lambda must not hold it).
		var lure_id: int = lure.get_instance_id()
		var reached: bool = await wait_until(func() -> bool:
			if not is_instance_id_valid(lure_id):
				return true
			var at: Vector3 = (instance_from_id(lure_id) as Node3D).global_position
			player.global_position = Vector3(at.x + 0.5, 0, at.z)
			return false, 20.0)
		check(reached, "following it, it reaches its last spot")
		await physics_frame
		if treasure:
			check((room.get("loot") as Array).size() > loot_before, "treasure: coins lie there")
		else:
			check(not (dungeon.call("get_enemies") as Array).is_empty(), "ambush: enemies come")
			check(dungeon.call("is_fighting"), "ambush: a fight starts")
		scene.queue_free()
		await process_frame
		return
	check(false, "a moor run with an Irrlicht found")
