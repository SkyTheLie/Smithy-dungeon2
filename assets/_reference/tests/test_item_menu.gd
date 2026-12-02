extends "res://assets/_reference/_lib/base_test.gd"
## Right click on a piece in Egon's shop: a menu (ItemMenu) with Untersuchen (ItemInfoWindow:
## text, value, who drops it, trades), Sperren, Drehen and Wegwerfen at the bottom (asks twice);
## Strg + right click sells at once. The same for the inventory at home.

var meta: Script
var shop: Control


func run() -> void:
	meta = script("res://scripts/systems/meta_state.gd")
	meta.call("start_new")
	meta.call("finish_tutorial")
	meta.call("write_stash", [{"id": "bat_skin", "count": 1, "x": 0, "y": 0, "rot": false}, {"id": "rat_fur", "count": 1, "x": 2, "y": 0, "rot": false}])
	shop = (load("res://scenes/shop/shop.tscn") as PackedScene).instantiate()
	root.add_child(shop)
	current_scene = shop
	await process_frame
	await process_frame
	_menu_options()
	_examine()
	_lock_and_turn()
	_discard()
	_quick_sell()
	_inventory()


func _index_of(list: Array, id: String) -> int:
	for i in list.size():
		if String((list[i] as Dictionary).get("id", "")) == id:
			return i
	return -1


func _menu_options() -> void:
	var menu: Control = shop.call("get_item_menu")
	shop.call("open_item_menu", _index_of(meta.call("stash"), "rat_fur"), "stash")
	check(menu.visible, "a right click opens the menu")
	var names: Array[String] = []
	for child: Node in menu.find_child("Panel", false, false).get_child(0).get_children():
		if child is Button:
			names.append(String(child.name))
	check_eq(names, ["Option_examine", "Option_lock", "Option_turn", "Option_discard"], "Untersuchen, Sperren, Drehen, Wegwerfen last")
	check((menu.find_child("Option_turn", true, false) as Button).disabled, "a square piece cannot be turned")
	menu.call("close")


func _examine() -> void:
	shop.call("open_item_menu", _index_of(meta.call("stash"), "rat_fur"), "stash")
	shop.call("get_item_menu").call("pick", "examine")
	var info: Control = shop.call("get_item_info")
	check(info.visible, "Untersuchen opens the window")
	var text: String = ""
	for label: Node in info.find_child("Body", true, false).get_children():
		if label is Label:
			text += String((label as Label).text) + "\n"
	check(text.contains(script("res://scripts/core/language.gd").call("translate", "Wer lässt es fallen")), "it says who drops it")
	check(text.contains("%"), "with the chance")
	check(text.contains(script("res://scripts/core/language.gd").call("translate", "Tausch bei Egon")), "and what it trades for")
	check(not (info.call("trade_uses", "rat_fur") as Array).is_empty(), "rat fur is wanted in trades")
	info.call("close")


func _lock_and_turn() -> void:
	var skin: int = _index_of(meta.call("stash"), "bat_skin")
	shop.call("open_item_menu", skin, "stash")
	shop.call("get_item_menu").call("pick", "lock")
	check(bool(((meta.call("stash") as Array)[_index_of(meta.call("stash"), "bat_skin")] as Dictionary).get("locked", false)), "Sperren locks it")
	var before: bool = bool(((meta.call("stash") as Array)[_index_of(meta.call("stash"), "bat_skin")] as Dictionary).get("rot", false))
	shop.call("open_item_menu", _index_of(meta.call("stash"), "bat_skin"), "stash")
	shop.call("get_item_menu").call("pick", "turn")
	check(bool(((meta.call("stash") as Array)[_index_of(meta.call("stash"), "bat_skin")] as Dictionary).get("rot", false)) != before, "Drehen turns it")
	var box: int = meta.call("box")
	shop.call("quick_sell_stash", _index_of(meta.call("stash"), "bat_skin"))
	check_eq(int(meta.call("box")), box, "a locked piece is not sold")
	shop.call("open_item_menu", _index_of(meta.call("stash"), "bat_skin"), "stash")
	shop.call("get_item_menu").call("pick", "lock")
	check(not bool(((meta.call("stash") as Array)[_index_of(meta.call("stash"), "bat_skin")] as Dictionary).get("locked", false)), "Entsperren unlocks it")


func _discard() -> void:
	var menu: Control = shop.call("get_item_menu")
	shop.call("open_item_menu", _index_of(meta.call("stash"), "rat_fur"), "stash")
	menu.call("pick", "discard")
	check(_index_of(meta.call("stash"), "rat_fur") >= 0, "Wegwerfen asks first")
	check(menu.visible, "the menu stays for the question")
	menu.call("pick", "discard")
	check_eq(_index_of(meta.call("stash"), "rat_fur"), -1, "the second click throws it away")
	var own: Array = meta.call("stash")
	own.append({"id": "glutrubin", "count": 1})
	meta.call("write_stash", own)
	shop.call("open_item_menu", _index_of(meta.call("stash"), "glutrubin"), "stash")
	check((menu.find_child("Option_discard", true, false) as Button).disabled, "a quest stone cannot be thrown away")
	menu.call("close")


func _quick_sell() -> void:
	var board: Control = shop.call("get_stash_board")
	var skin: int = _index_of(meta.call("stash"), "bat_skin")
	var rect: Rect2 = board.call("rect_of", skin)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_RIGHT
	click.pressed = true
	click.ctrl_pressed = true
	click.position = board.get_global_transform().affine_inverse() * rect.get_center()
	var box: int = meta.call("box")
	board.call("_gui_input", click)
	check(int(meta.call("box")) > box, "Strg + right click sells at once")
	check_eq(_index_of(meta.call("stash"), "bat_skin"), -1, "the skin is gone")


func _inventory() -> void:
	var bag: Object = meta.call("bag_model")
	check(bag.call("put_at", Vector2i(0, 0), "bat_skin", 1), "a bat skin in the inventory")
	meta.call("save_bag", bag)
	var at: int = _index_of(meta.call("bag_places"), "bat_skin")
	shop.call("open_item_menu", at, "bag")
	shop.call("get_item_menu").call("pick", "lock")
	check(bool(((meta.call("bag_places") as Array)[_index_of(meta.call("bag_places"), "bat_skin")] as Dictionary).get("locked", false)), "locked in the inventory too (and it stays after loading)")
	check_eq(meta.call("sell_from_bag", _index_of(meta.call("bag_places"), "bat_skin")), 0, "a locked piece in the inventory is not sold")
	shop.call("open_item_menu", _index_of(meta.call("bag_places"), "bat_skin"), "bag")
	shop.call("get_item_menu").call("pick", "discard")
	shop.call("get_item_menu").call("pick", "discard")
	check_eq(_index_of(meta.call("bag_places"), "bat_skin"), -1, "thrown away from the inventory")
