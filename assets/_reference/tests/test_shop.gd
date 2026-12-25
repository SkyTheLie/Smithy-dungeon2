extends "res://assets/_reference/_lib/base_test.gd"
## Egon's shop rules (MetaState, ShopGoods, data/shop.json, data/gear.json): the lever (first pull
## of a day free, then dearer, not without gold), the goods on the table, buying, putting gear on
## and taking it off, the tutorial table and a new day. Fixed seeds.

var meta: Script
var goods: Script


func run() -> void:
	meta = script("res://scripts/systems/meta_state.gd")
	goods = script("res://scripts/systems/shop_goods.gd")
	meta.call("start_new")
	_data()
	_lever()
	_buy_and_equip()
	_tutorial_and_new_day()
	_gear_in_run()
	_types()
	_relics()
	_selling()
	_admin()
	_full_stash()


func _data() -> void:
	var shop: Dictionary = script("res://scripts/core/content.gd").call("shop")
	var gear: Dictionary = script("res://scripts/core/content.gd").call("gear")
	var slots: Dictionary = script("res://scripts/core/content.gd").call("gear_slots")
	# Every material has every piece of the pool (gear.json <material>_<piece>).
	for material: String in (shop.get("materials", {}) as Dictionary):
		for entry: Array in shop.get("pool", []):
			check(gear.has("%s_%s" % [material, entry[0]]), "%s_%s is in gear.json" % [material, entry[0]])
	for id: String in gear:
		check(slots.has(String(gear[id].get("slot", ""))), "%s has a known slot" % id)
		check(ResourceLoader.exists(String(gear[id].get("icon", ""))), "%s has a picture" % id)
	var tutorial: Dictionary = shop.get("tutorial", {})
	var on_table: Array = (tutorial.get("goods", []) as Array).map(func(entry: Dictionary) -> String: return String(entry["id"]))
	for id: Variant in tutorial.get("gifts", []):
		check(on_table.has(id), "gift %s lies on the tutorial table" % id)
	check_eq(goods.call("price", "copper_staff", 1), 30, "price R1 = base price")
	check_eq(goods.call("price", "copper_staff", 2), 60, "price R2 = base price x 2")
	check_eq(goods.call("roll_price", 0), 0, "the first pull of a day is free")
	check_eq(goods.call("roll_price", 1), 10, "the second costs 10")
	check_eq(goods.call("roll_price", 99), 80, "later pulls cost the last price")


func _lever() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	check((meta.call("table") as Array).is_empty(), "no goods before the first pull")
	check(meta.call("pull_lever", rng), "the free pull works without gold")
	var table: Array = meta.call("table")
	check_eq(table.size(), 10, "10 places on the table")
	# Only the goods (gear, goods_count); bombs and dungeon loot come on top (shop.json loot_offers, dungeon_loot).
	var pieces: int = table.filter(func(place: Dictionary) -> bool: return place.has("rarity")).size()
	check(pieces >= 1 and pieces <= 3, "1 to 3 goods (%d)" % pieces)
	check_eq(meta.call("lever_price"), 10, "now the lever costs 10")
	check(not meta.call("pull_lever", rng), "no second pull without gold")
	check_eq(meta.call("table"), table, "a refused pull changes nothing")
	meta.call("end_run", 25, [] as Array[Dictionary], rng)
	check_eq(meta.call("lever_price"), 0, "a new day: the lever is free again")
	meta.call("pull_lever", rng)
	check(meta.call("pull_lever", rng), "with 25 gold the second pull works")
	check_eq(meta.call("box"), 15, "it cost 10")


