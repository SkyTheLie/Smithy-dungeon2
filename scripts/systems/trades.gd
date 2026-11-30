class_name Trades
extends RefCounted
## Egon's exchange (data/trades.json): loot from home against a container, a backpack, a potion or
## a relic, without gold. Rules about the data and the exchange itself (trade, at the bottom), the shop
## (Tausch tab) shows it.


## The offers in their order (each {id, give, get, unlock?}).
static func all() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for entry: Variant in Content.get_file("trades").get("trades", []):
		if entry is Dictionary:
			list.append(entry)
	return list


static func find(id: String) -> Dictionary:
	for offer: Dictionary in all():
		if String(offer.get("id", "")) == id:
			return offer
	return {}


## true when the offer's "unlock" is met (MetaState.meets).
static func is_open(offer: Dictionary) -> bool:
	return MetaState.meets(offer.get("unlock", {}))


## true for an offer that can be traded only once per save ("once": true).
static func is_once(offer: Dictionary) -> bool:
	return bool(offer.get("once", false))


## true when a once-only offer was already traded.
static func is_used_up(offer: Dictionary) -> bool:
	return is_once(offer) and MetaState.trade_done(String(offer.get("id", "")))


## How many columns the stash gains from this offer (get.stash_columns, 0 = none).
static func stash_columns(offer: Dictionary) -> int:
	return maxi(0, int((offer.get("get", {}) as Dictionary).get("stash_columns", 0)))


## How many rows the stash gains from this offer (get.stash_rows, 0 = none).
static func stash_rows(offer: Dictionary) -> int:
	return maxi(0, int((offer.get("get", {}) as Dictionary).get("stash_rows", 0)))


## true when the offer gives something real: a piece for the stash or a bigger stash.
static func gives_something(offer: Dictionary) -> bool:
	return stash_columns(offer) > 0 or stash_rows(offer) > 0 or not piece_of(offer).is_empty()


## Why an offer cannot be traded now apart from its cost (translated), "" when it can.
static func lock_reason(offer: Dictionary) -> String:
	var unlock: Dictionary = offer.get("unlock", {})
	if is_used_up(offer):
		return Language.translate("Schon getauscht")
	if is_open(offer):
		return ""
	if unlock.has("quest") and not MetaState.quest_done(String(unlock["quest"])):
		return Language.translate("Nach der Quest: %s") % Language.translate(String(Quests.data(String(unlock["quest"])).get("name", "")))
	if unlock.has("open") and not MetaState.is_dungeon_open(String(unlock["open"])):
		return Language.translate("Erst wenn offen: %s") % Language.translate(String((Content.dungeons().get(String(unlock["open"]), {}) as Dictionary).get("name", "")))
	if unlock.has("dungeon") and not MetaState.has_won(String(unlock["dungeon"])):
		return Language.translate("Nach dem Sieg in: %s") % Language.translate(String((Content.dungeons().get(String(unlock["dungeon"]), {}) as Dictionary).get("name", "")))
	return Language.translate("Ab Stufe %d") % int(unlock.get("level", 0))


## What the offer gives, as a piece for the stash ({} if the data is wrong or it gives no piece,
## e.g. a bigger stash).
static func piece_of(offer: Dictionary) -> Dictionary:
	var gets: Dictionary = offer.get("get", {})
	if gets.has("container") and not ShopGoods.container_data(String(gets["container"])).is_empty():
		return {"id": String(gets["container"]), "container": true}
	if gets.has("backpack") and not BagLayout.backpack(String(gets["backpack"])).is_empty():
		return {"id": String(gets["backpack"]), "backpack": true}
	if gets.has("potion") and not Content.potion(String(gets["potion"])).is_empty():
		return {"id": String(gets["potion"]), "potion": true}
	if gets.has("loot") and not Content.material(String(gets["loot"])).is_empty():
		return {"id": String(gets["loot"]), "count": 1}
	if gets.has("relic") and not Content.item(String(gets["relic"])).is_empty():
		return {"id": String(gets["relic"]), "relic": true, "left": maxi(1, int(gets.get("runs", 1)))}
	return {}


## The price: [[loot id, count], …] with counts > 0.
static func costs(offer: Dictionary) -> Array[Array]:
	var list: Array[Array] = []
	var give: Dictionary = offer.get("give", {})
	for id: String in give:
		if int(give[id]) > 0:
			list.append([id, int(give[id])])
	return list


