extends "res://assets/_reference/_lib/base_test.gd"
## Containers in the stash (data/containers.json): only pieces of their kind go in, loot stacks,
## a full container takes nothing more, taking out puts one piece back, a container never goes
## into the bag and is only sold empty; the window in the shop opens on a click and takes stash
## pieces by drag and drop. Egon's exchange (data/trades.json): counts loot at home (stash, bag,
## containers), takes it, gives the piece; closed offers cannot be traded; the Tausch tab shows it.

var meta: Script
var goods: Script


func run() -> void:
	meta = script("res://scripts/systems/meta_state.gd")
	goods = script("res://scripts/systems/shop_goods.gd")
	_data()
	meta.call("start_new")
	meta.call("finish_tutorial")
	_container_rules()
	await _container_window()
	_trades()
	await _trade_tab()
	_key_pouch()


## Every container and offer points at things that exist.
func _data() -> void:
	var content: Script = script("res://scripts/core/content.gd")
	var kinds: Dictionary = content.call("get_file", "containers").get("kinds", {})
	for id: String in goods.call("containers"):
		var data: Dictionary = goods.call("container_data", id)
		check(kinds.has(String(data.get("kind", ""))), "%s: known kind" % id)
		check(ResourceLoader.exists(String(data.get("icon", ""))), "%s: icon exists" % id)
		check(int(goods.call("container_slots", id)) >= 3, "%s: a grid of at least 3 cells" % id)
		var grid: Vector2i = goods.call("container_grid", id)
		var size: Array = data.get("size", [1, 1])
		check(grid.x >= 1 and grid.y >= 1 and size.size() == 2, "%s: grid and size" % id)
	var trades: Script = script("res://scripts/systems/trades.gd")
	for offer: Dictionary in trades.call("all"):
		check(trades.call("gives_something", offer), "trade %s gives something real" % offer.get("id"))
		for cost: Array in trades.call("costs", offer):
			check(not (content.call("material", String(cost[0])) as Dictionary).is_empty(), "trade %s costs real loot %s" % [offer.get("id"), cost[0]])


func _stash() -> Array:
	return meta.call("stash")


func _index_of(id: String) -> int:
	var own: Array = _stash()
	for i in own.size():
		if String((own[i] as Dictionary).get("id", "")) == id:
			return i
	return -1


