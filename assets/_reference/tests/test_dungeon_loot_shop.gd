extends "res://assets/_reference/_lib/base_test.gd"
## Egon sells loot of the dungeons (shop.json dungeon_loot): after every lever pull count [min, max]
## pieces lie on the table, each one piece of what the enemies of the open dungeons drop, priced
## at its loot.json value times price_mult. Every piece has room on the table grid; buying puts it
## into the stash.


func run() -> void:
	var meta: Script = script("res://scripts/systems/meta_state.gd")
	var goods: Script = script("res://scripts/systems/shop_goods.gd")
	var content: Script = script("res://scripts/core/content.gd")
	meta.call("start_new")
	meta.call("finish_tutorial")
	var rules: Dictionary = (content.call("shop") as Dictionary).get("dungeon_loot", {})
	check(not rules.is_empty(), "shop.json has dungeon_loot")
	var span: Array = rules.get("count", [0, 0])
	var mult: float = float(rules.get("price_mult", 1.0))
	check_eq(mult, 1.5, "loot from Egon costs 1.5 times its value")

	var pool: Array = goods.call("dungeon_loot_pool")
	check(not pool.is_empty(), "the first dungeon has loot to sell")
	check(pool.has("rat_fur"), "rat fur (first dungeon) is in the pool")
	check(not pool.has("dragon_hide"), "dragon hide (Glutschlund, still closed) is not")
	for id: String in pool:
		check(id != "bomb" and id != "key" and id != "gold", "no bombs, keys or gold in the pool (%s)" % id)
		check(int((content.call("material", id) as Dictionary).get("value", 0)) > 0, "only loot with a value (%s)" % id)

	var rng := RandomNumberGenerator.new()
	var counts: Dictionary = {}
	var bought: bool = false
	meta.call("admin_set_box", 100000)
	for seed in 60:
		rng.seed = seed
		meta.call("admin_roll_table", rng)
		var table: Array[Dictionary] = []
		table.assign(meta.call("table"))
		var laid: Array = goods.call("table_layout", table)
		var found: int = 0
		for i in table.size():
			var piece: Dictionary = table[i]
			if piece.is_empty() or not pool.has(String(piece.get("id", ""))):
				continue
			found += 1
			var value: int = int((content.call("material", String(piece["id"])) as Dictionary).get("value", 0))
			check_eq(int(piece.get("count", 0)), 1, "one piece per place")
			check_eq(int(piece.get("price", 0)), maxi(1, roundi(value * mult)), "price = value × 1.5 (%s)" % piece["id"])
			check((laid[i] as Dictionary).has("x"), "the piece has room on the table grid")
			if not bought:
				var before: int = int(meta.call("box"))
				var stash_before: int = (meta.call("stash") as Array).size()
				check(meta.call("buy", i), "bought")
				check_eq(int(meta.call("box")), before - int(piece["price"]), "gold paid")
				check_eq((meta.call("stash") as Array).size(), stash_before + 1, "it lies in the stash")
				bought = true
		check(found >= int(span[0]) and found <= int(span[-1]), "0 to 4 pieces of loot (%d)" % found)
		counts[found] = int(counts.get(found, 0)) + 1
	check(counts.has(0) and counts.size() >= 4, "the number differs from pull to pull (%s)" % str(counts))
	check(bought, "some table had loot")
