extends "res://assets/_reference/_lib/base_test.gd"
## AK-47 (admin only, data/items.json ak47): in no room, shop or lexicon pool; with it the player
## walks like in CS2 (CsMovement: speeds up, counter-strafing stops faster than letting go, Space
## jumps), shoots `rpm` bullets a minute from a 30 magazine, reloads in reload_time, is precise
## only when (nearly) standing still, and a head hit does head_mult times the damage.

var scene: Node
var dungeon: Node
var player: Node
var run_state: Object
var rifle: Node
var rules: Dictionary


func run() -> void:
	var content: Script = script("res://scripts/core/content.gd")
	var item: Dictionary = content.call("item", "ak47")
	check(bool(item.get("admin_only", false)), "the AK-47 is admin only")
	for pool: String in ["item", "secret", "shop", "boss", "pact", "shrine"]:
		check(not (content.call("pool", pool) as Array).has("ak47"), "not in pool %s" % pool)
	rules = item.get("rifle", {})
	check_eq(int(rules.get("rpm", 0)), 650, "650 shots a minute")
	check_eq(int(rules.get("magazine", 0)), 30, "30 bullets")
	check(is_equal_approx(float(rules.get("reload_time", 0.0)), 1.8), "1.8 s reload")
	check(is_equal_approx(float(rules.get("head_mult", 0.0)), 3.0), "head shots x3")
	for id: String in ["shot", "empty", "reload_out", "reload_in", "bolt", "headshot", "jump", "land"]:
		check((rules.get("sounds", {}) as Dictionary).has(id), "sound %s" % id)
	_movement_maths()

	var game: Node = root.get_node("Game")
	content.set("active_dungeon", "")
	run_state = script("res://scripts/systems/run_state.gd").new(31)
	game.set("run", run_state)
	scene = (load("res://scenes/run/run.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	await physics_frame
	await physics_frame
	dungeon = scene.get_node("%Dungeon")
	player = dungeon.get("player")
	run_state.call("add_item", "ak47")
	check_eq(String(run_state.get("stats").get("mode")), "rifle", "the AK-47 switches to rifle mode")
	await physics_frame
	await physics_frame
	rifle = player.get("weapon").get("rifle")
	(rifle.get("rng") as RandomNumberGenerator).seed = 5
	check_eq(int(rifle.get("ammo")), 30, "a full magazine")
	check(scene.get_node("HUD").get("ammo_label").visible, "the HUD shows the bullets")
	await _walk()
	await _jump()
	await _fire_rate()
	await _head_shot()
	run_state.call("clear_items")
	await physics_frame
	await physics_frame
	check(not scene.get_node("HUD").get("ammo_label").visible, "without the AK-47 no bullets shown")


## CsMovement alone: running up to max_speed, friction, counter-strafe, air strafing.
func _movement_maths() -> void:
	var cs: Script = script("res://scripts/systems/cs_movement.gd")
	var move: Dictionary = rules.get("move", {})
	var top: float = cs.call("max_speed", move, false, false, 0.0)
	check(absf(top - 215.0 * 0.0254) < 0.01, "top speed 215 units (%.2f m/s)" % top)
	check(float(cs.call("max_speed", move, true, false, 0.0)) < top * 0.6, "Shift walks slower")
	check(float(cs.call("max_speed", move, false, true, 0.0)) < top * 0.4, "Ctrl crouches slower")
	var dt: float = 1.0 / 60.0
	var v := Vector3.ZERO
	var forward := Vector3(0, 0, -1)
	var frames: int = 0
	while v.length() < top * 0.95 and frames < 300:
		v = cs.call("friction", v, move, dt)
		v = cs.call("accelerate", v, forward, top, move, dt)
		frames += 1
	check(frames > 6 and frames < 60, "speeds up, not at once (%d frames to full speed)" % frames)
	# Letting go vs. the opposite key.
	var release: int = _frames_to_stop(cs, move, v, Vector3.ZERO, top)
	var counter: int = _frames_to_stop(cs, move, v, -forward, top)
	check(counter < release, "counter-strafing stops faster (%d frames) than letting go (%d)" % [counter, release])
	# Air: holding sideways while flying forward bends the path but the speed along it stays capped.
	var air: Vector3 = cs.call("air_accelerate", Vector3(0, 0, -top), Vector3(1, 0, 0), top, move, dt)
	check(air.x > 0.0 and air.x <= 30.0 * 0.0254 + 0.001, "air strafe: a little push sideways")


func _frames_to_stop(cs: Script, move: Dictionary, start: Vector3, wish: Vector3, top: float) -> int:
	var v: Vector3 = start
	var frames: int = 0
	var low: float = top * float((rules.get("aim", {}) as Dictionary).get("accurate_part", 0.34))
	while Vector2(v.x, v.z).length() > low and frames < 600:
		v = cs.call("friction", v, move, 1.0 / 60.0)
		if wish != Vector3.ZERO and v.dot(wish) < 0.0:
			v = cs.call("accelerate", v, wish, top, move, 1.0 / 60.0)
		frames += 1
	return frames


func _walk() -> void:
	var standing: float = rifle.call("inaccuracy")
	Input.action_press("move_forward")
	var fast: bool = await wait_until(func() -> bool: return float(player.call("flat_speed")) > 5.0, 2.0)
	check(fast, "W runs up to CS speed (%.2f m/s)" % player.call("flat_speed"))
	var running: float = rifle.call("inaccuracy")
	check(running > standing * 10.0, "running is inaccurate (%.0f vs %.0f standing)" % [running, standing])
	Input.action_release("move_forward")
	Input.action_press("move_back")
	await wait_until(func() -> bool: return float(player.call("flat_speed")) < 1.0, 1.0)
	Input.action_release("move_back")
	await physics_frame
	check(float(rifle.call("inaccuracy")) < standing + 30.0, "counter-strafed: precise again (%.0f)" % rifle.call("inaccuracy"))
	await wait_until(func() -> bool: return float(player.call("flat_speed")) < 0.05, 1.0)


func _jump() -> void:
	Input.action_press("jump")
	await physics_frame
	await physics_frame
	Input.action_release("jump")
	check(player.call("is_airborne"), "Space jumps")
	var high: bool = await wait_until(func() -> bool: return (player as Node3D).global_position.y > 0.8, 1.0)
	check(high, "up to about a metre (%.2f)" % (player as Node3D).global_position.y)
	check(float(rifle.call("inaccuracy")) > 100.0, "very inaccurate in the air")
	var landed: bool = await wait_until(func() -> bool: return not player.call("is_airborne"), 2.0)
	check(landed and (player as Node3D).global_position.y < 0.01, "lands again")


func _fire_rate() -> void:
	# Nobody in the room: the bullets hit the walls.
	Input.action_press("shoot")
	await wait_until(func() -> bool: return int(rifle.get("ammo")) <= 30 - 1, 1.0)
	var start: int = int(rifle.get("ammo"))
	for i in 60:
		await physics_frame
	var fired: int = start - int(rifle.get("ammo"))
	check(fired >= 10 and fired <= 12, "650 rpm: about 11 shots a second (%d)" % fired)
	await wait_until(func() -> bool: return int(rifle.get("ammo")) == 0, 3.0)
	Input.action_release("shoot")
	check_eq(int(rifle.get("ammo")), 0, "the magazine runs empty")
	await physics_frame
	Input.action_press("reload")
	await physics_frame
	await physics_frame
	Input.action_release("reload")
	check(rifle.call("is_reloading"), "R reloads")
	for i in 60:
		await physics_frame
	check(rifle.call("is_reloading"), "still reloading after 1 s")
	check(await wait_until(func() -> bool: return int(rifle.get("ammo")) == 30, 1.5), "full again after 1.8 s")


func _head_shot() -> void:
	var room_center: Vector3 = (dungeon.get("rooms") as Dictionary)[dungeon.get("current_cell")].global_position
	var enemy: Node3D = dungeon.call("spawn_enemy", "ogre", room_center + Vector3(0, 0, -2.0))
	enemy.process_mode = Node.PROCESS_MODE_DISABLED
	await physics_frame
	var height: float = enemy.get("height")
	var hp: float = enemy.get("hp")
	var body: Dictionary = await _shoot_at(enemy, height * 0.4)
	check(body.get("enemy") == enemy and not bool(body.get("head", true)), "a body hit")
	var body_damage: float = hp - float(enemy.get("hp"))
	hp = enemy.get("hp")
	var head: Dictionary = await _shoot_at(enemy, height * 0.93)
	check(head.get("enemy") == enemy and bool(head.get("head", false)), "a head hit")
	var head_damage: float = hp - float(enemy.get("hp"))
	check(absf(head_damage - body_damage * 3.0) < 0.05, "the head takes three times the damage (%.2f vs %.2f)" % [head_damage, body_damage])
	enemy.call("take_damage", 999.0, Vector3.ZERO, false)


## Stands 4 m in front of the enemy, aims at `y` above its feet and fires one calm bullet.
func _shoot_at(enemy: Node3D, y: float) -> Dictionary:
	var p := player as Node3D
	p.global_position = enemy.global_position + Vector3(0, 0, 4.0)
	p.velocity = Vector3.ZERO
	p.look_at(Vector3(enemy.global_position.x, 0, enemy.global_position.z), Vector3.UP)
	await physics_frame
	var camera: Camera3D = player.get("camera")
	var eye: Vector3 = camera.global_position
	var target: Vector3 = enemy.global_position + Vector3(0, y, 0)
	player.call("set_view_punch", Vector2.ZERO)
	rifle.set("_recoil_index", 0.0)
	rifle.set("_fire_penalty", 0.0)
	camera.rotation.x = atan2(target.y - eye.y, Vector2(target.x - eye.x, target.z - eye.z).length())
	return rifle.call("shoot")