func _container_rules() -> void:
	meta.call("give_piece", {"id": "materialbeutel", "container": true})
	var box: Dictionary = _stash()[_index_of("materialbeutel")]
	var uid: int = int(box.get("uid", 0))
	check(uid > 0, "a container gets a uid")
	check_eq(script("res://scripts/systems/stash_containers.gd").call("container_index", uid), _index_of("materialbeutel"), "found by its uid")
	# Loot goes in and stacks.
	for i in 3:
		meta.call("admin_give_loot", "rat_fur")
	check(script("res://scripts/systems/stash_containers.gd").call("container_put", uid, _index_of("rat_fur")), "rat fur into the material bag")
	check(script("res://scripts/systems/stash_containers.gd").call("container_put", uid, _index_of("rat_fur")), "a second one")
	var items: Array = script("res://scripts/systems/stash_containers.gd").call("container_items", uid)
	check_eq(items.size(), 1, "the same loot stacks on one place")
	check_eq(int((items[0] as Dictionary).get("count", 0)), 2, "two on it")
	# Gear does not go into a material bag.
	meta.call("give_piece", goods.call("make_piece", "copper_helmet", 1))
	check(not script("res://scripts/systems/stash_containers.gd").call("container_put", uid, _index_of("copper_helmet")), "a helmet is no material")
	# Every piece covers its cells in the bag's grid (containers.json grid), like in the stash.
	var containers: Script = script("res://scripts/systems/stash_containers.gd")
	var first: Dictionary = (containers.call("container_items", uid) as Array)[0]
	check(first.has("x") and first.has("y"), "a piece inside has its place in the grid")
	# Full: different loot until the grid has no room left.
	var refused: String = ""
	for id: String in ["bat_skin", "coal", "copper_ore", "iron_ore", "amber", "emerald", "silver_ore", "bat_wing", "soul_shard"]:
		meta.call("admin_give_loot", id)
		if _index_of(id) < 0:
			continue
		if not containers.call("container_put", uid, _index_of(id)):
			refused = id
			break
	check(not refused.is_empty(), "at some point the grid is full")
	var used: int = goods.call("cells_used", containers.call("container_items", uid))
	check(used <= int(goods.call("container_slots", "materialbeutel")), "never more cells used than the grid has (%d)" % used)
	check(_index_of(refused) >= 0, "what has no room stays outside")
	check(script("res://scripts/systems/stash_containers.gd").call("container_put", uid, _index_of("rat_fur")), "but the stack still grows")
	# Never into the bag, sold only empty.
	check(not meta.call("stash_fits_bag", _index_of("materialbeutel"), Vector2i.ZERO, false), "a container stays at home")
	var gold: int = meta.call("box")
	check_eq(meta.call("sell", _index_of("materialbeutel")), 0, "a full container is not for sale")
	check_eq(meta.call("box"), gold, "no gold for it")
	check(_index_of("materialbeutel") >= 0, "it is still there")
	# Taking out: one piece at a time.
	check(script("res://scripts/systems/stash_containers.gd").call("container_take", uid, 0), "one rat fur out")
	check_eq(int(((script("res://scripts/systems/stash_containers.gd").call("container_items", uid) as Array)[0] as Dictionary).get("count", 0)), 2, "two left on the place")
	# Relics only into relic containers.
	meta.call("give_piece", {"id": "reliktdose", "container": true})
	var relics: int = int((_stash()[_index_of("reliktdose")] as Dictionary).get("uid", 0))
	meta.call("give_piece", {"id": "moorherz", "relic": true, "left": 3})
	check(script("res://scripts/systems/stash_containers.gd").call("container_put", relics, _index_of("moorherz")), "a relic into the relic case")
	check(not script("res://scripts/systems/stash_containers.gd").call("container_put", relics, _index_of("bat_skin")), "loot does not go into it")
	var kept: Dictionary = (script("res://scripts/systems/stash_containers.gd").call("container_items", relics) as Array)[0]
	check_eq(int(kept.get("left", 0)), 3, "the relic keeps its runs inside")


