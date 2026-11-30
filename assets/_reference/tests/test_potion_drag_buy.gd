extends "res://assets/_reference/_lib/base_test.gd"
## A potion dragged from Egon's table straight onto a potion place under the hero: it is paid and
## worn at once (MetaState.buy_and_wear, shop: _hero_judge/_hero_drop). A worn potion goes back
## into the stash; too little gold, gear or a wrong place: nothing happens.

var meta: Script


func run() -> void:
	meta = script("res://scripts/systems/meta_state.gd")
	_rules()
	await _in_shop()


func _table_with(pieces: Array) -> void:
	meta.call("write_value", "table", pieces)
	meta.call("save_game")


func _rules() -> void:
	meta.call("start_new")
	meta.call("finish_tutorial")
	meta.call("unlock_potions")
	meta.call("gift_gold", 100)
	_table_with([{"id": "heal_potion", "potion": true, "price": 25}, {"id": "heal_potion", "potion": true, "price": 500}])
	check(not meta.call("buy_and_wear", 0, "relic_1"), "not onto a relic place")
	check(not meta.call("buy_and_wear", 1, "potion_1"), "too little gold: no")
	check_eq(meta.call("box"), 100, "nothing paid")
	check(meta.call("buy_and_wear", 0, "potion_1"), "paid and worn")
	check_eq(meta.call("box"), 75, "the price is paid")
	check_eq((meta.call("worn_potions") as Array).size(), 1, "the potion is on the hero")
	check(((meta.call("table") as Array)[0] as Dictionary).is_empty(), "the table place is empty")
	check((meta.call("stash") as Array).is_empty(), "nothing went into the stash")
	# A second one on the same place: the old one goes into the stash.
	meta.call("gift_gold", 1000)
	_table_with([{"id": "heal_potion", "potion": true, "price": 25}])
	check(meta.call("buy_and_wear", 0, "potion_1"), "a second potion on the same place")
	check_eq((meta.call("stash") as Array).size(), 1, "the old potion lies in the stash")
	check(script("res://scripts/systems/shop_goods.gd").call("is_potion", (meta.call("stash") as Array)[0]), "and it is a potion")


func _in_shop() -> void:
	meta.call("start_new")
	meta.call("finish_tutorial")
	meta.call("unlock_potions")
	meta.call("gift_gold", 100)
	_table_with([{"id": "heal_potion", "potion": true, "price": 25}])
	var game: Node = root.get_node("Game")
	game.call("to_shop")
	await wait_until(func() -> bool: return not game.call("is_changing"), 2.0)
	check(await wait_until(func() -> bool: return current_scene != null and current_scene.name == "Shop" and current_scene.is_node_ready() and not current_scene.get("_locked"), 5.0), "the shop opens")
	var shop: Node = current_scene
	var data: Dictionary = {"from": "table", "index": 0, "piece": (meta.call("table") as Array)[0]}
	check_eq(shop.call("_hero_judge", "potion_1", data), 1, "the potion place shows green")
	check_eq(shop.call("_hero_judge", "relic_1", data), 2, "a relic place shows red")
	shop.call("_hero_drop", "potion_1", data)
	check_eq((meta.call("worn_potions") as Array).size(), 1, "dropped: worn")
	check_eq(meta.call("box"), 75, "dropped: paid")
	var hero: Node = shop.get("_hero")
	check(not (hero.call("get_slot", "potion_1") as Node).call("is_empty"), "the potion shows in its place")
	game.call("to_main_menu")
	await wait_until(func() -> bool: return not game.call("is_changing"), 2.0)
	await process_frame
	await process_frame
