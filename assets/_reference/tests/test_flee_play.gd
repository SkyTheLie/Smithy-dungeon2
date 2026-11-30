extends "res://assets/_reference/_lib/base_test.gd"
## In the real run scene: no gold at the start and none on the floor; in the shop room a right
## click in the bag sells loot to the merchant (not outside it). Tab shows the bag with the hero (equipment, values) left, the whole floor right and the items of the
## run below (with their description), and the ladder in the start room asks whether to
## flee: "Weiterkämpfen" goes on (asks again only after walking away), "Flüchten" ends the run and
## brings the gold and the whole bag home (MetaState: the gold into the box), like a win.

var scene: Node
var dungeon: Node
var player: Node3D
var run_state: Object
var meta: Script


func run() -> void:
	meta = script("res://scripts/systems/meta_state.gd")
	meta.call("start_new")
	var game: Node = root.get_node("Game")
	run_state = script("res://scripts/systems/run_state.gd").new(11)
	# Floor 2: the first floor is small (no shop, no secret room, floors.json).
	run_state.set("floor_index", 1)
	game.set("run", run_state)
	scene = (load("res://scenes/run/run.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	await physics_frame
	await physics_frame
	dungeon = scene.get_node("%Dungeon")
	player = scene.get_node("%Player") as Node3D

	await _no_coins()
	await _bag_map()
	await _sell_in_shop()
	await _flee()


func _no_coins() -> void:
	check_eq(run_state.get("coins"), 0, "the run starts without gold")
	var pickups: Array = dungeon.find_children("*", "Node3D", true, false).filter(func(node: Node) -> bool: return node.get("kind") == "coin")
	check(pickups.is_empty(), "no coins lie in the dungeon")


## The buyer buys only in his trade window: in the shop room, near him, F (right click there);
## Tab in the shop room does not sell. The relic merchant offers relics once items were found.
func _sell_in_shop() -> void:
	var window: CanvasLayer = scene.get("bag_window")
	var bag: Object = run_state.get("bag")
	bag.call("add", "amber", 1)
	var index: int = 0
	for i in int(bag.call("size")):
		if (bag.call("get_place", i) as Dictionary).get("id") == "amber":
			index = i
	check_eq(window.call("sell", index), 0, "outside the shop nothing is sold")
	var layout: Object = dungeon.get("layout")
	var shop_cell: Vector2i = layout.call("cell_of", "shop")
	check(shop_cell != Vector2i(-1, -1), "the floor has a shop")
	var start_cell: Vector2i = dungeon.get("current_cell")
	var start_pos: Vector3 = player.global_position
	var room: Node3D = (dungeon.get("rooms") as Dictionary)[shop_cell]
	player.global_position = room.global_position + Vector3(0, 0, 3.0)
	check(await wait_until(func() -> bool: return dungeon.get("current_cell") == shop_cell, 1.0), "in the shop room")
	# Today the buyer stands there (the room can also be empty or have another merchant).
	dungeon.call("open_shop", "buyer")
	check_eq(dungeon.get("merchant_kind"), "buyer", "the buyer is there")
	var right := InputEventMouseButton.new()
	right.button_index = MOUSE_BUTTON_RIGHT
	right.pressed = true
	window.call("open")
	window.call("_on_right_click", index)
	check_eq(run_state.get("coins"), 0, "Tab in the shop room: the merchant does not buy")
	window.call("close")
	check(not dungeon.call("near_merchant"), "far from the merchant")
	var hud: CanvasLayer = scene.get_node("HUD")
	await process_frame
	check(hud != null and not (hud.get("talk_prompt") as Label).visible, "no talk prompt far from him")
	var keeper: Node3D = dungeon.get("keeper")
	player.global_position = Vector3(keeper.global_position.x, 0, keeper.global_position.z + 1.5)
	await physics_frame
	await process_frame
	check(dungeon.call("near_merchant"), "next to the merchant")
	check((hud.get("talk_prompt") as Label).visible, "the HUD says: [F] talk to him")
	var talk := InputEventAction.new()
	talk.action = &"talk"
	talk.pressed = true
	Input.parse_input_event(talk)
	check(await wait_until(func() -> bool: return window.visible, 1.0), "F opens his trade window")
	check(dungeon.get("trading"), "trading")
	window.call("_on_right_click", index)
	check_eq(run_state.get("coins"), 12, "a right click sells the amber for 12 gold")
	window.call("close")
	check(not dungeon.get("trading"), "closing ends the trade")
	paused = false
	await _relic(window)
	player.global_position = start_pos
	await physics_frame
	dungeon.set("current_cell", start_cell)
	bag.call("remove", "gold", int(run_state.get("coins")))


## The relic merchant: a relic bought with the gold of the bag goes into the inventory at home.
func _relic(window: CanvasLayer) -> void:
	dungeon.call("open_shop", "relics")
	var relics: Array = dungeon.get("merchant_relics")
	if relics.is_empty():
		# Nothing found yet in this save: give him one to offer.
		var made: Dictionary = script("res://scripts/systems/shop_goods.gd").call("make_relic", "leichte_feder")
		(dungeon.get("merchant_relics") as Array).append(made)
		dungeon.set("merchant_kind", "relics")
	var relic: Dictionary = (dungeon.get("merchant_relics") as Array)[0]
	var count_before: int = (dungeon.get("merchant_relics") as Array).size()
	var price: int = int(relic["price"])
	check(price > 0, "the relic has a price")
	check(not dungeon.call("buy_relic"), "not outside the trade window")
	window.call("open", true)
	check((window.get("_offer") as Control).visible, "the trade window shows the relic")
	(run_state.get("bag") as Object).call("remove", "gold", int(run_state.get("coins")))
	check(not window.call("buy_relic"), "too little gold: not sold")
	run_state.call("add_coins", price + 3)
	var before: int = (meta.call("stash") as Array).size()
	check(window.call("buy_relic"), "bought")
	check_eq(run_state.get("coins"), 3, "it cost its price")
	var stash: Array = meta.call("stash")
	check_eq(stash.size(), before + 1, "it lies at home in the inventory")
	check(stash.size() > 0 and bool((stash.back() as Dictionary).get("relic", false)) and String((stash.back() as Dictionary).get("id", "")) == String(relic["id"]), "as a relic")
	check_eq((dungeon.get("merchant_relics") as Array).size(), count_before - 1, "only once: it left his offers")
	window.call("close")
	paused = false


func _bag_map() -> void:
	var window: CanvasLayer = scene.get("bag_window")
	var tab := InputEventAction.new()
	tab.action = &"bag"
	tab.pressed = true
	Input.parse_input_event(tab)
	check(await wait_until(func() -> bool: return window.visible, 1.0), "Tab opens the bag")
	var map: Control = window.get("map")
	check(map != null and map.is_visible_in_tree(), "the floor map is beside the bag")
	check(map.get("always_big"), "showing the whole floor")
	check((window.get("_hero") as Control).is_visible_in_tree(), "left: the hero with his equipment")
	var stats: String = (window.get("_stats") as Label).text
	check(stats.contains("Schaden") and stats.contains("Angriffstempo") and stats.contains("Tempo") and stats.contains("Glück"),
			"below it: damage, attack speed, speed, luck")
	var items: Array = (window.get("_items") as Node).get_children().filter(func(node: Node) -> bool: return node is TextureRect)
	check_eq(items.size(), (run_state.get("items") as Array).size(), "one big picture per item of the run")
	var glutstab: Dictionary = script("res://scripts/core/content.gd").call("item", "glutstab")
	check(items.size() > 0 and (items[0] as Control).tooltip_text.contains(String(glutstab.get("desc", "?"))), "hovering shows the description")
	window.call("close")


func _flee() -> void:
	# The ladder stands only on some floors (floors.json exit.chance); here it is put there by hand.
	dungeon.call("add_exit")
	var way_out: Node3D = dungeon.find_child("Exit", true, false)
	check(way_out != null, "the start room has a way out")
	dungeon.call("add_exit")
	check_eq(dungeon.find_children("Exit", "", true, false).size(), 1, "only one ladder")
	run_state.call("add_coins", 40)
	(run_state.get("bag") as Object).call("add", "rat_fur", 3)
	var coins: int = run_state.get("coins")
	var day: int = meta.call("day")
	# Onto the ladder: the question, the game stops.
	player.global_position = Vector3(way_out.global_position.x, player.global_position.y, way_out.global_position.z)
	check(await wait_until(func() -> bool: return scene.call("get_flee_question") != null and (scene.call("get_flee_question") as Window).visible, 2.0),
			"stepping on the ladder asks whether to flee")
	check(paused, "the game stops while it asks")
	var question: ConfirmationDialog = scene.call("get_flee_question")
	question.get_cancel_button().pressed.emit()
	# The dialog hides itself one frame later.
	await process_frame
	check(not paused and not question.visible, "Weiterkämpfen: the game goes on")
	for i in 20:
		await physics_frame
	check(not question.visible, "standing on it does not ask again at once")
	player.global_position += Vector3(3.0, 0, 3.0)
	await physics_frame
	await physics_frame
	player.global_position = Vector3(way_out.global_position.x, player.global_position.y, way_out.global_position.z)
	check(await wait_until(func() -> bool: return question.visible, 2.0), "after walking away it asks again")
	question.get_ok_button().pressed.emit()
	var end_screen: CanvasLayer = scene.get_node("EndScreen")
	check(await wait_until(func() -> bool: return end_screen.visible, 2.0), "Flüchten: the end screen")
	check_eq((end_screen.get_node("%Title") as Label).text, "Geflüchtet!", "it says Geflüchtet!")
	check_eq(meta.call("box"), coins, "the gold comes home into the box")
	var stash: Array = meta.call("stash")
	var home: Array = meta.call("bag_places")
	check_eq(home.filter(func(place: Dictionary) -> bool: return place.get("id") == "rat_fur").size(), 3, "the whole bag comes home and stays in the bag")
	check_eq(meta.call("day"), day + 1, "a new day")
	# No buttons: a click (after a moment) wakes you up in front of Egon.
	check(not end_screen.call("can_go_on"), "a click right away does nothing")
	check(await wait_until(func() -> bool: return end_screen.call("can_go_on"), 2.0), "after a moment a click counts")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	Input.parse_input_event(click)
	check(await wait_until(func() -> bool: return current_scene != null and current_scene.name == "Shop", 2.0), "a click anywhere: in front of Egon")
	paused = false
