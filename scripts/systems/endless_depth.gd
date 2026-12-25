class_name EndlessDepth
extends RefCounted
## The endless dungeon (data/endless.json), only rules. It has no last floor: every floor is a floor
## of an open dungeon (its look, enemies, bosses and traps) that is as strong as its depth, whatever
## place it is. After every boss there are several holes to choose from (choices), each with a
## place, dangers and a reward for the next floor, and a rope home.
## A plan is one floor: {from: dungeon id, index: its floor there, dangers: [ids], reward: id}.
## RunState.depth holds the plan of the floor the run is on ({} = a normal dungeon).

## Its id where dungeon ids are used (Content.active_dungeon). It is not in dungeons.json, so lists
## of all dungeons (contracts, lexicon, loot) do not have it.
const ID: String = Content.ENDLESS


static func rules() -> Dictionary:
	return Content.get_file("endless")


static func danger(id: String) -> Dictionary:
	return (rules().get("dangers", {}) as Dictionary).get(id, {})


static func reward(id: String) -> Dictionary:
	return (rules().get("rewards", {}) as Dictionary).get(id, {})


# --- Plans -------------------------------------------------------------------------------

## The places that may come: [dungeon id, floor index] of every floor of the open dungeons.
static func places() -> Array[Array]:
	var list: Array[Array] = []
	for id: String in Content.dungeons():
		if MetaState.is_dungeon_open(id):
			for index in Content.floors(id).size():
				list.append([id, index])
	return list


## The names of those places (themes), each once.
static func area_names() -> Array[String]:
	var names: Array[String] = []
	for place: Array in places():
		var area: String = Language.translate(String(Content.floor_data(int(place[1]), String(place[0])).get("name", "")))
		if not names.has(area):
			names.append(area)
	return names


static func theme_of(plan: Dictionary) -> String:
	var floors: Array = Content.floors(String(plan.get("from", "")))
	var index: int = int(plan.get("index", 0))
	return String((floors[index] as Dictionary).get("theme", "")) if index >= 0 and index < floors.size() else ""


## The first floor of a run: some place, no danger, no reward.
static func start_plan(rng: RandomNumberGenerator) -> Dictionary:
	var all: Array[Array] = places()
	var place: Array = all[rng.randi() % all.size()]
	return {"from": String(place[0]), "index": int(place[1]), "dangers": [], "reward": ""}


## The holes after the boss of floor `number` (1 = the first) in the place of `now`: different
## places (not the same again), different dangers and rewards, as far as there are enough.
static func choices(number: int, now: Dictionary, rng: RandomNumberGenerator) -> Array[Dictionary]:
	var plans: Array[Dictionary] = []
	var themes: Array[String] = [theme_of(now)]
	var dangers: Array = []
	var rewards: Array = []
	for i in int(rules().get("ways", 2)):
		var options: Array[Dictionary] = []
		for place: Array in places():
			var option: Dictionary = {"from": String(place[0]), "index": int(place[1])}
			if not themes.has(theme_of(option)):
				options.append(option)
		var plan: Dictionary = options[rng.randi() % options.size()] if not options.is_empty() else start_plan(rng)
		themes.append(theme_of(plan))
		var own: Array = []
		for j in 2 if number + 1 >= int(rules().get("second_danger_from", 99)) else 1:
			own.append(_pick(rules().get("dangers", {}), dangers, [], rng))
			dangers.append(own.back())
		plan["dangers"] = own
		plan["reward"] = _pick(rules().get("rewards", {}), rewards, own, rng)
		rewards.append(plan["reward"])
		plans.append(plan)
	return plans


## One id of `table` by weight: none of `used`, none whose "not_with" has one of `beside`.
static func _pick(table: Dictionary, used: Array, beside: Array, rng: RandomNumberGenerator) -> String:
	var weights: Array = []
	for id: String in table:
		var banned: Array = (table[id] as Dictionary).get("not_with", [])
		if not used.has(id) and not beside.any(func(other: Variant) -> bool: return banned.has(other)):
			weights.append([id, float((table[id] as Dictionary).get("weight", 1.0))])
	return Content.pick_weighted(weights, rng)


# --- The floor ---------------------------------------------------------------------------

