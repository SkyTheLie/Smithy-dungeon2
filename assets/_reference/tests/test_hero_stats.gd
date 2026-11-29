extends "res://assets/_reference/_lib/base_test.gd"
## Egon's shop, tab Ausrüstung: right of the hero the values of the next run (HeroStats); they
## change with what is worn; next to Glück a "(?)" whose tooltip explains luck with the real
## numbers (the key chance from data/loot.json key_chance); the hero and the values do not overlap.


func run() -> void:
	var meta: Script = script("res://scripts/systems/meta_state.gd")
	meta.call("start_new")
	meta.call("finish_tutorial")
	var shop: Control = (load("res://scenes/shop/shop.tscn") as PackedScene).instantiate()
	root.add_child(shop)
	current_scene = shop
	await process_frame
	await process_frame
	await process_frame
	var stats: Control = shop.call("get_hero_stats")
	check(not stats.visible and (shop.call("get_inventory_tab") as Control).visible, "the shop opens on the Inventar tab")
	shop.call("_show_tab", "equipment")
	check(stats != null and stats.visible, "the values show in the equipment tab")
	var hero: Control = shop.get("_hero")
	check(stats.position.x >= hero.position.x + hero.size.x, "right of the hero, not on it")
	check(stats.position.x + stats.size.x <= 244.0, "left of the table (%d)" % int(stats.position.x + stats.size.x))
	var help: Label = stats.call("get_luck_help")
	check(help != null and help.text == "(?)", "a (?) next to Glück")
	check_eq(help.mouse_filter, Control.MOUSE_FILTER_STOP, "it takes the mouse (tooltip)")
	var key_chance: float = float((script("res://scripts/core/content.gd").call("get_file", "loot") as Dictionary).get("key_chance", 0.0))
	check(help.tooltip_text.contains("1 von %d" % roundi(1.0 / key_chance)), "the tooltip has the real key chance")
	check(help.tooltip_text.contains("Geheimraum"), "and the secret room keys")
	# Luck helps the enemy key chance too (loot.json key_luck).
	var dungeon: Script = script("res://scenes/run/dungeon.gd")
	check(float(dungeon.call("key_chance_for", 2.0)) > float(dungeon.call("key_chance_for", 0.0)), "luck raises the key chance")
	check_eq(float(dungeon.call("key_chance_for", 0.0)), key_chance, "without luck the plain key_chance")
	# More luck (a hood), the numbers change.
	var luck_before: String = help.tooltip_text
	meta.call("give_piece", {"id": "copper_helmet", "rarity": 1, "type": "hood"})
	var own: Array = meta.call("stash")
	check(meta.call("equip", own.size() - 1), "the hood goes on")
	shop.call("_refresh")
	await process_frame
	help = stats.call("get_luck_help")
	check(help.tooltip_text != luck_before, "the luck help follows the gear")
	(shop.find_child("InventoryTab", true, false) as Button).pressed.emit()
	check(not stats.visible, "hidden in the Inventar tab")
	shop.queue_free()
	await process_frame
