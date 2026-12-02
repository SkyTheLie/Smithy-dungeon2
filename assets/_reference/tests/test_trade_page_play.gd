extends "res://assets/_reference/_lib/base_test.gd"
## The Tausch page in the dungeon (Tab, BagWindow button Tausch, TradePanel.show_only): Egon's
## offers only to look at; counted is the stash at home plus the bag of the run, no "Tauschen";
## the window keeps its size, a second click brings the bag back.

var meta: Script
var window: Node


func run() -> void:
	meta = script("res://scripts/systems/meta_state.gd")
	meta.call("start_new")
	# One rat fur at home in the stash (the Materialbeutel costs 3 rat furs and 2 bat skins).
	meta.call("write_stash", [{"id": "rat_fur", "count": 1}])
	check_eq(script("res://scripts/systems/trades.gd").call("stash_count", "rat_fur"), 1, "the stash counts without the bag")
	var game: Node = root.get_node("Game")
	script("res://scripts/core/content.gd").set("active_dungeon", "")
	var run_state: Object = script("res://scripts/systems/run_state.gd").new(5)
	run_state.get("bag").call("add", "rat_fur", 2)
	game.set("run", run_state)
	var scene: Node = (load("res://scenes/run/run.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	await physics_frame
	await physics_frame
	window = scene.get("bag_window")
	window.call("open")
	await process_frame
	var panel_size: Vector2 = (window.get("_panel") as Control).size
	var trade_panel: Control = window.get("trade_panel")
	check(not trade_panel.visible, "the bag window opens with the bag")
	(window.get("trade_button") as Button).pressed.emit()
	await process_frame
	await process_frame
	check(trade_panel.visible, "Tausch shows Egon's offers")
	check(not (window.get("_bag_page") as Control).visible, "instead of the bag")
	check(_has_text(trade_panel, "3/3"), "rat furs: 1 at home + 2 in the bag = 3/3")
	check(_has_text(trade_panel, "0/2"), "bat skins: 0/2")
	check(trade_panel.find_child("Trade_*", true, false) == null, "no \"Tauschen\" in the dungeon")
	check_eq((window.get("_panel") as Control).size, panel_size, "the window keeps its size")
	(window.get("trade_button") as Button).pressed.emit()
	await process_frame
	check(not trade_panel.visible and (window.get("_bag_page") as Control).visible, "a second click: the bag again")
	window.call("show_trade", true)
	window.call("close")
	window.call("open")
	check(not trade_panel.visible, "opened again: the bag first")
	window.call("close")


func _has_text(node: Node, text: String) -> bool:
	for child: Node in node.find_children("*", "Label", true, false):
		if (child as Label).text == text:
			return true
	return false