func _buy_and_equip() -> void:
	# A known table: the tutorial goods.
	meta.call("lay_tutorial_table")
	var table: Array = meta.call("table")
	var staff: int = table.find_custom(func(place: Dictionary) -> bool: return place.get("id") == "copper_staff")
	var boots: int = table.find_custom(func(place: Dictionary) -> bool: return place.get("id") == "copper_boots")
	check(not meta.call("buy", staff), "the staff (30) is too dear for 15 gold")
	check(meta.call("buy", boots), "the boots (15) can be bought")
	check_eq(meta.call("box"), 0, "they cost 15")
	check((meta.call("table") as Array)[boots].is_empty(), "the place on the table is empty now")
	check(not meta.call("buy", boots), "an empty place cannot be bought")
	check(meta.call("buy", staff, true), "Egon's gift costs nothing")
	var own: Array = meta.call("stash")
	check_eq(own.size(), 2, "both lie in the inventory")
	check(own[0].get("id") == "copper_boots" and int(own[0].get("rarity", 0)) == 1, "gear in the inventory has its rarity")
	check_eq(Vector2i(int(own[0].get("x", -1)), int(own[0].get("y", -1))), Vector2i(0, 0), "it lies top left in the stash grid")
	check_eq(Vector2i(int(own[1].get("x", -1)), int(own[1].get("y", -1))), Vector2i(2, 0), "the staff (2 x 2) beside it")
	check(meta.call("equip", 0), "the boots go on")
	check_eq((meta.call("equipment") as Dictionary).get("feet"), {"id": "copper_boots", "rarity": 1}, "on the feet")
	check_eq((meta.call("stash") as Array).size(), 1, "and out of the inventory")
	meta.call("end_run", 0, [{"id": "rat_fur", "count": 2}] as Array[Dictionary], _calm_rng())
	check(meta.call("bag_to_stash", 0), "a fur from the bag into the stash")
	var fur: int = (meta.call("stash") as Array).find_custom(func(place: Dictionary) -> bool: return place.get("id") == "rat_fur")
	check(not meta.call("equip", fur), "loot cannot be put on")
	check(meta.call("unequip", "feet"), "the boots come off")
	check(not (meta.call("equipment") as Dictionary).has("feet"), "the feet are bare")
	check(not meta.call("unequip", "feet"), "nothing to take off")
	var boots_again: int = (meta.call("stash") as Array).find_custom(func(place: Dictionary) -> bool: return place.get("id") == "copper_boots")
	meta.call("equip", boots_again)
	var staff_index: int = (meta.call("stash") as Array).find_custom(func(place: Dictionary) -> bool: return place.get("id") == "copper_staff")
	check(meta.call("equip", staff_index), "the staff goes on")
	check_eq((meta.call("equipment") as Dictionary).get("weapon", {}).get("id"), "copper_staff", "in the weapon slot")
	meta.call("reload")
	check_eq((meta.call("equipment") as Dictionary).get("weapon", {}).get("id"), "copper_staff", "equipment is saved")


func _tutorial_and_new_day() -> void:
	check_eq(meta.call("run_character"), "magier", "with the staff on you play the Magier")
	meta.call("lay_tutorial_table")
	var bow: int = (meta.call("table") as Array).find_custom(func(place: Dictionary) -> bool: return place.get("id") == "copper_bow")
	meta.call("buy", bow, true)
	var bow_index: int = (meta.call("stash") as Array).find_custom(func(place: Dictionary) -> bool: return place.get("id") == "copper_bow")
	meta.call("equip", bow_index)
	check_eq(meta.call("run_character"), "magier", "a bow while the Bogenschütze is locked: still the Magier")
	meta.call("unequip", "weapon")
	check_eq(meta.call("run_character"), "magier", "no weapon: the Magier")

	check(not meta.call("tutorial_done"), "Egon's tour has not happened yet")
	meta.call("finish_tutorial")
	meta.call("reload")
	check(meta.call("tutorial_done"), "after it, it is remembered")
	meta.call("start_new")
	check(not meta.call("tutorial_done"), "Neues Spiel: the tour comes again")
	check((meta.call("equipment") as Dictionary).is_empty(), "Neues Spiel: no equipment")


## What the hero wears counts in the run: armor = white shield hearts (taken first), the weapon's
## damage like an item.
func _gear_in_run() -> void:
	var run_script: Script = script("res://scripts/systems/run_state.gd")
	var bare: Object = run_script.new(5)
	var damage: float = (bare.get("stats") as Object).get("damage")
	var dressed: Object = run_script.new(5)
	dressed.call("use_gear", {
		"weapon": {"id": "copper_staff", "rarity": 1},
		"head": {"id": "copper_helmet", "rarity": 1},
		"chest": {"id": "copper_chest", "rarity": 1},
		"legs": {"id": "copper_legs", "rarity": 2}})
	check_eq(dressed.get("shield"), 3, "three armor pieces: 3 half shield hearts (R2 rounds to one half)")
	check(is_equal_approx((dressed.get("stats") as Object).get("damage"), damage + 0.2), "the copper staff adds 0.2 damage")
	var health: int = dressed.get("health")
	dressed.call("take_damage", 2)
	check_eq(dressed.get("shield"), 1, "a hit takes the shield hearts first")
	check_eq(dressed.get("health"), health, "red hearts untouched")
	dressed.call("take_damage", 2)
	check_eq(dressed.get("shield"), 0, "the last half shield heart is gone")
	check_eq(dressed.get("health"), health - 1, "the rest of the hit goes to the red hearts")
	check(not dressed.call("heal", 0) and dressed.get("shield") == 0, "shield hearts are not healed")


