extends "res://assets/_reference/_lib/base_test.gd"
## Irrlichtkönigin: lights out (WispDarkness) - darker, false queens round the player, they all
## shoot together and only her shots hurt, then light and they vanish. Glutdrache: the ember ring
## (EmberRing) circles him with a gap and breathes. Torwächter: from its shield phase the walls
## move in (ClosingWalls), its orb hitting it sends them back. Moormutter: bubbles (BogBubble)
## grow, burst, the poison cloud hurts.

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
	await _lights_out()
	await _ember_ring()
	await _walls()
	await _bubbles()


func _find_effects(path: String) -> Array:
	var wanted: Script = script(path)
	var list: Array = []
	for child: Node in (dungeon.get("effects") as Node).get_children():
		if child.get_script() == wanted and not child.is_queued_for_deletion():
			list.append(child)
	return list


func _count_alive(id: String) -> int:
	var count: int = 0
	for enemy: Variant in dungeon.call("get_enemies"):
		if is_instance_valid(enemy) and String((enemy as Object).get("id")) == id and bool((enemy as Object).get("alive")):
			count += 1
	return count


func _lights_out() -> void:
	player.global_position = room.global_position
	var boss: Node3D = dungeon.call("spawn_enemy", "wisp_queen", room.global_position + Vector3(0, 0, -3.0))
	await physics_frame
	var brain: Object = boss.call("brain")
	brain.set("_wait", 999.0)
	var holder := scene.get_node_or_null("Environment") as WorldEnvironment
	var light_before: float = holder.environment.ambient_light_energy if holder else 0.0
	brain.set("_attack", "lights_out")
	brain.call("_start", Vector3.BACK)
	var dark: Node = _find_effects("res://scenes/actors/wisp_darkness.gd")[0]
	await create_timer(0.9).timeout
	if holder:
		check(holder.environment.ambient_light_energy < light_before * 0.5, "the room goes dark")
	check_eq(_count_alive("wisp_decoy"), 3, "three false queens appear")
	check(Vector2(boss.global_position.x - player.global_position.x, boss.global_position.z - player.global_position.z).length() > 3.0, "she stands in the ring round the player too")
	# A volley: everyone shoots at once, only her shots hurt.
	dark.set("_volley_left", 0.01)
	await physics_frame
	await physics_frame
	await physics_frame
	var harmless: int = 0
	var real: int = 0
	for shot: Node in get_nodes_in_group(&"enemy_shots"):
		if bool(shot.get("harmless")):
			harmless += 1
		else:
			real += 1
	check(harmless >= 6 and real >= 3, "they all shoot together (%d false, %d real)" % [harmless, real])
	dark.set("_age", 99.0)
	check(await wait_until(func() -> bool: return _count_alive("wisp_decoy") == 0, 1.0), "the light comes back, the false ones vanish")
	await create_timer(0.7).timeout
	if holder:
		check(is_equal_approx(holder.environment.ambient_light_energy, light_before), "the room is bright again")
	boss.call("die_now")
	await create_timer(0.5).timeout


func _ember_ring() -> void:
	player.global_position = room.global_position + Vector3(0, 0, 4.0)
	var boss: Node3D = dungeon.call("spawn_enemy", "ember_drake", room.global_position + Vector3(0, 0, -1.0))
	await physics_frame
	var brain: Object = boss.call("brain")
	brain.set("_wait", 999.0)
	boss.set("_speed", 0.0)
	brain.set("_attack", "ember_ring")
	brain.call("_start", Vector3.BACK)
	var ring: Node = _find_effects("res://scenes/actors/ember_ring.gd")[0]
	var rules: Dictionary = (boss.get("data") as Dictionary).get("ember_ring", {})
	var balls: Array = ring.call("ball_positions")
	check_eq(balls.size(), int(rules["count"]) - int(rules["gap"]), "a ring of fireballs with a gap")
	await create_timer(float(rules["grow"]) + 0.05).timeout
	var near: float = float(ring.call("radius_now"))
	await create_timer(float(rules["breathe"]) * 0.5).timeout
	var far: float = float(ring.call("radius_now"))
	check(near < float(rules["min"]) + 0.3 and far > float(rules["max"]) - 0.5, "it breathes out (%.1f -> %.1f m)" % [near, far])
	for ball: Variant in ring.call("ball_positions"):
		var at: Vector3 = ball
		check(absf(Vector2(at.x - boss.global_position.x, at.z - boss.global_position.z).length() - far) < 0.2, "every ball circles at that distance")
	boss.call("die_now")
	await create_timer(0.5).timeout