## Floor `number` (1 = the first) of `plan`, like Content.floor_data: look, enemies, bosses and traps
## of its place, all numbers from the depth (curve), then the dangers and the reward. `first` = the
## first floor of the run (no locked rooms).
static func floor_data(number: int, plan: Dictionary, first: bool = false) -> Dictionary:
	var result: Dictionary = Content.floor_data(int(plan.get("index", 0)), String(plan.get("from", "")))
	for key: String in ["first_room_enemies", "sacrifice_chance", "item_room", "shop_room", "secret_room", "special_room", "mini_boss"]:
		result.erase(key)
	var depth: int = maxi(0, number - 1)
	var sizes: Dictionary = rules().get("floor", {})
	result["rooms"] = mini(int(sizes.get("rooms", 5)) + depth / int(sizes.get("rooms_every", 5)), int(sizes.get("rooms_max", 8)))
	var most: int = int(sizes.get("enemies_max", 9))
	var more: int = depth / int(sizes.get("enemies_every", 4))
	var count: Array = sizes.get("enemy_count", [3, 6])
	result["enemy_count"] = [mini(int(count[0]) + more, most - 2), mini(int(count[-1]) + more, most)]
	result["key_doors"] = [] if first else sizes.get("key_doors", [])
	var curve: Dictionary = rules().get("curve", {})
	var bosses: Array = (result.get("bosses", []) as Array).map(func(id: Variant) -> Array: return [id, 1.0])
	result["hp_mult"] = float(curve.get("enemy_hp", 4.0)) * pow(float(curve.get("enemy_growth", 1.2)), depth) / _average(result.get("enemies", []), "hp")
	result["boss_hp_mult"] = float(curve.get("boss_hp", 75.0)) * pow(float(curve.get("boss_growth", 1.2)), depth) / _average(bosses, "hp")
	result["damage_mult"] = (float(curve.get("damage", 1.0)) + float(curve.get("damage_step", 0.1)) * depth) / _average(result.get("enemies", []), "damage")
	result["exp_mult"] = 1.0 + float(curve.get("exp_step", 0.0)) * depth
	result["shop_mult"] = 1.0 + float(curve.get("shop_step", 0.0)) * depth
	result["gold_mult"] = 1.0 + float(curve.get("gold_step", 0.0)) * depth
	for id: Variant in plan.get("dangers", []):
		_add_danger(result, danger(String(id)))
	var wins: Dictionary = reward(String(plan.get("reward", "")))
	result["gold_mult"] = float(result["gold_mult"]) * float(wins.get("gold", 1.0))
	result["extra_drops"] = int(wins.get("drops", 0))
	result["boss_items"] = int(wins.get("boss_items", 0))
	result["boss_chest"] = String(wins.get("chest", ""))
	result["heal"] = int(wins.get("heal", 0))
	result["give"] = wins.get("give", {})
	return result


static func _add_danger(result: Dictionary, info: Dictionary) -> void:
	for key: String in ["hp", "damage"]:
		result[key + "_mult"] = float(result[key + "_mult"]) * float(info.get(key, 1.0))
	result["boss_hp_mult"] = float(result["boss_hp_mult"]) * float(info.get("hp", 1.0))
	result["speed_mult"] = float(result.get("speed_mult", 1.0)) * float(info.get("speed", 1.0))
	var count: Array = result["enemy_count"]
	result["enemy_count"] = [int(count[0]) + int(info.get("enemies", 0)), int(count[1]) + int(info.get("enemies", 0))]
	if info.has("dark"):
		result["dark"] = true
		result["light"] = (result.get("light", [1.0, 0.75, 0.5]) as Array).map(func(part: Variant) -> float: return float(part) * float(info["dark"]))
	result["no_heal"] = bool(result.get("no_heal", false)) or bool(info.get("no_heal", false))
	var traps: int = int(info.get("traps", 0))
	if traps > 0:
		# A place without traps gets those of the quiet rooms.
		var own: Array = result.get("hazards", [])
		var list: Array = []
		for entry: Array in own if not own.is_empty() else (Content.floors_extra("quiet_rooms") as Dictionary).get("trap_hazards", []):
			list.append([entry[0], [int(entry[1][0]) + traps, int(entry[1][-1]) + traps]])
		result["hazards"] = list


## The average of `key` (enemies.json) over [[enemy id, weight], …].
static func _average(list: Array, key: String) -> float:
	var total: float = 0.0
	var weight: float = 0.0
	for entry: Array in list:
		total += float(Content.enemy(String(entry[0])).get(key, 1.0)) * float(entry[1])
		weight += float(entry[1])
	return maxf(0.1, total / weight) if weight > 0.0 else 1.0


## What is dangerous on the floor of `plan`, translated, one sentence each.
static func danger_texts(plan: Dictionary) -> PackedStringArray:
	var lines: PackedStringArray = []
	for id: Variant in plan.get("dangers", []):
		lines.append(Language.translate(String(danger(String(id)).get("text", ""))))
	return lines


static func reward_text(plan: Dictionary) -> String:
	var text: String = String(reward(String(plan.get("reward", ""))).get("text", ""))
	return Language.translate(text) if not text.is_empty() else ""


# --- Record and where to start -------------------------------------------------------------

## The floors a run may start on (1, 6, 11 …): every one that was reached already.
static func starts() -> Array[int]:
	var list: Array[int] = [1]
	var every: int = maxi(1, int((rules().get("start", {}) as Dictionary).get("every", 5)))
	while list.back() + every <= MetaState.depth_record():
		list.append(list.back() + every)
	return list


## The start chosen on the board (the first floor if it is not possible).
static func chosen_start() -> int:
	var chosen: int = int(MetaState.read_value("depth_start", 1))
	return chosen if starts().has(chosen) else 1


## So many free items wait on floor `start` for the floors left out.
static func gifts(start: int) -> int:
	var info: Dictionary = rules().get("start", {})
	return mini((start - 1) / maxi(1, int(info.get("every", 5))) * int(info.get("gifts", 0)), int(info.get("gifts_max", 8)))
