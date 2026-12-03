extends "res://assets/_reference/_lib/base_test.gd"
## Varrik's smoke bomb (BossBrain "smoke", BossSmoke, enemies.json bandit_varrik "smoke"): in the
## real run scene a bomb lands where the player stands and pops into a cloud; inside the player is
## blind (Player.blindness, the HUD's smoke screen is shown) and stays blind a while after leaving,
## then it clears. Stepping out of the red disc after it locks dodges it. Phase 2+: more bombs.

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
	var data: Dictionary = script("res://scripts/core/content.gd").call("enemy", "bandit_varrik")
	rules = data.get("smoke", {})
	check(not rules.is_empty(), "Varrik has smoke values")
	check((data.get("attacks", []) as Array).has("smoke"), "and throws smoke")
	player.global_position = room.global_position + Vector3(-3.0, 0, 0)
	boss = dungeon.call("spawn_enemy", "bandit_varrik", room.global_position + Vector3(3.0, 0, 0))
	await physics_frame
	brain = boss.get("_brain")
	brain.set("_wait", 999.0)
	run_state.set("max_hearts", 20)
	run_state.set("health", 40)
	await _blinded()
	await _dodge()
	await _angry()


func _smokes() -> Array:
	return root.get_tree().get_nodes_in_group(&"boss_smokes")


func _throw() -> void:
	player.set("invulnerable", 0.0)
	brain.set("_attack", "smoke")
	brain.call("_start", Vector3.LEFT)
	# The attack stays "running", so the brain throws nothing else (the bombs work on their own).
	brain.set("_left", 999.0)


func _smoke_screen() -> Object:
	for node: Node in scene.find_children("*", "ColorRect", true, false):
		if node.get_script() == script("res://scenes/ui/hud/smoke_screen.gd"):
			return node
	return null


func _blinded() -> void:
	check(_smoke_screen() != null, "the HUD has a smoke screen")
	check(not (_smoke_screen() as CanvasItem).visible, "hidden while clear")
	_throw()
	check_eq(_smokes().size(), 1, "one bomb in phase 1")
	check(float(player.call("blindness")) == 0.0, "while the fuse burns, the player still sees")
	check(await wait_until(func() -> bool: return float(player.call("blindness")) >= 1.0, 3.0), "standing still: blind in the smoke")
	check(await wait_until(func() -> bool: return (_smoke_screen() as CanvasItem).visible, 0.5), "the smoke screen is shown")
	# Out of the cloud: still blind for a while, then clear.
	player.global_position = room.global_position + Vector3(-3.0, 0, 6.0)
	player.set("invulnerable", 999.0)
	var blind: float = float(rules.get("blind", 2.5))
	var clear: float = float(rules.get("clear", 1.2))
	await create_timer(minf(0.4, blind - clear - 0.2)).timeout
	check(float(player.call("blindness")) >= 1.0, "just out of the cloud: still blind")
	check(await wait_until(func() -> bool: return float(player.call("blindness")) == 0.0, blind + 1.0), "then the smoke clears")
	check(await wait_until(func() -> bool: return not (_smoke_screen() as CanvasItem).visible, 0.5), "and the smoke screen is gone")
	check(await wait_until(func() -> bool: return _smokes().is_empty(), float(rules.get("cloud_time", 5.0)) + 1.0), "the cloud goes away")


func _dodge() -> void:
	player.global_position = boss.global_position + Vector3(-5.0, 0, 0)
	await physics_frame
	_throw()
	var aim: float = float(rules.get("aim", 0.8))
	var lock: float = float(rules.get("lock", 0.45))
	check(await wait_until(func() -> bool: return float((_smokes()[0] as Object).get("_time")) > aim - lock + 0.05, 2.0), "the target locks")
	player.global_position += Vector3(0, 0, float(rules.get("radius", 2.6)) + 1.5)
	check(await wait_until(func() -> bool: return bool((_smokes()[0] as Object).call("is_cloud")), 3.0), "the bomb pops")
	await create_timer(0.3).timeout
	check(float(player.call("blindness")) == 0.0, "stepped out of the disc: not blind")
	check(await wait_until(func() -> bool: return _smokes().is_empty(), float(rules.get("cloud_time", 5.0)) + 1.0), "the cloud goes away")


func _angry() -> void:
	brain.set("phase", 2)
	check(brain.call("angry"), "the boss is angry")
	_throw()
	check_eq(_smokes().size(), int(rules.get("bombs_angry", 3)), "angry: more bombs at once")