func _walls() -> void:
	player.global_position = room.global_position + Vector3(0, 0, 3.0)
	var boss: Node3D = dungeon.call("spawn_enemy", "gate_warden", room.global_position + Vector3(0, 0, -2.0))
	await physics_frame
	var brain: Object = boss.call("brain")
	brain.set("_wait", 999.0)
	check(brain.get("walls") == null, "phase 1: the walls stand still")
	# Its shield phase: the walls start to move in.
	boss.set("hp", float(boss.get("max_hp")) * 0.45)
	check(await wait_until(func() -> bool: return brain.get("walls") != null, 1.0), "phase 2: the walls move")
	brain.set("_wait", 999.0)
	var walls: Node = brain.get("walls")
	await create_timer(2.0).timeout
	var squeeze: float = float(walls.call("squeeze"))
	check(squeeze > 0.2, "they moved in (%.2f m)" % squeeze)
	var rect: Rect2 = dungeon.call("room_rect", 0.0)
	var full: Rect2 = dungeon.call("rect_of", dungeon.get("current_cell"), 0.0)
	check(rect.size.x < full.size.x - 0.4, "the room got smaller")
	# The player is kept inside.
	player.global_position = Vector3(full.position.x + 0.1, 0, full.get_center().y)
	await physics_frame
	await physics_frame
	check(player.global_position.x >= full.position.x + squeeze, "the player stays between the walls")
	# Its own orb hits it: the walls go back.
	brain.call("orb_struck", 0.5)
	check(await wait_until(func() -> bool: return float(walls.call("squeeze")) < 0.01, 2.0), "the orb sends the walls back")
	boss.call("die_now")
	check(await wait_until(func() -> bool: return float(dungeon.get("squeeze")) == 0.0, 1.0), "with it gone the room is whole")
	await create_timer(1.5).timeout


func _bubbles() -> void:
	player.global_position = room.global_position + Vector3(0, 0, 3.0)
	var boss: Node3D = dungeon.call("spawn_enemy", "bog_mother", room.global_position + Vector3(0, 0, -3.0))
	await physics_frame
	var brain: Object = boss.call("brain")
	brain.set("_wait", 999.0)
	boss.set("_speed", 0.0)
	brain.set("_attack", "bubbles")
	brain.call("_start", Vector3.BACK)
	var bubbles: Array = _find_effects("res://scenes/objects/bog_bubble.gd")
	check_eq(bubbles.size(), 4, "four bubbles grow")
	var first: Node3D = bubbles[0]
	check(Vector2(first.global_position.x - player.global_position.x, first.global_position.z - player.global_position.z).length() < 0.1, "the first one under the player")
	check(not bool(first.call("popped")), "not burst yet (the warning)")
	var health: int = int(run_state.get("health"))
	player.set("invulnerable", 0.0)
	check(await wait_until(func() -> bool: return bool(first.call("popped")), 2.0), "it bursts")
	check(await wait_until(func() -> bool: return int(run_state.get("health")) < health, 1.5), "the poison cloud hurts")
	player.set("invulnerable", 999.0)
	var first_id: int = first.get_instance_id()
	check(await wait_until(func() -> bool: return not is_instance_id_valid(first_id), 5.0), "the cloud drifts apart")
	boss.call("die_now")
	await create_timer(0.5).timeout
