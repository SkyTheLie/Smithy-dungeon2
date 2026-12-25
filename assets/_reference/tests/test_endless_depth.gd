extends "res://assets/_reference/_lib/base_test.gd"
## The endless dungeon (EndlessDepth, data/endless.json): only places of open dungeons, strength
## from the depth alone, holes that differ, where a run may start, the record and the board.

var depth: Script
var content: Script
var meta: Script


func run() -> void:
	depth = script("res://scripts/systems/endless_depth.gd")
	content = script("res://scripts/core/content.gd")
	meta = script("res://scripts/systems/meta_state.gd")
	meta.call("use_slot", "a") if meta.has_method("use_slot") else null
	var id: String = String((content.get_script_constant_map() as Dictionary)["ENDLESS"])
	check(not meta.call("is_dungeon_open", id), "closed before the first dungeon is won")
	check(not (content.call("dungeons") as Dictionary).has(id), "not in the list of normal dungeons")
	meta.call("win_dungeon", "glut")
	check(meta.call("is_dungeon_open", id), "open after the first dungeon")
	_places()
	_strength()
	_choices()
	_starts()
	await _board(id)


func _rng(value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = value
	return rng


func _places() -> void:
	for place: Array in depth.call("places"):
		check_eq(String(place[0]), "glut", "only places of open dungeons")
	check((depth.call("places") as Array).size() >= 6, "all floors of the first dungeon can come")


func _floor(number: int, from: String, index: int, dangers: Array = [], reward: String = "") -> Dictionary:
	return depth.call("floor_data", number, {"from": from, "index": index, "dangers": dangers, "reward": reward})


## Average life of the enemies of a floor as they stand there.
func _life(floor_data: Dictionary) -> float:
	var total: float = 0.0
	var weight: float = 0.0
	for entry: Array in floor_data["enemies"]:
		total += float((content.call("enemy", entry[0]) as Dictionary)["hp"]) * float(entry[1])
		weight += float(entry[1])
	return total / weight * float(floor_data["hp_mult"])


func _strength() -> void:
	check_near(_life(_floor(8, "glut", 0)), _life(_floor(8, "vulkan", 5)), "the same depth is as hard in every place")
	var last: float = 0.0
	for number: int in [1, 2, 5, 10, 20, 40]:
		var data: Dictionary = _floor(number, "glut", 0)
		check(_life(data) > last, "floor %d: %.0f life" % [number, _life(data)])
		check(int(data["rooms"]) <= 8 and int((data["enemy_count"] as Array)[1]) <= 9, "floor %d stays small enough" % number)
		last = _life(data)
	var plain: Dictionary = _floor(6, "moor", 1)
	for id: String in (depth.call("rules") as Dictionary)["dangers"]:
		var hard: Dictionary = _floor(6, "moor", 1, [id])
		var changed: bool = ["hp_mult", "damage_mult", "speed_mult", "enemy_count", "hazards", "dark", "no_heal"].any(func(key: String) -> bool:
			return hard.get(key) != plain.get(key))
		check(changed, "danger %s changes the floor" % id)
	for id: String in (depth.call("rules") as Dictionary)["rewards"]:
		var rich: Dictionary = _floor(6, "moor", 1, [], id)
		var changed: bool = ["gold_mult", "extra_drops", "boss_items", "boss_chest", "heal", "give"].any(func(key: String) -> bool:
			return rich.get(key) != plain.get(key))
		check(changed, "reward %s changes the floor" % id)
	check(not (_floor(6, "glut", 0, ["fallen"])["hazards"] as Array).is_empty(), "traps also in a place without its own")


func _choices() -> void:
	for value in 60:
		var now: Dictionary = depth.call("start_plan", _rng(value))
		check((now["dangers"] as Array).is_empty(), "no danger on the first floor")
		var number: int = 3 if value % 2 == 0 else 12
		var plans: Array = depth.call("choices", number, now, _rng(value))
		check_eq(plans.size(), 2, "two holes")
		check(depth.call("theme_of", plans[0]) != depth.call("theme_of", plans[1]), "two different places")
		check(depth.call("theme_of", plans[0]) != depth.call("theme_of", now), "not the same place again")
		check(plans[0]["reward"] != plans[1]["reward"], "two different rewards")
		for plan: Dictionary in plans:
			check_eq((plan["dangers"] as Array).size(), 1 if number == 3 else 2, "floor %d: dangers" % (number + 1))
			check(not ((plan["dangers"] as Array).has("trocken") and plan["reward"] == "rast"), "no healing promised where nothing heals")


func _starts() -> void:
	check_eq(depth.call("starts"), [1], "at first only from the top")
	check(meta.call("note_depth", 7), "a record")
	check(not meta.call("note_depth", 6), "less deep is none")
	check_eq(meta.call("depth_record"), 7, "it stays")
	check(meta.call("take_depth_news") and not meta.call("take_depth_news"), "Egon talks about it once")
	check_eq(depth.call("starts"), [1, 6], "floor 6 was reached: a run can start there")
	meta.call("write_value", "depth_start", 11)
	check_eq(depth.call("chosen_start"), 1, "not deeper than reached")
	check_eq(depth.call("gifts", 1), 0, "nothing free at the top")
	check(int(depth.call("gifts", 6)) > 0, "free items on a deeper start")


func _board(id: String) -> void:
	var board: Control = (script("res://scenes/shop/dungeon_board.gd") as Script).new()
	root.add_child(board)
	await process_frame
	board.call("open")
	var button: Button = board.find_child("Dungeon_" + id, true, false)
	check(button != null, "on Egon's board")
	if button == null:
		return
	button.pressed.emit()
	check_eq(board.call("get_selected"), id, "it can be chosen")
	var start: Button = board.find_child("Start6", true, false)
	check(start != null and start.is_visible_in_tree(), "with its starts")
	start.pressed.emit()
	check_eq(depth.call("chosen_start"), 6, "the click chooses the start")
	board.queue_free()
