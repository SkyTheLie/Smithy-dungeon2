extends "res://assets/_reference/_lib/base_test.gd"
## Effects and announcements (data/effects.json): every picture, element and boss attack named in the
## data exists; enemies of a room and called helpers are announced on the floor first and cannot be
## hurt until they are there; a boss leans back, shows its attack picture and walks on; a beam burns
## at its end; too many effects at once are dropped.

var scene: Node
var dungeon: Node
var player: Node3D
var effects_data: Dictionary


func run() -> void:
	var content: Script = script("res://scripts/core/content.gd")
	effects_data = content.call("get_file", "effects")
	_data(content)
	content.set("active_dungeon", "glut")
	var run_state: Object = script("res://scripts/systems/run_state.gd").new(21)
	root.get_node("Game").set("run", run_state)
	scene = (load("res://scenes/run/run.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	await physics_frame
	await physics_frame
	dungeon = scene.get_node("%Dungeon")
	player = scene.get_node("%Player")
	player.set("invulnerable", 999.0)
	await _arrival()
	await _pose()
	await _beam()
	_limit()


func _data(content: Script) -> void:
	var sheets: Dictionary = effects_data["sheets"]
	for id: String in sheets:
		var sheet: Dictionary = sheets[id]
		var texture := load(String(sheet["texture"])) as Texture2D
		check(texture != null, "effect %s has a picture" % id)
		if texture:
			var frame: Array = sheet["frame"]
			check(texture.get_width() >= int(frame[0]) * int(sheet["frames"]) or texture.get_height() > int(frame[1]), "effect %s: the pictures fit on the sheet" % id)
	var elements: Dictionary = effects_data["elements"]
	for id: String in elements:
		check_eq((elements[id]["color"] as Array).size(), 3, "element %s has a colour" % id)
		for key: String in ["hit", "charge", "slam", "cast"]:
			var effect: String = String(elements[id].get(key, ""))
			check(effect.is_empty() or sheets.has(effect), "element %s: %s is known" % [id, key])
	for group: String in ["statuses", "player_hits"]:
		for key: String in effects_data[group]:
			check(sheets.has(String(effects_data[group][key])), "%s %s is known" % [group, key])
	var attacks: Dictionary = effects_data["attacks"]
	var words: Array[String] = ["", "hit", "charge", "slam", "cast", "shriek", "storm"]
	for id: String in attacks:
		var effect: String = String((attacks[id] as Dictionary).get("effect", ""))
		check(words.has(effect) or sheets.has(effect), "attack %s: effect %s is known" % [id, effect])
	var enemies: Dictionary = content.call("get_file", "enemies")
	for id: String in enemies["enemies"]:
		var enemy: Dictionary = enemies["enemies"][id]
		check(elements.has(String(enemy.get("element", "physical"))), "enemy %s has a known element" % id)
		for attack: Variant in enemy.get("attacks", []):
			check(attacks.has(String(attack)), "enemy %s: attack %s has a look" % [id, attack])


func _arrival() -> void:
	var enemy: Node3D = dungeon.call("spawn_enemy", "goblin", player.global_position + Vector3(2.0, 0, -2.0))
	enemy.call("arrive", 0.5)
	var hp: float = enemy.get("hp")
	var place: Vector3 = enemy.global_position
	enemy.call("take_damage", 99.0, Vector3.ZERO, false)
	check_eq(enemy.get("hp"), hp, "announced: cannot be hurt yet")
	check(enemy.call("untouchable"), "announced: shots fly through")
	for i in 12:
		await physics_frame
	check(enemy.call("arriving"), "still announced after 0.2 s")
	check(enemy.global_position.is_equal_approx(place), "it does not move before it is there")
	check(await wait_until(func() -> bool: return not enemy.call("arriving"), 1.0), "it arrives")
	check(not enemy.call("untouchable"), "now it can be hit")
	enemy.call("take_damage", 1.0, Vector3.ZERO, false)
	check(float(enemy.get("hp")) < hp, "now it can be hurt")
	enemy.call("take_damage", 999.0, Vector3.ZERO, false)
	# Called helpers come the same way.
	dungeon.call("summon", "rat", player.global_position + Vector3(-2.0, 0, -2.0))
	var helper: Node3D = (dungeon.call("get_enemies") as Array).back()
	check(helper.call("arriving"), "a called helper is announced")
	check(await wait_for_arrivals(dungeon), "the helper arrives")
	helper.call("take_damage", 999.0, Vector3.ZERO, false)
	# Worms in the wall have no place on the floor to announce.
	var worm: Node3D = dungeon.call("spawn_enemy", "wall_worm", player.global_position + Vector3(0, 0, -2.0))
	worm.call("arrive", 0.9)
	check(not worm.call("arriving"), "a wall worm is there at once")
	worm.call("take_damage", 999.0, Vector3.ZERO, false)
	await physics_frame


func _pose() -> void:
	var boss: Node3D = dungeon.call("spawn_enemy", "minotaur", player.global_position + Vector3(0, 0, -5.0))
	await physics_frame
	var look: Object = boss.get("look")
	var walking: Texture2D = (boss.get("_sprite") as Sprite3D).texture
	boss.call("show_attack", "charge", 0.3)
	await physics_frame
	check(look.call("posing"), "it leans back for the attack")
	check_eq(look.call("attack"), "charge", "the picture belongs to the attack")
	check((boss.get("_sprite") as Sprite3D).texture != walking, "the attack picture shows")
	var body := boss.get("_sprite") as Sprite3D
	check(await wait_until(func() -> bool: return body.texture == walking, 5.0), "after the attack it walks on")
	boss.call("take_damage", 9999.0, Vector3.ZERO, false)
	await physics_frame


func _beam() -> void:
	var enemy: Node3D = dungeon.call("spawn_enemy", "goblin", player.global_position + Vector3(0, 0, -3.0))
	await physics_frame
	enemy.call("fire_beam", Vector3.RIGHT, {"aim": 0.1, "fire": 0.5})
	var is_beam := func(node: Node) -> bool: return node.get_script() == load("res://scenes/actors/enemy_beam.gd")
	var beams: Array = scene.find_children("*", "Node3D", true, false).filter(is_beam)
	check_eq(beams.size(), 1, "one beam")
	if beams.is_empty():
		return
	var beam: Node = beams[0]
	check(beam.get("_mantle") == null, "only a thin line while it aims")
	for i in 14:
		await physics_frame
	check(is_instance_valid(beam) and beam.get("_mantle") != null, "a glowing mantle while it fires")
	enemy.call("take_damage", 999.0, Vector3.ZERO, false)


func _limit() -> void:
	var vfx: Script = script("res://scripts/systems/vfx.gd")
	var most: int = int(effects_data["max_active"])
	for i in most + 10:
		vfx.call("play", dungeon.get("effects"), "impact", Vector3(0, 1, 0))
	check(get_node_count_in_group(&"vfx") <= most, "never more effects at once than max_active")
