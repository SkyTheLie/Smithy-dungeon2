class_name Contracts
extends RefCounted
## Egon's daily contracts (data/contracts.json), only rules: every day a few notes hang in his shop,
## one may be taken, with gold staked on it. It counts for the next run in the dungeon written on
## it (ContractTracker watches that run) and is settled when the run ends: won = pay and the stake
## times the odds, lost = the stake is gone. Saved in MetaState ("contracts_today", "contract",
## "contract_result").
## A note: {id, dungeon, n, what (enemy / loot id), minutes, limit {what: at most}, gold, odds}.
## The taken one also has "stake".


static func rules() -> Dictionary:
	return Content.get_file("contracts")


static func data(id: String) -> Dictionary:
	return (rules().get("contracts", {}) as Dictionary).get(id, {})


## Egon offers contracts from this day on (not during his tours).
static func unlocked() -> bool:
	return MetaState.tutorial_done() and MetaState.day() >= int(rules().get("from_day", 1))


# --- The notes of a day ----------------------------------------------------------------

## The notes hanging there today (rolled once a day, then saved).
static func today() -> Array[Dictionary]:
	var saved: Dictionary = MetaState.read_value("contracts_today", {})
	if int(saved.get("day", -1)) != MetaState.day():
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		return roll_today(rng)
	var notes: Array[Dictionary] = []
	for note: Variant in (saved.get("notes", []) as Array):
		if note is Dictionary:
			notes.append(note)
	return notes


## New notes for today, every kind at most once.
static func roll_today(rng: RandomNumberGenerator) -> Array[Dictionary]:
	var notes: Array[Dictionary] = []
	var all: Dictionary = rules().get("contracts", {})
	for i in int(rules().get("per_day", 3)):
		var weights: Array = []
		for id: String in all:
			var free: bool = notes.all(func(note: Dictionary) -> bool: return String(note["id"]) != id)
			if free and _possible(id):
				weights.append([id, float((all[id] as Dictionary).get("weight", 1.0))])
		if weights.is_empty():
			break
		var note: Dictionary = make_note(Content.pick_weighted(weights, rng), _roll_dungeon(rng), rng)
		if not note.is_empty():
			notes.append(note)
	MetaState.write_value("contracts_today", {"day": MetaState.day(), "notes": notes})
	MetaState.save_game()
	return notes


static func _possible(id: String) -> bool:
	return String(data(id).get("needs", "")) != "potions" or MetaState.potions_unlocked()


## The newest open dungeon most of the time, else one of those before.
static func _roll_dungeon(rng: RandomNumberGenerator) -> String:
	var open: Array[String] = []
	for id: String in Content.dungeons():
		if MetaState.is_dungeon_open(id):
			open.append(id)
	if open.is_empty():
		return Content.dungeon_id("")
	if open.size() == 1 or rng.randf() < float(rules().get("newest_chance", 0.65)):
		return open.back()
	return open[rng.randi_range(0, open.size() - 2)]


## A note of kind `id` for `dungeon` ({} = not possible there).
static func make_note(id: String, dungeon: String, rng: RandomNumberGenerator) -> Dictionary:
	var info: Dictionary = data(id)
	var span: Array = info.get("n", [1, 1])
	var note: Dictionary = {"id": id, "dungeon": dungeon, "n": rng.randi_range(int(span[0]), int(span[1])),
			"gold": roundi(gold_step(dungeon) * float(info.get("worth", 1.0))), "odds": float(info.get("odds", 1.5))}
	if info.has("limit"):
		note["limit"] = (info["limit"] as Dictionary).duplicate()
	if info.has("minutes_per_floor"):
		note["minutes"] = roundi(float(info["minutes_per_floor"]) * (int(note["n"]) - 1))
	match String(info.get("goal", "")):
		"kill":
			note["what"] = Content.pick_weighted(_enemies(dungeon), rng)
		"loot":
			note["what"] = Content.pick_weighted(_loot(dungeon), rng)
	if note.has("what") and String(note["what"]).is_empty():
		return {}
	return note


## Gold of the smallest step in `dungeon` (deeper dungeons pay like their prices).
static func gold_step(dungeon: String) -> float:
	return float(rules().get("gold", 20)) * float(Content.dungeon(dungeon).get("shop_mult", 1.0))


## [[enemy id, weight], …] of the first floors of `dungeon` (so everybody can meet them).
static func _enemies(dungeon: String) -> Array:
	var weights: Dictionary = {}
	for i in mini(int(rules().get("enemy_floors", 2)), Content.floors(dungeon).size()):
		for entry: Array in Content.floor_data(i, dungeon).get("enemies", []):
			weights[String(entry[0])] = float(weights.get(String(entry[0]), 0.0)) + float(entry[1])
	var list: Array = []
	for id: String in weights:
		list.append([id, weights[id]])
	return list


## [[loot id, weight], …] those enemies drop often enough; the more it drops, the more likely.
static func _loot(dungeon: String) -> Array:
	var weights: Dictionary = {}
	for entry: Array in _enemies(dungeon):
		for drop: Dictionary in Content.enemy_loot(String(entry[0])):
			var id: String = String(drop.get("id", ""))
			var chance: float = float(drop.get("chance", 0.0))
			if chance >= float(rules().get("min_loot_chance", 0.25)) and not Quests.is_stone(id):
				weights[id] = float(weights.get(id, 0.0)) + float(entry[1]) * chance
	var list: Array = []
	for id: String in weights:
		list.append([id, weights[id]])
	return list


# --- Texts -----------------------------------------------------------------------------

