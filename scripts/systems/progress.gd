class_name Progress
extends RefCounted
## What stays between runs (user://progress.cfg): items picked up at least once (for the
## Lexikon), enemies killed, bosses beaten, runs won, achievements (data/achievements.json), and
## from that the unlocked items.
## An item with "unlock" in data/items.json is not in any pool until its condition is met:
##   {"type": "boss", "id": "rat_king"}   beat that boss once
##   {"type": "wins", "count": 1}          win that many runs
##   {"type": "kills", "count": 200}       kill that many enemies (all runs together)
##   {"type": "discovered", "count": 25}   pick up that many different items
##   {"type": "best", "key": "coins", "count": 55}   reach that value once in some run; keys:
##        hearts (heart containers at once), coins, blue (blue hearts at once), clean_floors
##        (floors in a row without a hit), pacts (in one run), floor (floor reached)
##   {"type": "fast_win", "count": 25}     win a run in less than that many minutes
##   {"type": "kill", "id": "rat", "count": 150}   beat that enemy so often (all runs together)
##   {"type": "count", "key": "deaths", "count": 10}   something done so often (all runs and
##        save slots together); keys: COUNT_KEYS
##   "best" also takes "kills_run" (enemies in one run) and "loot:<id>" (that many of a loot of
##        data/loot.json in the bag at once, e.g. "loot:ruby", "loot:bomb").
##   {"type": "achievement", "id": "boss_lich"}   that achievement is reached (its reward)
## Achievements (data/achievements.json) also take:
##   {"type": "met", "count": 25}           that many different enemies beaten
##   {"type": "dungeon_enemies", "id": "glut"}   every enemy of that dungeon beaten once (no id: of all)
##   {"type": "achievements", "count": 10}  that many achievements reached
##   {"type": "all_achievements"}           every other achievement reached
## The functions that count something return the ids unlocked by it (for the "Freigeschaltet"
## banner). Runs themselves are still not saved.

const PATH: String = "user://progress.cfg"
const SECTION: String = "progress"

## Loaded once; written after every change (small file).
static var _config: ConfigFile

## What "count" unlocks may count (RunState.count, MetaState, Dungeon add to them).
const COUNT_KEYS: Array[String] = ["deaths", "deaths_trap", "deaths_bomb", "secret_rooms", "sacrifices",
		"bombs_used", "chests", "potions", "rerolls", "egon_buys", "rare_buys", "trades", "undead",
		"pacts", "floors", "boss_kills", "shop_buys", "rocks"]

## Opened since the last take_fresh() and not yet shown by the run (RunState.announce takes them
## out): the shop shows them (e.g. unlocks by dying, by Egon's lever).
static var _fresh: Array[String] = []
## Achievements reached by a change (data/achievements.json "unlock") and not shown yet
## (RunState.announce, the shop take them with take_new_achievements).
static var _fresh_achievements: Array[String] = []


static func is_unlocked(id: String) -> bool:
	return meets(Content.item(id).get("unlock", {}))


## true if an "unlock" condition (items, characters) is met; an empty one always is.
static func meets(unlock: Dictionary) -> bool:
	if unlock.is_empty():
		return true
	match String(unlock.get("type", "")):
		"boss":
			return beaten_bosses().has(String(unlock.get("id", "")))
		"wins":
			return wins() >= int(unlock.get("count", 1))
		"kills":
			return kills() >= int(unlock.get("count", 1))
		"discovered":
			return discovered().size() >= int(unlock.get("count", 1))
		"best":
			return best(String(unlock.get("key", ""))) >= int(unlock.get("count", 1))
		"fast_win":
			var fastest: float = float(_read("fastest_win", 0.0))
			return fastest > 0.0 and fastest < int(unlock.get("count", 1)) * 60.0
		"kill":
			return enemy_kills(String(unlock.get("id", ""))) >= int(unlock.get("count", 1))
		"count":
			return count(String(unlock.get("key", ""))) >= int(unlock.get("count", 1))
		"achievement":
			return has_achievement(String(unlock.get("id", "")))
		"met":
			return met_enemies().size() >= int(unlock.get("count", 1))
		"dungeon_enemies":
			var hunt: Array[int] = dungeon_hunt(String(unlock.get("id", "")))
			return hunt[1] > 0 and hunt[0] >= hunt[1]
		"achievements":
			return achievements().size() >= int(unlock.get("count", 1))
		"all_achievements":
			return achievements().size() >= Content.achievements().size() - 1
	return false