func _container_window() -> void:
	var shop: Control = (load("res://scenes/shop/shop.tscn") as PackedScene).instantiate()
	root.add_child(shop)
	current_scene = shop
	await process_frame
	await process_frame
	check(shop.call("get_container_window") == null, "no container open at first")
	shop.call("_on_inventory_clicked", _index_of("reliktdose"))
	var window: Control = shop.call("get_container_window")
	check(window != null and window.visible, "a click opens the container")
	check_eq((window.call("get_board").get("grid") as Vector2i), Vector2i(3, 1), "the relic case shows its 3 × 1 grid")
	# Drag a relic from the stash onto a cell of the window's grid.
	meta.call("give_piece", {"id": "moorherz", "relic": true, "left": 2})
	shop.call("refresh_all")
	var drag: Dictionary = {"from": "stash", "index": _index_of("moorherz"), "piece": _stash()[_index_of("moorherz")]}
	var items_now: Array = script("res://scripts/systems/stash_containers.gd").call("container_items", int(window.get("uid")))
	var taken: Vector2i = Vector2i(int((items_now[0] as Dictionary)["x"]), int((items_now[0] as Dictionary)["y"]))
	check_eq(window.call("judge", drag, taken, false), 0, "not onto the cell of the relic inside")
	var open_cell := Vector2i(2, 0) if taken != Vector2i(2, 0) else Vector2i(1, 0)
	check_eq(window.call("judge", drag, open_cell, false), 1, "onto a free cell")
	window.call("drop", drag, open_cell, false)
	await process_frame
	var uid: int = int(window.get("uid"))
	check_eq((script("res://scripts/systems/stash_containers.gd").call("container_items", uid) as Array).size(), 2, "dropped onto a place: inside")
	# Out of the window into the stash.
	var out: Dictionary = {"from": "container", "uid": uid, "index": 0, "piece": (script("res://scripts/systems/stash_containers.gd").call("container_items", uid) as Array)[0], "rot": false, "grab": Vector2i.ZERO, "size": Vector2i.ONE}
	var stash_board: Control = shop.call("get_stash_board")
	var free: Dictionary = script("res://scripts/systems/item_grid.gd").call("free_spot", _stash(), meta.call("stash_grid"), {"id": "moorherz", "relic": true})
	var cell := Vector2i(int(free.get("x", 0)), int(free.get("y", 0)))
	check_eq(shop.call("_stash_judge", out, cell, false), 1, "the stash takes it back on a free cell")
	shop.call("_on_stash_dropped", out, cell, false)
	check_eq((script("res://scripts/systems/stash_containers.gd").call("container_items", uid) as Array).size(), 1, "taken out")
	# Dropping a stash piece onto the container itself puts it in.
	var own: Array = _stash()
	var target: Dictionary = own[_index_of("reliktdose")]
	var onto: Dictionary = {"from": "stash", "index": _index_of("moorherz"), "piece": own[_index_of("moorherz")], "grab": Vector2i.ZERO}
	var at := Vector2i(int(target["x"]), int(target["y"]))
	check_eq(shop.call("_container_under", onto, at), uid, "a relic over the relic case")
	shop.call("_on_stash_dropped", onto, at, false)
	check_eq((script("res://scripts/systems/stash_containers.gd").call("container_items", uid) as Array).size(), 2, "dropped on the case: inside")
	# A second container opens in its own window; both stay open.
	meta.call("give_piece", {"id": "materialbeutel", "container": true, "items": []})
	shop.call("refresh_all")
	shop.call("_on_inventory_clicked", _index_of("materialbeutel"))
	await process_frame
	var second: Control = shop.call("get_container_window")
	check(second != null and second != window, "the second container has its own window")
	check(window.visible and second.visible, "both windows are open at once")
	check_eq((shop.call("container_windows") as Array).size(), 2, "two open windows")
	check(second.position != window.position, "the new window lies a bit beside the first")
	# Moved by its title bar, but never off the screen.
	var area := Rect2(Vector2.ZERO, Vector2(640, 334))
	var before: Vector2 = second.position
	second.call("move_by", Vector2(-20, 10), area)
	check_eq(second.position, before + Vector2(-20, 10), "the window moves")
	second.call("move_by", Vector2(5000, 5000), area)
	check(second.get_rect().end.x <= 640.0 and second.get_rect().end.y <= 334.0, "but stays on the screen")
	# The X of the second closes only that one.
	second.call("close_box")
	await process_frame
	check_eq((shop.call("container_windows") as Array).size(), 1, "X closes only its window")
	check(shop.call("get_container_window", uid) == window, "the first stays open")
	shop.call("_on_inventory_clicked", _index_of("reliktdose"))
	await process_frame
	check(shop.call("get_container_window") == null, "a second click closes it")
	shop.queue_free()
	await process_frame


func _trades() -> void:
	meta.call("admin_clear_stash")
	check(not script("res://scripts/systems/trades.gd").call("can_trade", "reliktdose"), "no rubies: no trade")
	check(not script("res://scripts/systems/trades.gd").call("trade", "reliktdose"), "and nothing happens")
	meta.call("admin_give_loot", "ruby")
	meta.call("admin_give_loot", "ruby")
	# The third ruby lies in a material bag.
	meta.call("give_piece", {"id": "materialbeutel", "container": true, "items": [{"id": "ruby", "count": 1}]})
	check_eq(script("res://scripts/systems/trades.gd").call("home_count", "ruby"), 3, "rubies counted in the stash and in containers")
	check(script("res://scripts/systems/trades.gd").call("can_trade", "reliktdose"), "three rubies: the trade is possible")
	check(script("res://scripts/systems/trades.gd").call("trade", "reliktdose"), "traded")
	check_eq(script("res://scripts/systems/trades.gd").call("home_count", "ruby"), 0, "all three rubies are gone")
	check(_index_of("reliktdose") >= 0, "the relic case lies in the stash")
	var box: Dictionary = _stash()[_index_of("reliktdose")]
	check(int(box.get("uid", 0)) > 0 and (box.get("items", []) as Array).is_empty(), "a new, empty container")
	# Closed offer (after the first quest).
	for i in 3:
		meta.call("admin_give_loot", "heartleaf")
	check(not script("res://scripts/systems/trades.gd").call("can_trade", "heiltrank"), "the potion trade waits for the quest")
	meta.call("admin_finish_quest", "glutrubin")
	check(script("res://scripts/systems/trades.gd").call("can_trade", "heiltrank"), "after the quest it is open")
	_bigger_stash()


