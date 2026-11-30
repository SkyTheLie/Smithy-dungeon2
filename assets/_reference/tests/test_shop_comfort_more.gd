extends "res://assets/_reference/_lib/base_test.gd"
## More comfort at Egon's: "Alle Beute verkaufen" (StashComfort.sell_all_loot) sells the loot of
## stash and bag but keeps locked pieces, bombs, keys and gear; the tooltip compares gear with
## what is worn (ShopGoods.compare_with_worn, green / red lines); "Heute verdient" counts the gold
## and the new loot of a run (MetaState.take_day_earned) and shows over Egon; R on the end screen
## (Game.can_go_straight_back) only when Egon has nothing to show.

var meta: Script
var comfort: Script


func run() -> void:
	meta = script("res://scripts/systems/meta_state.gd")
	comfort = script("res://scripts/systems/stash_comfort.gd")
	_sell_all()
	_compare()
	_day_earned()
	_straight_back()
	await _shop()


func _sell_all() -> void:
	meta.call("start_new")
	meta.call("finish_tutorial")
	meta.call("admin_give_loot", "rat_fur")
	meta.call("admin_give_loot", "rat_fur")
	meta.call("admin_give_loot", "bomb")
	meta.call("admin_give_loot", "iron_key")
	meta.call("give_piece", {"id": "copper_helmet", "rarity": 1})
	var own: Array = meta.call("stash")
	comfort.call("toggle_lock", own.find_custom(func(p: Dictionary) -> bool: return p.get("id") == "rat_fur"))
	var bag: Object = meta.call("bag_model")
	bag.call("add", "copper_ore", 2)
	meta.call("save_bag", bag)
	var offer: Dictionary = comfort.call("all_loot_offer")
	check_eq(int(offer["pieces"]), 3, "one free fur and the two ore places in the bag are for sale")
	check_eq(int(offer["gold"]), 2 + 6, "Egon names their worth")
	var box: int = meta.call("box")
	check_eq(int(comfort.call("sell_all_loot")), 8, "sell all: the gold of both")
	check_eq(int(meta.call("box")), box + 8, "it goes into the box")
	var ids: Array = (meta.call("stash") as Array).map(func(p: Dictionary) -> String: return String(p.get("id")))
	check(ids.has("rat_fur") and ids.has("bomb") and ids.has("iron_key") and ids.has("copper_helmet"), "locked fur, bomb, key and helmet stay")
	check((meta.call("bag_places") as Array).is_empty(), "the ore left the bag")
	check_eq(int((comfort.call("all_loot_offer") as Dictionary)["pieces"]), 0, "nothing left to sell")


func _compare() -> void:
	meta.call("start_new")
	meta.call("give_piece", {"id": "copper_helmet", "rarity": 1})
	meta.call("equip", 0)
	var goods: Script = script("res://scripts/systems/shop_goods.gd")
	var worn: Dictionary = meta.call("equipment")
	var better: Dictionary = {"id": "copper_helmet", "rarity": 3}
	var changes: Array = goods.call("compare_with_worn", better, worn)
	check(not changes.is_empty(), "a rarer helmet changes values")
	check(changes.all(func(c: Dictionary) -> bool: return bool(c["better"])), "and every change is better")
	check((goods.call("compare_with_worn", worn["head"], worn) as Array).is_empty(), "the worn helmet against itself: nothing")
	var slot: Script = script("res://scenes/shop/shop_slot.gd")
	var text: String = slot.call("describe", better, true)
	check(text.contains("Gegen Getragenes") and text.contains("▲"), "the tooltip compares with what is worn")
	var tip: Object = slot.call("tooltip_control", text)
	check(tip != null, "comparison lines get a coloured tooltip")
	if tip != null:
		(tip as Node).free()
	check(slot.call("tooltip_control", "Kupferhelm") == null, "a plain text keeps the normal tooltip")


func _day_earned() -> void:
	meta.call("start_new")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var kept: Array[Dictionary] = [{"id": "rat_fur", "count": 1}]
	meta.call("end_run", 30, kept, rng)
	var earned: Dictionary = meta.call("take_day_earned")
	check_eq(int(earned.get("gold", 0)), 32, "30 gold and a fur worth 2")
	check_eq(int(earned.get("days", 0)), 1, "one day")
	check((meta.call("take_day_earned") as Dictionary).is_empty(), "taken once")
	# The fur stays in the bag: bringing it home again earns nothing.
	var again: Array[Dictionary] = []
	for place: Dictionary in meta.call("bag_places"):
		again.append(place)
	meta.call("end_run", 0, again, rng)
	meta.call("end_run", 5, again, rng)
	earned = meta.call("take_day_earned")
	check_eq(int(earned.get("gold", 0)), 5, "old loot does not count again")
	check_eq(int(earned.get("days", 0)), 2, "two days without a visit")


func _straight_back() -> void:
	var game: Node = root.get_node("Game")
	meta.call("start_new")
	check(not game.call("can_go_straight_back"), "not before Egon's tour")
	meta.call("finish_tutorial")
	meta.call("finish_guide")
	check(not game.call("can_go_straight_back"), "not while a quest is new")
	for id: String in script("res://scripts/systems/quests.gd").call("open_quests"):
		meta.call("announce_quest", id)
	check(game.call("can_go_straight_back"), "straight back when Egon has nothing to show")


func _shop() -> void:
	meta.call("start_new")
	meta.call("finish_tutorial")
	meta.call("admin_give_loot", "rat_fur")
	var shop: Control = (load("res://scenes/shop/shop.tscn") as PackedScene).instantiate()
	root.add_child(shop)
	current_scene = shop
	await process_frame
	await process_frame
	shop.call("show_day_earned", 150)
	var label: Label = shop.call("get_day_earned_label")
	check(label != null and label.text.contains("150"), "Heute verdient shows over Egon")
	var box: int = meta.call("box")
	shop.call("sell_all_loot")
	check_eq(int(meta.call("box")), box, "the first click only asks")
	shop.call("sell_all_loot")
	check_eq(int(meta.call("box")), box + 2, "the second click sells")
	shop.queue_free()
	await process_frame