## [beaten, all] different enemies of dungeon `dungeon_id` (Content.dungeon_enemies; "" = of every
## dungeon together, each enemy once).
static func dungeon_hunt(dungeon_id: String) -> Array[int]:
	var ids: Array[String] = []
	for id: String in Content.dungeons():
		if dungeon_id.is_empty() or id == dungeon_id:
			for enemy: String in Content.dungeon_enemies(id):
				if not ids.has(enemy):
					ids.append(enemy)
	var met: Array = met_enemies()
	var beaten: int = 0
	for enemy: String in ids:
		if met.has(enemy):
			beaten += 1
	return [beaten, ids.size()]


## How often `key` (COUNT_KEYS) was done, in all runs together.
static func count(key: String) -> int:
	return int((_read("counts", {}) as Dictionary).get(key, 0))


## Counts `key` up by `amount`; returns the ids unlocked by it.
static func add_count(key: String, amount: int = 1) -> Array[String]:
	if amount <= 0 or not COUNT_KEYS.has(key):
		return []
	var all: Dictionary = (_read("counts", {}) as Dictionary).duplicate()
	all[key] = int(all.get(key, 0)) + amount
	return _change("counts", all)


## How often enemy `id` was beaten.
static func enemy_kills(id: String) -> int:
	return int((_read("enemy_kills", {}) as Dictionary).get(id, 0))


## Enemy `id` was beaten once more: counts for "kill" and "kills".
static func add_enemy_kill(id: String) -> Array[String]:
	var all: Dictionary = (_read("enemy_kills", {}) as Dictionary).duplicate()
	all[id] = int(all.get(id, 0)) + 1
	_load().set_value(SECTION, "kills", kills() + 1)
	return _change("enemy_kills", all)


## Unlocks not shown yet (see _fresh); empties the list.
static func take_fresh() -> Array[String]:
	var list: Array[String] = _fresh.duplicate()
	_fresh.clear()
	return list


## The run showed these itself (banner): the shop does not show them again.
static func shown(ids: Array[String]) -> void:
	for id: String in ids:
		_fresh.erase(id)


## The best value of `key` ever reached (see "best" above).
static func best(key: String) -> int:
	return int((_read("best", {}) as Dictionary).get(key, 0))


## Remembers `value` if it beats the best of `key`.
static func note_best(key: String, value: int) -> Array[String]:
	if value <= best(key):
		return []
	var all: Dictionary = (_read("best", {}) as Dictionary).duplicate()
	all[key] = value
	return _change("best", all)


static func discovered() -> Array:
	return _read("discovered", [])


static func is_discovered(id: String) -> bool:
	return discovered().has(id)


static func kills() -> int:
	return int(_read("kills", 0))


static func wins() -> int:
	return int(_read("wins", 0))


static func beaten_bosses() -> Array:
	return _read("bosses", [])


## An item was picked up.
static func discover(id: String) -> Array[String]:
	if is_discovered(id) or Content.item(id).is_empty():
		return []
	var list: Array = discovered().duplicate()
	list.append(id)
	return _change("discovered", list)


## Enemies beaten at least once (the lexicon shows them; the others are silhouettes).
static func met_enemies() -> Array:
	return _read("enemies", [])


static func has_met(id: String) -> bool:
	return met_enemies().has(id)


## Enemy `id` was beaten (first time: it goes into the lexicon).
static func meet_enemy(id: String) -> Array[String]:
	if has_met(id) or Content.enemy(id).is_empty():
		return []
	var list: Array = met_enemies().duplicate()
	list.append(id)
	return _change("enemies", list)


static func add_kills(amount: int) -> Array[String]:
	if amount <= 0:
		return []
	return _change("kills", kills() + amount)


static func beat_boss(id: String) -> Array[String]:
	if beaten_bosses().has(id):
		return []
	var list: Array = beaten_bosses().duplicate()
	list.append(id)
	return _change("bosses", list)


## A won run, `seconds` long (for fast_win).
static func add_win(seconds: float = 0.0) -> Array[String]:
	var fastest: float = float(_read("fastest_win", 0.0))
	if seconds > 0.0 and (fastest <= 0.0 or seconds < fastest):
		_load().set_value(SECTION, "fastest_win", seconds)
	return _change("wins", wins() + 1)