## Ruby + amber: the stash gets twice as wide, only once per save; pieces without room move in.
func _bigger_stash() -> void:
	meta.call("admin_clear_stash")
	var before: Vector2i = meta.call("stash_grid")
	check(not script("res://scripts/systems/trades.gd").call("can_trade", "lager_gross"), "no gems: no bigger stash")
	meta.call("admin_give_loot", "ruby")
	meta.call("admin_give_loot", "amber")
	# Fill the stash so one more piece has no room.
	while not (script("res://scripts/systems/item_grid.gd").call("free_spot", _stash(), before, {"id": "rat_fur", "count": 1}) as Dictionary).is_empty():
		meta.call("admin_give_loot", "rat_fur")
	meta.call("admin_give_loot", "rat_fur")
	var outside: int = 0
	for piece: Variant in _stash():
		if not (piece as Dictionary).has("x"):
			outside += 1
	check(outside >= 1, "one fur lies under Kein Platz")
	check(script("res://scripts/systems/trades.gd").call("can_trade", "lager_gross"), "ruby and amber: the trade is possible")
	var count: int = _stash().size()
	check(script("res://scripts/systems/trades.gd").call("trade", "lager_gross"), "traded")
	check_eq(meta.call("stash_grid"), Vector2i(before.x * 2, before.y), "the stash is twice as wide")
	check_eq(_stash().size(), count - 2, "ruby and amber gone, no new piece")
	for piece: Variant in _stash():
		check((piece as Dictionary).has("x"), "every piece has room now")
	meta.call("admin_give_loot", "ruby")
	meta.call("admin_give_loot", "amber")
	check(not script("res://scripts/systems/trades.gd").call("can_trade", "lager_gross"), "only once")
	check(not script("res://scripts/systems/trades.gd").call("trade", "lager_gross"), "a second trade does nothing")
	check_eq(meta.call("stash_grid"), Vector2i(before.x * 2, before.y), "still twice, not more")
	meta.call("start_new")
	meta.call("finish_tutorial")
	check_eq(meta.call("stash_grid"), before, "a new game has the small stash")
	# Back to what the Tausch tab test expects: the quest done, three herbs at home.
	meta.call("admin_finish_quest", "glutrubin")
	for i in 3:
		meta.call("admin_give_loot", "heartleaf")


func _trade_tab() -> void:
	var shop: Control = (load("res://scenes/shop/shop.tscn") as PackedScene).instantiate()
	root.add_child(shop)
	current_scene = shop
	await process_frame
	await process_frame
	var tab: Button = shop.find_child("TradeTab", true, false)
	check(tab != null, "the Tausch tab exists")
	tab.pressed.emit()
	var panel: Control = shop.call("get_trade_panel")
	check(panel.visible, "the tab shows the offers")
	await process_frame
	var button: Button = panel.call("get_button", "heiltrank")
	check(button != null and not button.disabled, "the potion trade can be pressed")
	var locked: Button = panel.call("get_button", "reliktdose")
	check(locked != null and locked.disabled, "without rubies the button is off")
	button.pressed.emit()
	await process_frame
	check_eq(script("res://scripts/systems/trades.gd").call("home_count", "heartleaf"), 0, "the herbs are gone")
	var potion: bool = false
	for piece: Variant in _stash():
		if (piece as Dictionary).get("potion", false):
			potion = true
	check(potion, "a potion lies in the stash")
	shop.queue_free()
	await process_frame


