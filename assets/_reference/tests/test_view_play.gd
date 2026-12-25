extends "res://assets/_reference/_lib/base_test.gd"
## What the player sees: every theme has a known sky (floors.json "skies"), it gets dark with the
## light of the view; the weapon in the hand is the one worn (staff, bow), a sword with a melee item,
## it jerks back at a shot and is away in boss scenes; the camera glides between two physics steps,
## stands right when the rules use it, and does not glide after a teleport; the voices of a floor's
## enemies are made before the first fight.

var game: Node
var content: Script
var scene: Node
var dungeon: Node
var player: Node3D
var camera: Node3D


func run() -> void:
	game = root.get_node("Game")
	content = script("res://scripts/core/content.gd")
	_skies()
	content.set("active_dungeon", "glut")
	await _open({"weapon": {"id": "iron_staff", "rarity": 1}})
	await _sky_dims()
	await _hand()
	await _smooth_view()
	_voices()


func _skies() -> void:
	var floors: Dictionary = content.call("get_file", "floors")
	var skies: Dictionary = floors.get("skies", {})
	for theme_id: String in floors["themes"]:
		check(skies.has(String((floors["themes"] as Dictionary)[theme_id].get("sky", ""))), "theme %s has a known sky" % theme_id)
	check(skies.has(String((floors["night"] as Dictionary).get("sky", ""))), "night floors have a known sky")
	var known: Array[String] = ["horizon", "zenith", "shape", "shape_color", "stars", "moon", "clouds", "cloud_color", "aurora", "glints", "glint_color"]
	for id: String in skies:
		if id.begins_with("_"):
			continue
		for key: String in skies[id]:
			check(known.has(key), "sky %s: known value %s" % [id, key])
			if skies[id][key] is Array:
				check((skies[id][key] as Array).size() == 3, "sky %s: %s is a colour" % [id, key])
	content.set("active_dungeon", "wiese")
	check_eq(String((content.call("floor_data", 1) as Dictionary).get("sky", "")), String((floors["night"] as Dictionary)["sky"]), "the night floor of the meadow shows the night sky")


func _open(gear: Dictionary) -> void:
	var run_state: Object = script("res://scripts/systems/run_state.gd").new(11)
	run_state.call("use_gear", gear)
	game.set("run", run_state)
	scene = (load("res://scenes/run/run.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	await physics_frame
	await physics_frame
	dungeon = scene.get_node("%Dungeon")
	player = scene.get_node("%Player") as Node3D
	camera = player.get("camera") as Node3D


func _sky_dims() -> void:
	var sky: Node = dungeon.get_node_or_null("Sky")
	check(sky != null, "the floor has a sky")
	check_eq(sky.call("brightness"), 1.0, "the sky starts bright")
	var environment: Environment = (dungeon.get_parent().get_node("Environment") as WorldEnvironment).environment
	var before: float = environment.ambient_light_energy
	environment.ambient_light_energy = before * 0.25
	await process_frame
	await process_frame
	check(absf(float(sky.call("brightness")) - 0.25) < 0.01, "a dark room darkens the sky")
	environment.ambient_light_energy = before
	await process_frame
	await process_frame


func _hand() -> void:
	var weapon: Node = player.get("weapon")
	var blade: Sprite3D = weapon.call("get_blade")
	var hand: Node3D = weapon.call("get_hand")
	check(blade.visible, "a weapon in the hand")
	check_eq(blade.texture.resource_path, "res://assets/sprites/gear/iron_staff.png", "it is the staff worn")
	Input.action_press("shoot")
	check(await wait_until(func() -> bool: return hand.position.z > 0.03, 2.0), "it jerks back at a shot")
	Input.action_release("shoot")
	check(await wait_until(func() -> bool: return hand.position.z < 0.001, 2.0), "and comes back")
	dungeon.emit_signal("cutscene_changed", true)
	check(not hand.visible, "away in a boss scene")
	dungeon.emit_signal("cutscene_changed", false)
	check(hand.visible, "back after it")
	(game.get("run") as Object).call("add_item", "kriegerschwert")
	check_eq(blade.texture.resource_path, "res://assets/sprites/items/sword.png", "a melee item shows its blade")
	var warrior: Object = script("res://scripts/systems/run_state.gd").new(3, "krieger")
	warrior.call("use_gear", {"weapon": {"id": "iron_sword", "rarity": 1}})
	check_eq(warrior.call("weapon_picture"), "res://assets/sprites/gear/iron_sword.png", "the warrior holds the sword worn")
	# Without gear: the main weapon of the character.
	var bare: Object = script("res://scripts/systems/run_state.gd").new(3, "bogenschuetze")
	check_eq(bare.call("weapon_picture"), "res://assets/sprites/items/wooden_bow_frame.png", "the archer without gear holds his bow")


func _smooth_view() -> void:
	# The engine smooths only what asked for it (Fx.smooth), never the camera: aiming has no delay.
	check(not camera.is_physics_interpolated(), "the engine does not smooth the camera")
	check(not player.is_physics_interpolated(), "nor the player")
	check(not dungeon.is_physics_interpolated(), "nor the room")
	var fx: Script = script("res://scripts/systems/fx.gd")
	var mover := Node3D.new()
	dungeon.add_child(mover)
	fx.call("smooth", mover)
	check(mover.is_physics_interpolated(), "a moving thing is smoothed")
	mover.queue_free()
	Input.action_press("move_forward")
	for i in 20:
		await physics_frame
	# In between two steps the camera is never ahead of the body and at most one step behind.
	var most: float = 0.0
	for i in 20:
		await process_frame
		var away: Vector3 = (camera.global_position - player.global_position) * Vector3(1, 0, 1)
		most = maxf(most, away.length())
	check(most < 0.12, "the view is at most one step behind (%.3f m)" % most)
	Input.action_release("move_forward")
	for i in 40:
		await physics_frame
	await process_frame
	check(((camera.global_position - player.global_position) * Vector3(1, 0, 1)).length() < 0.001, "standing: the view is exactly at the body")
	player.global_position += Vector3(3, 0, 0)
	player.call("_smooth_view")
	check(((camera.global_position - player.global_position) * Vector3(1, 0, 1)).length() < 0.001, "teleported: no gliding")


func _voices() -> void:
	var cache: Dictionary = script("res://scripts/systems/sound_synth.gd").get("_cache")
	check(cache.size() > 10, "the voices of the floor are made (%d)" % cache.size())
	var synth: Script = script("res://scripts/systems/sound_synth.gd")
	var before: int = cache.size()
	for entry: Array in (dungeon.get("floor_data") as Dictionary).get("enemies", []):
		var data: Dictionary = content.call("enemy", String(entry[0]))
		if data.has("voice"):
			synth.call("make", data["voice"], "hit")
	check_eq(cache.size(), before, "nothing new to make for the enemies of the floor")