# --- Egon's exchange (data/trades.json, rules in Trades) -------------------------------

## How much loot `id` is at home: stash (also "Kein Platz"), the bag at home, the containers.
static func home_count(id: String) -> int:
	return stash_count(id) + MetaState.bag_model().count_of(id)


## How much loot `id` is in the stash at home (also "Kein Platz") and its containers, without the
## bag (during a run the bag is the run's: the Tausch page in the dungeon adds RunState.bag).
static func stash_count(id: String) -> int:
	var total: int = 0
	for piece: Dictionary in MetaState.stash():
		if ShopGoods.is_box(piece):
			for stored: Variant in piece.get("items", []):
				if stored is Dictionary and String((stored as Dictionary).get("id", "")) == id and MetaState.is_loot(stored):
					total += int((stored as Dictionary).get("count", 1))
		elif MetaState.is_loot(piece) and String(piece.get("id", "")) == id:
			total += int(piece.get("count", 1))
	return total


## true when offer `id` is open, its piece exists and everything it costs is at home.
static func can_trade(id: String) -> bool:
	var offer: Dictionary = Trades.find(id)
	if offer.is_empty() or not Trades.is_open(offer) or Trades.is_used_up(offer) or not Trades.gives_something(offer):
		return false
	for cost: Array in Trades.costs(offer):
		if home_count(String(cost[0])) < int(cost[1]):
			return false
	return true


## Exchange offer `id`: its loot goes (first from "Kein Platz", then the stash, the bag, the
## containers), its piece comes into the stash. false = nothing changed.
static func trade(id: String) -> bool:
	if not can_trade(id):
		return false
	var offer: Dictionary = Trades.find(id)
	var own: Array[Dictionary] = MetaState.stash()
	var bag: Bag = MetaState.bag_model()
	for cost: Array in Trades.costs(offer):
		var loot: String = String(cost[0])
		var left: int = int(cost[1])
		# Stash: pieces without room first, then those in the grid.
		for placed: bool in [false, true]:
			for i in range(own.size() - 1, -1, -1):
				if left <= 0:
					break
				var piece: Dictionary = own[i]
				if ItemGrid.is_placed(piece) != placed or not MetaState.is_loot(piece) or String(piece.get("id", "")) != loot:
					continue
				var taken: int = mini(left, int(piece.get("count", 1)))
				left -= taken
				piece["count"] = int(piece.get("count", 1)) - taken
				if int(piece["count"]) <= 0:
					own.remove_at(i)
		var from_bag: int = mini(left, bag.count_of(loot))
		if from_bag > 0 and bag.remove(loot, from_bag):
			left -= from_bag
		for piece: Dictionary in own:
			if left <= 0:
				break
			if not ShopGoods.is_box(piece):
				continue
			var items: Array = (piece.get("items", []) as Array).duplicate(true)
			for i in range(items.size() - 1, -1, -1):
				if left <= 0:
					break
				var stored: Dictionary = items[i]
				if String(stored.get("id", "")) != loot or not MetaState.is_loot(stored):
					continue
				var taken: int = mini(left, int(stored.get("count", 1)))
				left -= taken
				stored["count"] = int(stored.get("count", 1)) - taken
				if int(stored["count"]) <= 0:
					items.remove_at(i)
			piece["items"] = items
	if Trades.is_once(offer):
		var done: Array = MetaState.trades_done()
		done.append(id)
		MetaState.write_value("trades_done", done)
	var wider: int = Trades.stash_columns(offer)
	var taller: int = Trades.stash_rows(offer)
	if wider > 0 or taller > 0:
		# The grid grows before the stash is written, so pieces without room find a place.
		MetaState.write_value("stash_extra_columns", MetaState.stash_extra_columns() + wider)
		MetaState.write_value("stash_extra_rows", MetaState.stash_extra_rows() + taller)
	else:
		var gained: Dictionary = Trades.piece_of(offer)
		own.append(gained if MetaState.is_loot(gained) else MetaState.owned_piece(gained))
	MetaState.write_stash(own)
	MetaState.save_bag(bag)
	MetaState.save_game()
	Progress.add_count("trades")
	return true
