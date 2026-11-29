extends "res://assets/_reference/_lib/base_test.gd"
## Achievements (data/achievements.json): the data is complete; an achievement with an "unlock"
## opens by itself once its condition is met (Progress), only once; the run shows it
## (RunState.achievement_reached, achievements_run); the Lexikon has a tab Erfolge with every
## achievement, reached ones counted, the others with their progress.

const KNOWN_TYPES: Array[String] = ["boss", "wins", "kills", "discovered", "best", "fast_win", "kill", "count"]

var progress: Script
var content: Script


func run() -> void:
	progress = script("res://scripts/systems/progress.gd")
	content = script("res://scripts/core/content.gd")
	_data()
	_opening()
	_in_run()
	await _window()


func _data() -> void:
	var file: Dictionary = content.call("get_file", "achievements")
	var groups: Dictionary = file.get("groups", {})
	var all: Dictionary = content.call("achievements")
	check(all.size() >= 30, "many achievements (%d)" % all.size())
	var counts: Array = progress.get("COUNT_KEYS")
	for id: String in all:
		var data: Dictionary = all[id]
		check(not String(data.get("name", "")).is_empty() and not String(data.get("desc", "")).is_empty(), "%s: name and text" % id)
		check(ResourceLoader.exists(String(data.get("icon", ""))), "%s: picture" % id)
		check(groups.has(String(data.get("group", ""))), "%s: known group" % id)
		var unlock: Dictionary = data.get("unlock", {})
		if unlock.is_empty():
			continue
		check(KNOWN_TYPES.has(String(unlock.get("type", ""))), "%s: known condition" % id)
		if String(unlock.get("type", "")) == "count":
			check(counts.has(String(unlock.get("key", ""))), "%s: counted key" % id)
		if String(unlock.get("type", "")) == "boss":
			check(not (content.call("enemy", String(unlock.get("id", ""))) as Dictionary).is_empty(), "%s: a real boss" % id)


func _opening() -> void:
	check(not progress.call("has_achievement", "floors_10"), "not reached at first")
	progress.call("add_count", "floors", 9)
	check(not progress.call("has_achievement", "floors_10"), "9 floors: not yet")
	check_eq(progress.call("achievement_progress", "floors_10"), [9, 10], "progress 9 / 10")
	progress.call("take_new_achievements")
	progress.call("add_count", "floors", 1)
	check(progress.call("has_achievement", "floors_10"), "10 floors: reached by itself")
	check_eq(progress.call("take_new_achievements"), ["floors_10"], "shown once")
	check((progress.call("take_new_achievements") as Array).is_empty(), "and not again")
	progress.call("add_count", "floors", 1)
	check((progress.call("take_new_achievements") as Array).is_empty(), "no second time for the same one")
	check_eq(progress.call("achievement_progress", "boss_lich"), [], "a boss has no counter")
	progress.call("reload")
	check(progress.call("has_achievement", "floors_10"), "saved")


func _in_run() -> void:
	var run_state: Object = script("res://scripts/systems/run_state.gd").new(3)
	var heard: Array[String] = []
	run_state.connect("achievement_reached", func(id: String) -> void: heard.append(id))
	run_state.call("count", "chests", 50)
	check(heard.has("chests_50"), "the run hears the achievement")
	check((run_state.get("achievements_run") as Array).has("chests_50"), "the end screen can list it")


func _window() -> void:
	var window: Node = (load("res://scenes/ui/menus/lexicon_window.tscn") as PackedScene).instantiate()
	root.add_child(window)
	await process_frame
	window.call("open", 2)
	await process_frame
	check(window.find_child("Achievement_floors_10", true, false) != null, "the tab Erfolge lists the trophies")
	check(window.find_child("Achievement_boss_dragon", true, false) != null, "also the ones not reached")
	var total: int = (content.call("achievements") as Dictionary).size()
	var reached: int = (progress.call("achievements") as Array).size()
	check(String((window.get_node("%Count") as Label).text).contains("%d / %d" % [reached, total]), "count of reached ones")
	window.call("show_tab", 0)
	window.queue_free()
	await process_frame
