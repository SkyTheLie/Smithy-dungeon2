extends "res://assets/_reference/_lib/base_test.gd"
## Day and night on the Wispernde Wiese (floors.json "night", floor "night": true): every second
## floor is a night: darker, bluer light, fireflies, the theme's night_enemies; the run scene's
## view gets darker only on that floor (its own copy of the environment).

var game: Node
var content: Script


func run() -> void:
	game = root.get_node("Game")
	content = script("res://scripts/core/content.gd")
	var day: Dictionary = content.call("floor_data", 0, "wiese")
	var night: Dictionary = content.call("floor_data", 1, "wiese")
	check(not bool(day.get("night", false)), "floor 1 of the Wiese is day")
	check(bool(night.get("night", false)), "floor 2 of the Wiese is night")
	check_eq(night.get("enemies"), night.get("night_enemies"), "at night the night enemies come")
	check_eq(String(night.get("air", "")), "fireflies", "fireflies at night")
	var day_light: Array = day["light"]
	var night_light: Array = night["light"]
	check(float(night_light[0]) + float(night_light[1]) < float(day_light[0]) + float(day_light[1]), "night light is darker")
	check(float(night_light[2]) / maxf(0.01, float(night_light[0])) > float(day_light[2]) / maxf(0.01, float(day_light[0])), "night light is bluer")
	var enemies: Dictionary = content.call("enemies")
	for entry: Array in night.get("night_enemies", []):
		check(enemies.has(String(entry[0])), "night enemy %s exists" % entry[0])
	var day_energy: float = await _ambient_energy(0)
	var night_energy: float = await _ambient_energy(1)
	check(night_energy < day_energy, "the view is darker at night (%.2f < %.2f)" % [night_energy, day_energy])
	check_eq(await _ambient_energy(0), day_energy, "the next day is bright again")
	content.set("active_dungeon", "")


func _ambient_energy(index: int) -> float:
	content.set("active_dungeon", "wiese")
	var run_state: Object = script("res://scripts/systems/run_state.gd").new(8)
	run_state.set("floor_index", index)
	game.set("run", run_state)
	var scene: Node = (load("res://scenes/run/run.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	await physics_frame
	var holder: WorldEnvironment = scene.find_child("Environment", true, false)
	var energy: float = holder.environment.ambient_light_energy
	scene.queue_free()
	await process_frame
	return energy