## Bauarten (gear.json types): every slot has normal plus types with a pro and a con; the table
## rolls them, buying and wearing keep them, the run gets their values.
func _types() -> void:
	var content: Script = script("res://scripts/core/content.gd")
	var all: Dictionary = (content.call("get_file", "gear") as Dictionary).get("types", {})
	for slot: String in (content.call("gear_slots") as Dictionary):
		check((all.get(slot, {}) as Dictionary).has("normal"), "slot %s has the normal Bauart" % slot)
		for type: String in (all.get(slot, {}) as Dictionary):
			var data: Dictionary = all[slot][type]
			check(float(data.get("weight", 0)) > 0.0, "%s/%s has a weight" % [slot, type])
			if type != "normal":
				check(not String(data.get("name", "")).is_empty(), "%s/%s has a name" % [slot, type])
				var plus: bool = false
				var minus: bool = false
				for key: String in (data.get("mult", {}) as Dictionary):
					plus = plus or float(data["mult"][key]) > 1.0
					minus = minus or float(data["mult"][key]) < 1.0
				for key: String in (data.get("stats", {}) as Dictionary):
					var value: float = float(data["stats"][key])
					# A shorter pause (between shots, until the next dodge) is a pro.
					var good: bool = value < 1.0 if key in ["fire_delay_mult", "dodge_wait_mult"] else value > 0.0
					plus = plus or good
					minus = minus or not good
				check(plus and minus, "%s/%s has a pro and a con" % [slot, type])
	# Values: a heavy iron staff hits harder but shoots slower; sprint boots cost shield.
	var heavy: Dictionary = goods.call("stats", "iron_staff", 1, "heavy")
	check(is_equal_approx(float(heavy["damage"]), 0.8 * 1.6), "heavy: damage x 1.6")
	check(float(heavy["fire_delay_mult"]) > 1.0, "heavy: a longer pause between shots")
	var sprint: Dictionary = goods.call("stats", "copper_boots", 2, "sprint")
	check(is_equal_approx(float(sprint["move_speed"]), 0.2 * 2.2 * 1.25), "sprint: speed x 2.2, grows with the rarity")
	check(is_equal_approx(float(sprint["shield_hearts"]), -0.5), "sprint: half a shield heart less (does not grow)")
	check_eq(goods.call("stats", "copper_staff", 1, ""), goods.call("stats", "copper_staff", 1, "normal"), "no type = normal")
	# The table rolls types; buying keeps the type.
	meta.call("start_new")
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var seen: Dictionary = {}
	for i in 200:
		seen[goods.call("pick_type", "iron_chest", rng)] = true
	check(seen.size() == 4, "all four chest types come up (%s)" % str(seen.keys()))
	var piece: Dictionary = goods.call("make_piece", "copper_chest", 1, "plate")
	check_eq(piece.get("type"), "plate", "a piece on the table knows its type")
	check(not (goods.call("make_piece", "copper_chest", 1, "normal") as Dictionary).has("type"), "normal pieces have no type field")
	var index: int = meta.call("give_piece", piece)
	check_eq((meta.call("stash") as Array)[index].get("type"), "plate", "in the stash it keeps its type")
	check(meta.call("equip", index), "and can be put on")
	check_eq((meta.call("equipment") as Dictionary)["chest"].get("type"), "plate", "worn with its type")
	# The run: plate gives more shield but slows down.
	var run_script: Script = script("res://scripts/systems/run_state.gd")
	var bare: Object = run_script.new(5)
	var plated: Object = run_script.new(5)
	plated.call("use_gear", {"chest": {"id": "iron_chest", "rarity": 1, "type": "plate"}})
	check_eq(plated.get("shield"), roundi(1.5 * 1.6 * 2.0), "plate: 1.5 x 1.6 shield hearts")
	check(float((plated.get("stats") as Object).get("move_speed")) < float((bare.get("stats") as Object).get("move_speed")), "plate: slower")
	var sprinting: Object = run_script.new(5)
	sprinting.call("use_gear", {"feet": {"id": "copper_boots", "rarity": 1, "type": "sprint"}})
	check_eq(sprinting.get("shield"), 0, "sprint boots alone: never below 0 shield")
	meta.call("start_new")


