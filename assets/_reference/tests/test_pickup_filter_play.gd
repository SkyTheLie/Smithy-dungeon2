extends "res://assets/_reference/_lib/base_test.gd"
## The pickup filter of the bag (PickupFilter, BagWindow button Filter, PickupFilterPanel): at
## most N bombs / keys, loot under N gold stays on the floor; the choice is saved; unwanted loot
## is not picked up (faded), wanted loot still is.

var filter: Script
var dungeon: Node
var player: Node3D
var room: Node3D
var run_state: Object


func run() -> void:
	filter = script("res://scripts/systems/pickup_filter.gd")
	_rules()
	await _in_dungeon()


func _rules() -> void:
	check(not filter.call("is_active"), "no filter at first")
	var state: Object = script("res://scripts/systems/run_state.gd").new(3)
	check(filter.call("wants", state, "bomb"), "bombs wanted without a limit")
	filter.call("step", "bombs", 1)
	check_eq(filter.call("max_bombs"), 0, "one step up from no limit: 0 bombs")
	filter.call("step", "bombs", 1)
	filter.call("step", "bombs", 1)
	check_eq(filter.call("max_bombs"), 2, "then 2")
	filter.call("step", "bombs", -1)
	filter.call("step", "bombs", -1)
	filter.call("step", "bombs", -1)
	check_eq(filter.call("max_bombs"), -1, "down past 0: no limit again")
	filter.call("step", "bombs", -1)
	check_eq(filter.call("max_bombs"), int(script("res://scripts/core/content.gd").call("meta", "pickup_filter").get("bombs_max", 0)), "down from no limit: the highest limit")
	filter.call("set_value", "bombs", -1)
	filter.call("step", "min_value", 1)
	check(filter.call("min_value") > 0, "a minimum value")
	check(filter.call("is_active"), "the filter is on")
	filter.call("set_value", "min_value", 10)
	check(not filter.call("wants", state, "rat_fur"), "a rat fur (cheap) stays")
	check(filter.call("wants", state, "ruby"), "a ruby (25 gold) is taken")
	check(filter.call("wants", state, "gold"), "gold always")
	check(filter.call("wants", state, "glutrubin"), "quest stones always")
	check(filter.call("wants", state, "escape_scroll"), "rolls always")
	filter.call("set_value", "min_value", 0)
	check(filter.call("wants", state, "rat_fur"), "without a minimum everything")


func _in_dungeon() -> void:
	var game: Node = root.get_node("Game")
	script("res://scripts/core/content.gd").set("active_dungeon", "")
	run_state = script("res://scripts/systems/run_state.gd").new(5)
	game.set("run", run_state)
	var scene: Node = (load("res://scenes/run/run.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	await physics_frame
	await physics_frame
	dungeon = scene.get_node("%Dungeon")
	player = scene.get_node("%Player") as Node3D
	room = dungeon.call("get_room", dungeon.get("current_cell"))
	var bombs_before: int = int(run_state.get("bombs"))
	filter.call("set_value", "bombs", bombs_before)
	var bomb: Node3D = dungeon.call("drop_loot", room, player.global_position + Vector3(0.3, 0, 0), "bomb", 1, false)
	check(bomb != null, "a bomb dropped at the player's feet")
	await create_timer(1.0).timeout
	check(is_instance_valid(bomb) and not bomb.is_queued_for_deletion(), "bomb limit reached: it stays on the floor")
	check_eq(int(run_state.get("bombs")), bombs_before, "no bomb more in the bag")
	filter.call("set_value", "bombs", -1)
	var bomb_id: int = bomb.get_instance_id()
	check(await wait_until(func() -> bool: return not is_instance_id_valid(bomb_id), 2.0), "without the limit it is picked up")
	check_eq(int(run_state.get("bombs")), bombs_before + 1, "one bomb more")
	# The bag window: the button opens the small window, + changes the filter.
	var bag: Node = _find_bag(scene)
	check(bag != null, "the bag window is there")
	if bag == null:
		return
	var button: Button = bag.get("filter_button")
	var panel: Control = bag.get("filter_panel")
	check(button != null and panel != null and not panel.visible, "filter button, window closed")
	button.emit_signal("pressed")
	check(panel.visible, "the button opens the filter window")
	(panel.find_child("Row_keys", true, false).find_child("Plus", true, false) as Button).emit_signal("pressed")
	check_eq(filter.call("max_keys"), 0, "+ at Schlüssel: at most 0 keys")
	check(String(button.text) != String(script("res://scripts/core/language.gd").call("translate", "Filter")), "the button shows the filter is on")
	filter.call("set_value", "keys", -1)
	bag.call("close")
	check(not panel.visible, "closing the bag closes the filter window")


func _find_bag(node: Node) -> Node:
	if node.has_method("toggle_filter"):
		return node
	for child: Node in node.get_children():
		var found: Node = _find_bag(child)
		if found != null:
			return found
	return null