## Achievements reached (ids of data/achievements.json), for all save slots.
static func achievements() -> Array:
	return _read("achievements", [])


static func has_achievement(id: String) -> bool:
	return achievements().has(id)


## Every achievement whose "unlock" is met now but was not reached yet becomes reached (saved,
## and remembered for take_new_achievements). Returns their ids. Also for progress from before
## the achievements existed (the window calls it).
## One achievement can bring the next (achievements: count), so it checks again until nothing
## changes. Item and hero achievements (Content.achievements "item"/"hero") are not remembered
## for the window: their unlock shows already ("Neu freigeschaltet").
static func check_achievements() -> Array[String]:
	var reached: Array[String] = []
	var all: Dictionary = Content.achievements()
	var changed: bool = true
	while changed:
		changed = false
		for id: String in all:
			var data: Dictionary = all[id]
			var unlock: Dictionary = data.get("unlock", {})
			if unlock.is_empty() or has_achievement(id) or not meets(unlock):
				continue
			var list: Array = achievements().duplicate()
			list.append(id)
			_load().set_value(SECTION, "achievements", list)
			reached.append(id)
			changed = true
			if not data.has("item") and not data.has("hero"):
				_fresh_achievements.append(id)
	if not reached.is_empty():
		_load().save(PATH)
	return reached


## Achievements reached since the last call (to show them once); empties the list.
static func take_new_achievements() -> Array[String]:
	var list: Array[String] = _fresh_achievements.duplicate()
	_fresh_achievements.clear()
	return list


## How far achievement `id` is: [done, needed] for counting conditions, [] for others.
static func achievement_progress(id: String) -> Array[int]:
	var unlock: Dictionary = Content.achievement(id).get("unlock", {})
	var needed: int = int(unlock.get("count", 1))
	var done: int = -1
	match String(unlock.get("type", "")):
		"wins": done = wins()
		"kills": done = kills()
		"discovered": done = discovered().size()
		"best": done = best(String(unlock.get("key", "")))
		"kill": done = enemy_kills(String(unlock.get("id", "")))
		"count": done = count(String(unlock.get("key", "")))
		"met": done = met_enemies().size()
		"achievements": done = achievements().size()
		"all_achievements":
			needed = Content.achievements().size() - 1
			done = achievements().filter(func(other: Variant) -> bool: return String(other) != id).size()
		"dungeon_enemies":
			var hunt: Array[int] = dungeon_hunt(String(unlock.get("id", "")))
			done = hunt[0]
			needed = hunt[1]
	if done < 0 or needed <= 1:
		return []
	return [mini(done, needed), needed]


## Achievement `id` reached: remembered and saved; its reward items open (they wait in take_fresh
## for the shop). true if it is new (then the game shows it).
static func unlock_achievement(id: String) -> bool:
	if has_achievement(id) or Content.achievement(id).is_empty():
		return false
	var list: Array = achievements().duplicate()
	list.append(id)
	_change("achievements", list)
	return true


## Sets a value, saves, and returns the items that were locked before and are open now.
static func _change(key: String, value: Variant) -> Array[String]:
	var locked_before: Array[String] = []
	for id: String in Content.items():
		if not is_unlocked(id):
			locked_before.append(id)
	var characters_before: Array[String] = []
	for id: String in Content.characters():
		if not meets(Content.character(id).get("unlock", {})):
			characters_before.append(id)
	_load().set_value(SECTION, key, value)
	_load().save(PATH)
	check_achievements()
	var opened: Array[String] = []
	for id: String in locked_before:
		if is_unlocked(id):
			opened.append(id)
	for id: String in characters_before:
		if meets(Content.character(id).get("unlock", {})):
			opened.append(id)
	for id: String in opened:
		if not _fresh.has(id):
			_fresh.append(id)
	return opened


static func _read(key: String, default: Variant) -> Variant:
	return _load().get_value(SECTION, key, default)


static func _load() -> ConfigFile:
	if _config == null:
		_config = ConfigFile.new()
		_config.load(PATH)
	return _config


## Forgets the loaded file; the next call reads it again (tests).
static func reload() -> void:
	_config = null
	_fresh.clear()
	_fresh_achievements.clear()