## Relics (data/relics.json): only found items come on the table; bought they go into the relic
## slot, work in the run like the item, weak ones hold for ever, strong ones break after their runs.
func _relics() -> void:
	var progress: Script = script("res://scripts/systems/progress.gd")
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	check_eq(goods.call("pick_relic", rng), "", "nothing found yet: no relics")
	check(goods.call("relic_tier", "moorherz") == 1 and goods.call("relic_runs", "moorherz") == 5, "Moorherz (+1 heart) is weak and holds 5 dungeons")
	check(goods.call("relic_tier", "dreizack") == 9 and goods.call("relic_runs", "dreizack") == 1, "Dreifachschuss is strong and holds one dungeon")
	check_eq(goods.call("relic_tier", "glutstab"), 0, "the start weapons are no relics")
	progress.call("discover", "dreizack")
	check_eq(goods.call("pick_relic", rng), "", "level 0: only relic tier 1 can come, the Dreifachschuss is tier 9")
	progress.call("discover", "moorherz")
	check_eq(goods.call("pick_relic", rng), "moorherz", "a found R1 item can come as a relic")
	check_eq(goods.call("rarity_chances"), [[1, 100.0]], "level 0: only R1 on the table")
	meta.call("add_exp", 100000)
	check(int(meta.call("level")) >= 20, "level 20 or more (%d)" % meta.call("level"))
	var chances: Array = goods.call("rarity_chances")
	check(chances.size() >= 5 and is_equal_approx(chances.reduce(func(sum: float, part: Array) -> float: return sum + float(part[1]), 0.0), 100.0),
			"higher level: more rarities, together 100 %")
	check_eq(goods.call("open_relic_tiers"), [1, 2, 3, 4] as Array[int], "high level, no dungeon beaten: tiers 1 to 4")
	var found: bool = false
	for i in 60:
		var table: Array = goods.call("roll", rng)
		if table.any(func(place: Dictionary) -> bool: return place.get("relic", false)):
			found = true
			break
	check(found, "now and then a relic lies on the table")
	meta.call("start_new")
	meta.call("gift_gold", 1000)
	meta.call("write_value", "table", [goods.call("make_relic", "dreizack")])
	check(meta.call("buy", 0), "a relic can be bought")
	check_eq(meta.call("box"), 400, "tier 9 costs 600")
	var own: Array = meta.call("stash")
	check(own[0].get("relic") and own[0].get("left") == 1, "it lies in the inventory, one dungeon left")
	check(meta.call("equip", 0), "it goes into the relic slot")
	check((meta.call("equipment") as Dictionary).has("relic_1"), "on the hero")
	var run: Object = script("res://scripts/systems/run_state.gd").new(4)
	run.call("use_gear", meta.call("equipment"))
	check((run.get("items") as Array).has("dreizack"), "in the run it works like the item")
	# Fixed seeds: with a random one Egon sometimes takes the whole box at night (steal_all_chance).
	meta.call("end_run", 0, [] as Array[Dictionary], _calm_rng())
	check(not (meta.call("equipment") as Dictionary).has("relic_1"), "after its dungeon it is broken")
	check_eq(meta.call("broken_relic"), "dreizack", "Egon knows which one")
	meta.call("write_value", "table", [goods.call("make_relic", "moorherz")])
	meta.call("buy", 0)
	meta.call("equip", (meta.call("stash") as Array).find_custom(func(place: Dictionary) -> bool: return place.get("id") == "moorherz"))
	for i in 4:
		meta.call("end_run", 0, [] as Array[Dictionary], _calm_rng())
	check_eq(String((meta.call("equipment") as Dictionary).get("relic_1", {}).get("id", "")), "moorherz", "a weak relic holds 5 dungeons: still there after 4")
	meta.call("end_run", 0, [] as Array[Dictionary], _calm_rng())
	check(not (meta.call("equipment") as Dictionary).has("relic_1"), "and broken after the 5th (without Reliktschutz)")