## The key pouch (Schlüsseltasche): 1 × 2 in the stash, three places inside (one key each); a trade once
## the second dungeon (Moor) is open; it goes into the dungeon (inventory or safe place): picked
## up keys go into it, doors use them, fragile ones break at home, dying loses it unless it lies
## in the safe place.
func _key_pouch() -> void:
	var data: Dictionary = goods.call("container_data", "schluesseltasche")
	check_eq(String(data.get("kind", "")), "key", "the key pouch holds keys")
	check_eq(goods.call("piece_size", {"id": "schluesseltasche", "container": true}), Vector2i(1, 2), "1 x 2 in the stash")
	check_eq(goods.call("container_grid", "schluesseltasche"), Vector2i(1, 3), "three places inside (1 x 3)")
	check(goods.call("is_portable", {"id": "schluesseltasche", "container": true}), "it may go into the dungeon")
	check(not goods.call("is_portable", {"id": "materialbeutel", "container": true}), "a material bag may not")
	var offer: Dictionary = {}
	for entry: Dictionary in script("res://scripts/systems/trades.gd").call("all"):
		if (entry.get("get", {}) as Dictionary).get("container", "") == "schluesseltasche":
			offer = entry
	check(not offer.is_empty(), "a trade gives the key pouch")
	check_eq(String((offer.get("unlock", {}) as Dictionary).get("open", "")), "moor", "once the Moor (second dungeon) is open")
	meta.call("admin_clear_stash")
	meta.call("give_piece", {"id": "schluesseltasche", "container": true})
	var uid: int = int((_stash()[_index_of("schluesseltasche")] as Dictionary).get("uid", 0))
	var containers: Script = script("res://scripts/systems/stash_containers.gd")
	meta.call("admin_give_loot", "rat_fur")
	check(not containers.call("container_put", uid, _index_of("rat_fur")), "no rat fur in the key pouch")
	meta.call("admin_give_loot", "iron_key")
	meta.call("admin_give_loot", "iron_key")
	check(containers.call("container_put", uid, _index_of("iron_key")), "an iron key goes in")
	check(containers.call("container_put", uid, _index_of("iron_key")), "and a second")
	var items: Array = containers.call("container_items", uid)
	check_eq(items.size(), 2, "one key per place")
	_key_pouch_in_dungeon(uid)


func _key_pouch_in_dungeon(uid: int) -> void:
	var pouch_index: int = _index_of("schluesseltasche")
	check(meta.call("stash_fits_bag", pouch_index, Vector2i.ZERO, false), "the key pouch goes into the inventory")
	check(meta.call("stash_to_bag", pouch_index, Vector2i.ZERO, false), "into the inventory")
	var places: Array = meta.call("bag_places")
	var pouch: Dictionary = places[places.find_custom(func(p: Dictionary) -> bool: return p.get("id") == "schluesseltasche")]
	check_eq(int(goods.call("box_count", pouch, "iron_key")), 2, "with its keys")
	# A run with it: keys count, new keys go into it, a door takes one from it.
	var run_state: Object = script("res://scripts/systems/run_state.gd").new(5)
	var bag: Object = run_state.get("bag")
	bag.call("clear")
	check(bag.call("put_place", pouch.duplicate(true)), "the pouch lies in the bag of the run")
	check_eq(int(run_state.get("keys")), 2, "its keys count")
	var left: int = bag.call("add", "key", 1)
	check_eq(left, 0, "a picked up key fits")
	var in_bag: Dictionary = (bag.get("places") as Array)[0]
	check_eq(int(goods.call("box_count", in_bag, "key")), 1, "it went into the pouch")
	check(run_state.call("use_key"), "a door takes a key")
	check_eq(int(goods.call("box_count", in_bag, "key")), 0, "the fragile one first, out of the pouch")
	check_eq(int(run_state.get("keys")), 2, "two left")
	# Dying: in the bag it is lost, in the safe place it stays.
	var lost: Array = bag.call("lose_unsafe")
	check(not (lost as Array).any(func(p: Dictionary) -> bool: return p.get("id") == "schluesseltasche"), "dying with it in the bag: gone")
	var safe_bag: Object = script("res://scripts/systems/bag.gd").new()
	var in_safe: Dictionary = pouch.duplicate(true)
	in_safe.merge({"x": (safe_bag.get("SAFE_ORIGIN") as Vector2i).x, "y": 0, "rot": false}, true)
	check(safe_bag.call("put_place", in_safe), "the pouch in the safe place")
	var kept: Array = safe_bag.call("lose_unsafe")
	check((kept as Array).any(func(p: Dictionary) -> bool: return p.get("id") == "schluesseltasche"), "dying with it in the safe place: kept")
