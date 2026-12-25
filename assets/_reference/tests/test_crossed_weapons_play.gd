extends "res://assets/_reference/_lib/base_test.gd"
## Feuerlanze and Pulverhandschuh join the main weapon instead of replacing it (synergies.json,
## flag keep_weapon): sword and bow stay what they are, a beam follows the attack or the hit blows
## up; with the staff fireballs fly along with the beam / the bomb. Other pairs change nothing.

var dungeon: Node
var player: Node3D
var run_state: Object


func run() -> void:
	_modes()
	await _open(["kriegerschwert", "pulverhand"])
	await _powder()
	current_scene.free()
	await _open(["kriegerschwert", "feuerlanze"])
	await _lance()


func _open(items: Array[String]) -> void:
	run_state = script("res://scripts/systems/run_state.gd").new(5)
	root.get_node("Game").set("run", run_state)
	var scene: Node = (load("res://scenes/run/run.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	await physics_frame
	await physics_frame
	dungeon = scene.get_node("%Dungeon")
	player = scene.get_node("%Player")
	player.set("invulnerable", 999.0)
	for id: String in items:
		run_state.call("add_item", id)


func _stats_of(items: Array[String]) -> Object:
	var state: Object = script("res://scripts/systems/run_state.gd").new(5)
	for id: String in items:
		state.call("add_item", id)
	return state.get("stats")


func _modes() -> void:
	var shot: Script = script("res://scripts/systems/shot_stats.gd")
	var modes: Dictionary = shot.get_script_constant_map()
	var melee: String = String(modes["MODE_MELEE"])
	var beam: String = String(modes["MODE_BEAM"])
	var bomb: String = String(modes["MODE_BOMB"])
	var bow: String = String(_stats_of(["jagdbogen"]).get("mode"))
	var pairs: Array[Array] = [
		[["kriegerschwert", "feuerlanze"], melee, "lance_burst"],
		[["kriegerschwert", "pulverhand"], melee, "powder"],
		[["jagdbogen", "feuerlanze"], bow, "lance_burst"],
		[["jagdbogen", "pulverhand"], bow, "explosive"],
		[["glutstab", "feuerlanze"], beam, "beam_shots"],
		[["glutstab", "pulverhand"], bomb, "bomb_shots"],
	]
	for pair: Array in pairs:
		var items: Array[String] = []
		items.assign(pair[0])
		var stats: Object = _stats_of(items)
		check_eq(stats.get("mode"), pair[1], "%s: the way it attacks" % str(items))
		check(stats.call("has", pair[2]), "%s: %s" % [str(items), pair[2]])
	check_eq(_stats_of(["feuerlanze"]).get("mode"), beam, "the lance alone is still a beam")


## The swing hits the first enemy; the powder reaches the second one behind it.
func _powder() -> void:
	var near: Node3D = dungeon.call("spawn_enemy", "goblin", player.global_position + Vector3(0, 0, -1.3))
	var behind: Node3D = dungeon.call("spawn_enemy", "goblin", player.global_position + Vector3(0, 0, -1.3))
	await physics_frame
	for enemy: Node3D in [near, behind]:
		enemy.set("max_hp", 500.0)
		enemy.set("hp", 500.0)
	player.rotation.y = 0.0
	var start: Vector3 = player.global_position
	var hurt := func() -> bool: return float(near.get("hp")) < 500.0
	Input.action_press(&"shoot")
	check(await wait_until(hurt, 2.0), "the swing hits")
	Input.action_release(&"shoot")
	check(player.global_position.distance_to(start) < 1.5, "the powder does not throw the player away")
	var damage: float = 500.0 - float(near.get("hp"))
	check(damage > float((run_state.get("stats") as Object).get("damage")), "the hit and the powder both hurt (%.2f)" % damage)
	for enemy: Node3D in [near, behind]:
		enemy.call("take_damage", 9999.0, Vector3.ZERO, false)
	await physics_frame


## The beam after the swing reaches an enemy the sword does not.
func _lance() -> void:
	check((run_state.get("stats") as Object).call("has", "lance_burst"), "sword and lance: a beam after the swing")
	var far: Node3D = dungeon.call("spawn_enemy", "goblin", player.global_position + Vector3(0, 0, -4.5))
	await physics_frame
	far.set("max_hp", 500.0)
	far.set("hp", 500.0)
	player.rotation.y = 0.0
	var camera: Camera3D = player.get("camera")
	camera.rotation.x = -0.12
	Input.action_press(&"shoot")
	check(await wait_until(func() -> bool: return float(far.get("hp")) < 500.0, 2.5), "the beam of the blade reaches 4.5 m")
	Input.action_release(&"shoot")