static func title(note: Dictionary) -> String:
	return Language.translate(String(data(String(note.get("id", ""))).get("name", "")))


## What to do, translated, with the numbers filled in.
static func text(note: Dictionary) -> String:
	var info: Dictionary = data(String(note.get("id", "")))
	var line: String = Language.translate(String(info.get("text", "")))
	var values: Array = []
	if "%d" in line:
		values.append(int(note.get("n", 1)))
	if note.has("what"):
		values.append(what_name(note))
	elif note.has("minutes"):
		values.append(int(note["minutes"]))
	elif line.count("%d") > 1:
		values.append(int((note.get("limit", {}) as Dictionary).values().front()))
	return line % values if not values.is_empty() else line


static func what_name(note: Dictionary) -> String:
	var what: String = String(note.get("what", ""))
	var entry: Dictionary = Content.enemy(what) if String(data(String(note.get("id", ""))).get("goal", "")) == "kill" else Content.material(what)
	return Language.translate(String(entry.get("name", what)))


static func dungeon_name(note: Dictionary) -> String:
	return Language.translate(String(Content.dungeon(String(note.get("dungeon", ""))).get("name", "")))


# --- Taking one ------------------------------------------------------------------------

## The contract taken and not settled yet ({} = none).
static func active() -> Dictionary:
	return MetaState.read_value("contract", {})


## The amounts of gold that can be staked on `note` (the first is 0).
static func stakes(note: Dictionary) -> Array[int]:
	var list: Array[int] = []
	for step: Variant in rules().get("stakes", [0]):
		list.append(roundi(gold_step(String(note.get("dungeon", ""))) * float(step)))
	return list


## What Egon pays when it is won: the pay and the stake times the odds.
static func payout(note: Dictionary, stake: int) -> int:
	return int(note.get("gold", 0)) + roundi(maxi(0, stake) * float(note.get("odds", 1.0)))


## Takes note `index` of today with `stake` gold from the box. false: one is running already, no
## such stake, or not enough gold.
static func take(index: int, stake: int) -> bool:
	var notes: Array[Dictionary] = today()
	if not active().is_empty() or index < 0 or index >= notes.size() or bool(notes[index].get("gone", false)):
		return false
	if not stakes(notes[index]).has(stake) or stake > MetaState.box():
		return false
	var note: Dictionary = notes[index].duplicate(true)
	note["stake"] = stake
	MetaState.write_value("contract", note)
	MetaState.write_value("box", MetaState.box() - stake)
	notes[index]["gone"] = true
	MetaState.write_value("contracts_today", {"day": MetaState.day(), "notes": notes})
	MetaState.save_game()
	return true


## Gives the contract back before its run: the stake returns, the note hangs there again.
static func give_back() -> bool:
	var note: Dictionary = active()
	if note.is_empty():
		return false
	var notes: Array[Dictionary] = today()
	for one: Dictionary in notes:
		if String(one["id"]) == String(note["id"]) and String(one["dungeon"]) == String(note["dungeon"]):
			one.erase("gone")
	MetaState.write_value("contracts_today", {"day": MetaState.day(), "notes": notes})
	MetaState.write_value("box", MetaState.box() + int(note.get("stake", 0)))
	MetaState.write_value("contract", {})
	MetaState.save_game()
	return true


# --- The run -----------------------------------------------------------------------------

## Watches the contract in a run in `dungeon` (null = none for this dungeon).
static func tracker_for(dungeon: String) -> ContractTracker:
	var note: Dictionary = active()
	if note.is_empty() or String(note.get("dungeon", "")) != dungeon:
		return null
	return ContractTracker.new(note)


## The run is over (before MetaState.end_run): pays or keeps the stake. Loot to bring is taken out
## of `kept` (the bag places that come home). Returns {won, gold, stake, id} ({} = no contract).
static func settle(tracker: ContractTracker, kept: Array[Dictionary]) -> Dictionary:
	if tracker == null or active().is_empty():
		return {}
	var note: Dictionary = tracker.note
	if tracker.goal == "loot" and tracker.state == ContractTracker.State.OPEN and tracker.progress >= tracker.needed():
		if _take_loot(kept, String(note.get("what", "")), int(note.get("n", 1))):
			tracker.state = ContractTracker.State.WON
	var stake: int = int(note.get("stake", 0))
	var result: Dictionary = {"won": tracker.is_won(), "stake": stake, "id": String(note.get("id", "")), "gold": 0}
	if tracker.is_won():
		result["gold"] = payout(note, stake)
		MetaState.write_value("box", MetaState.box() + int(result["gold"]))
	MetaState.write_value("contract", {})
	MetaState.write_value("contract_result", result)
	return result


## Takes `count` of loot `id` out of the places; false (nothing taken) if there is less.
static func _take_loot(places: Array[Dictionary], id: String, count: int) -> bool:
	var there: int = 0
	for place: Dictionary in places:
		if String(place.get("id", "")) == id:
			there += int(place.get("count", 0))
	if there < count:
		return false
	for i in range(places.size() - 1, -1, -1):
		if String(places[i].get("id", "")) != id or count <= 0:
			continue
		var taken: int = mini(count, int(places[i].get("count", 0)))
		count -= taken
		places[i]["count"] = int(places[i]["count"]) - taken
		if int(places[i]["count"]) <= 0:
			places.remove_at(i)
	return true


## The last result, once ({} = nothing new), for Egon's comment.
static func take_result() -> Dictionary:
	var result: Dictionary = MetaState.read_value("contract_result", {})
	if not result.is_empty():
		MetaState.write_value("contract_result", {})
		MetaState.save_game()
	return result