## Selling to Egon: loot for its loot.json value (the whole stack), gear and relics for
## shop.json sell_share of their price; the gold goes into the box.
func _selling() -> void:
	meta.call("start_new")
	meta.call("end_run", 0, [{"id": "rat_fur", "count": 3}] as Array[Dictionary], _calm_rng())
	for i in 3:
		meta.call("bag_to_stash", 0)
	meta.call("lay_tutorial_table")
	var table: Array = meta.call("table")
	meta.call("buy", table.find_custom(func(place: Dictionary) -> bool: return place.get("id") == "copper_staff"), true)
	var own: Array = meta.call("stash")
	check_eq(own.size(), 4, "3 rat furs (each on its own) and the staff")
	check_eq(goods.call("sell_price", own[0]), 2, "a rat fur: 2 gold")
	check_eq(goods.call("sell_price", own[3]), 9, "the copper staff (30): 30 % = 9 gold")
	check_eq(meta.call("sell", 0), 2, "sold")
	check_eq(meta.call("box"), 2, "the gold is in the box")
	check_eq((meta.call("stash") as Array).filter(func(place: Dictionary) -> bool: return place.get("id") == "rat_fur").size(), 2, "one fur is gone")
	check(not (meta.call("stash") as Array).any(func(place: Dictionary) -> bool: return place.get("id") == "gold"), "no coin bag in the inventory")
	check_eq(meta.call("sell", 5), 0, "a place that does not exist sells nothing")


## The admin menu of the shop (ShopAdminMenu) only calls these.
func _admin() -> void:
	meta.call("start_new")
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	meta.call("admin_set_box", 500)
	check_eq(meta.call("box"), 500, "admin: box set")
	meta.call("admin_set_box", -3)
	check_eq(meta.call("box"), 0, "admin: box never below 0")
	check(meta.call("admin_give_loot", "rat_fur"), "admin: loot into the stash")
	check(not meta.call("admin_give_loot", "no_such_loot"), "admin: unknown loot refused")
	check_eq((meta.call("stash") as Array).size(), 1, "admin: one piece in the stash")
	meta.call("admin_clear_stash")
	check((meta.call("stash") as Array).is_empty(), "admin: stash empty")
	meta.call("admin_roll_table", rng)
	check_eq(meta.call("pulls_today"), 0, "admin: free goods are no pull")
	meta.call("pull_lever", rng)
	meta.call("admin_reset_lever")
	check_eq(meta.call("lever_price"), 0, "admin: lever free again")
	var day: int = meta.call("day")
	meta.call("admin_next_day")
	check_eq(meta.call("day"), day + 1, "admin: a new day")
	var points: int = meta.call("skill_points")
	meta.call("admin_add_skill_points", 5)
	check_eq(meta.call("skill_points"), points + 5, "admin: skill points")


## A random generator with a fixed seed whose first roll steals nothing (Fehlerklasse 13).
func _calm_rng() -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345
	return rng


## A full stash: a click buy is refused (gold and table stay), Egon says so (story.json barks
## stash_full); his gift still comes.
func _full_stash() -> void:
	meta.call("start_new")
	meta.call("write_value", "box", 1000)
	for i in 40:
		meta.call("give_piece", {"id": "copper_helmet", "rarity": 1})
	meta.call("lay_tutorial_table")
	var table: Array = meta.call("table")
	var boots: int = table.find_custom(func(place: Dictionary) -> bool: return place.get("id") == "copper_boots")
	check(not meta.call("stash_has_room_for", table[boots]), "no room for the boots in a full stash")
	var stash_size: int = (meta.call("stash") as Array).size()
	check(not meta.call("buy", boots), "a full stash: the boots are not sold")
	check_eq(meta.call("box"), 1000, "no gold taken")
	check(not (meta.call("table") as Array)[boots].is_empty(), "the boots stay on the table")
	check_eq((meta.call("stash") as Array).size(), stash_size, "nothing new in the stash")
	var barks: Dictionary = script("res://scripts/core/content.gd").call("story", "barks")
	check(not String(barks.get("stash_full", "")).is_empty(), "Egon has a line for a full stash")
	check(meta.call("buy", boots, true), "Egon's gift comes even without room")
