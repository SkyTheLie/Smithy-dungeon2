extends "res://assets/_reference/_lib/base_test.gd"
## Buying back (MetaState.sold_today / buy_back): a sale is remembered (newest first, at most
## BUY_BACK_PLACES); buying back costs the same gold and puts the piece into the stash; too little
## gold: nothing happens; a new day forgets the sales. The shop shows them in its buy-back places.

func run() -> void:
	var meta: Script = script("res://scripts/systems/meta_state.gd")
	meta.call("start_new")
	meta.call("finish_tutorial")
	for i in 4:
		meta.call("admin_give_loot", "rat_fur")
	var box: int = meta.call("box")
	var gold: int = 0
	for i in 4:
		gold += int(meta.call("sell", 0))
	check(gold > 0 and int(meta.call("box")) == box + gold, "sold four furs")
	var sold: Array = script("res://scripts/systems/stash_comfort.gd").call("sold_today")
	check_eq(sold.size(), int(script("res://scripts/systems/stash_comfort.gd").get("BUY_BACK_PLACES")), "Egon remembers the last ones")
	var price: int = int((sold[0] as Dictionary).get("gold", 0))
	var before: int = meta.call("box")
	check(script("res://scripts/systems/stash_comfort.gd").call("buy_back", 0), "buy back the newest sale")
	check_eq(int(meta.call("box")), before - price, "for the same price")
	check((meta.call("stash") as Array).any(func(p: Dictionary) -> bool: return p.get("id") == "rat_fur"), "the fur is back in the stash")
	for piece: Dictionary in meta.call("stash"):
		check(meta.call("is_loot", piece), "the bought-back fur is loot again, not gear")
	_amber_back_for_trade(meta)
	check_eq((script("res://scripts/systems/stash_comfort.gd").call("sold_today") as Array).size(), int(script("res://scripts/systems/stash_comfort.gd").get("BUY_BACK_PLACES")) - 1, "that sale is gone from the list")
	meta.call("write_value", "box", 0)
	check(not script("res://scripts/systems/stash_comfort.gd").call("buy_back", 0), "no gold: no buying back")
	var shop: Control = (load("res://scenes/shop/shop.tscn") as PackedScene).instantiate()
	root.add_child(shop)
	current_scene = shop
	await process_frame
	await process_frame
	var slots: Array = shop.get("_buy_back_slots")
	check(not (slots[0] as Object).call("is_empty") and (slots[slots.size() - 1] as Object).call("is_empty"), "the shop shows the remembered sales")
	shop.queue_free()
	await process_frame
	meta.call("admin_next_day")
	check((script("res://scripts/systems/stash_comfort.gd").call("sold_today") as Array).is_empty(), "a new day forgets the sales")


## Sold amber by mistake and bought it back: the bigger stash (ruby + amber) still works; an old
## save with the amber stored as gear is repaired when it is read.
func _amber_back_for_trade(meta: Script) -> void:
	var comfort: Script = script("res://scripts/systems/stash_comfort.gd")
	var trades: Script = script("res://scripts/systems/trades.gd")
	var box: int = meta.call("box")
	meta.call("write_value", "box", 1000)
	meta.call("admin_give_loot", "ruby")
	meta.call("admin_give_loot", "amber")
	var at: int = -1
	var own: Array = meta.call("stash")
	for i in own.size():
		if (own[i] as Dictionary).get("id") == "amber":
			at = i
	meta.call("sell", at)
	check(not trades.call("can_trade", "lager_gross"), "amber sold: no bigger stash")
	check(comfort.call("buy_back", 0), "amber bought back")
	check(trades.call("can_trade", "lager_gross"), "bought-back amber counts for the trade")
	# An old save: the amber lies there as gear.
	own = meta.call("stash")
	for piece: Dictionary in own:
		if piece.get("id") == "amber":
			piece["rarity"] = 1
	meta.call("write_value", "stash", own)
	meta.call("save_game")
	check(not trades.call("can_trade", "lager_gross"), "amber stored as gear does not count")
	meta.call("reload")
	check(trades.call("can_trade", "lager_gross"), "reading the save repairs it")
	meta.call("write_value", "box", box)
