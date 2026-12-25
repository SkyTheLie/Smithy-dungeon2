class_name Content
extends RefCounted
## Reads the JSON files in res://data/ (items, synergies, enemies, floors, player) once and keeps
## them. Every number and list of the game comes from there (see docs/CONTENT.md).
## Texts (name, desc) stay German here; they are translated where they are shown
## (Language.translate).

const DIR: String = "res://data/"

## File name -> parsed JSON. A cache of read-only data, not game state.
static var _cache: Dictionary = {}


static func get_file(file: String) -> Dictionary:
	if not _cache.has(file):
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIR + file + ".json"))
		if not data is Dictionary:
			push_error("Content: %s%s.json is missing or not valid JSON." % [DIR, file])
			data = {}
		_cache[file] = data
	return _cache[file]


static func reload() -> void:
	_cache.clear()


static func items() -> Dictionary:
	return get_file("items").get("items", {})


static func item(id: String) -> Dictionary:
	return items().get(id, {})


## Items with "admin_only": true (AK-47) come only from the admin menu: no room, shop or lexicon.
static func is_admin_only(id: String) -> bool:
	return bool(item(id).get("admin_only", false))


static func synergies() -> Dictionary:
	return get_file("synergies").get("synergies", {})


static func enemies() -> Dictionary:
	return get_file("enemies").get("enemies", {})


static func enemy(id: String) -> Dictionary:
	return enemies().get(id, {})


## Id of the endless dungeon (data/endless.json, EndlessDepth): not in dungeons().
const ENDLESS: String = "tiefe"
## The dungeon of the run (data/dungeons.json id); Game.start_new_run sets it. "" = the first.
static var active_dungeon: String = ""


## The dungeon in use: `id`, else active_dungeon, else the first of dungeons.json.
static func dungeon_id(id: String = "") -> String:
	if id.is_empty():
		id = active_dungeon
	if not dungeons().has(id) and id != ENDLESS:
		id = String(dungeons().keys().front()) if not dungeons().is_empty() else ""
	return id


static func dungeon(id: String = "") -> Dictionary:
	id = dungeon_id(id)
	return get_file("endless").get("dungeon", {}) if id == ENDLESS else dungeons().get(id, {})


## The floors of a dungeon (dungeons.json "floors" = a list name in floors.json, default "floors").
static func floors(id: String = "") -> Array:
	return get_file("floors").get(String(dungeon(id).get("floors", "floors")), [])


## Floor `index` of a dungeon with the values of its theme (name, textures, music, enemies,
## bosses); values of the floor itself win. The dungeon's numbers (dungeons.json) are worked in:
## hp_mult = floor x dungeon, damage_mult = enemy damage (floor x dungeon), exp_mult and shop_mult (dungeon, the shop also floors.json shop
## floor_step dearer per floor). A new Dictionary each call (called once per floor).
static func floor_data(index: int, id: String = "") -> Dictionary:
	var list: Array = floors(id)
	if list.is_empty():
		return {}
	index = clampi(index, 0, list.size() - 1)
	var floor_entry: Dictionary = list[index]
	var result: Dictionary = (get_file("floors").get("themes", {}) as Dictionary).get(String(floor_entry.get("theme", "")), {}).duplicate()
	result.merge(floor_entry, true)
	if bool(result.get("night", false)):
		_make_night(result)
	var info: Dictionary = dungeon(id)
	result["hp_mult"] = float(result.get("hp_mult", 1.0)) * float(info.get("hp_mult", 1.0))
	result["exp_mult"] = float(info.get("exp_mult", 1.0))
	result["damage_mult"] = float(result.get("damage_mult", 1.0)) * float(info.get("damage_mult", 1.0))
	var step: float = float((floors_extra("shop") as Dictionary).get("floor_step", 0.0))
	result["shop_mult"] = float(info.get("shop_mult", 1.0)) * (1.0 + step * index)
	return result


## A night floor (floor "night": true, rules in floors.json "night"): darker, tinted light, its own
## air (fireflies) and the theme's "night_enemies" instead of its enemies.
static func _make_night(result: Dictionary) -> void:
	var night: Dictionary = floors_extra("night")
	var light: Array = result.get("light", [1.0, 0.75, 0.5])
	var tint: Array = night.get("tint", [1.0, 1.0, 1.0])
	var mult: float = float(night.get("light_mult", 1.0))
	result["light"] = [float(light[0]) * float(tint[0]) * mult, float(light[1]) * float(tint[1]) * mult, float(light[2]) * float(tint[2]) * mult]
	if night.has("air"):
		result["air"] = night["air"]
	if night.has("sky"):
		result["sky"] = night["sky"]
	if result.has("night_enemies"):
		result["enemies"] = result["night_enemies"]


static func floors_extra(key: String) -> Variant:
	return get_file("floors").get(key, {})


## Playable characters in their order (data/characters.json).
static func characters() -> Dictionary:
	return get_file("characters").get("characters", {})


static func character(id: String) -> Dictionary:
	return characters().get(id, {})


static func player() -> Dictionary:
	return get_file("player")


## Loot that goes into the bag (data/loot.json "materials").
static func materials() -> Dictionary:
	return get_file("loot").get("materials", {})


static func material(id: String) -> Dictionary:
	return materials().get(id, {})


## Every enemy of dungeon `id` (floors.json: its floors' enemies, first-room enemies and
## bosses, then the end boss), each once, in the order they come.
static func dungeon_enemies(id: String) -> Array[String]:
	var list: Array[String] = []
	for index in floors(id).size():
		var data: Dictionary = floor_data(index, id)
		var ids: Array = []
		for entry: Variant in data.get("enemies", []):
			ids.append(entry[0] if entry is Array else entry)
		ids.append_array(data.get("first_room_enemies", []))
		ids.append_array(data.get("bosses", []))
		for enemy_id: Variant in ids:
			if not list.has(String(enemy_id)) and not enemy(String(enemy_id)).is_empty():
				list.append(String(enemy_id))
	var end_boss: String = String(dungeon(id).get("end_boss", ""))
	if not end_boss.is_empty() and not list.has(end_boss):
		list.append(end_boss)
	return list


## Life of enemy `enemy_id` in dungeon `where`: x = lowest, y = highest over the floors
## where it comes (enemies.json hp x floor_data hp_mult, as Enemy.setup counts it; leaders not
## counted). The end boss counts on the last floor. Vector2.ZERO when it does not come there.
static func enemy_hp_range(enemy_id: String, where: String) -> Vector2:
	var base: float = float(enemy(enemy_id).get("hp", 0))
	var lowest: float = INF
	var highest: float = 0.0
	var count: int = floors(where).size()
	for index in count:
		var data: Dictionary = floor_data(index, where)
		var ids: Array = []
		for entry: Variant in data.get("enemies", []):
			ids.append(entry[0] if entry is Array else entry)
		ids.append_array(data.get("first_room_enemies", []))
		ids.append_array(data.get("bosses", []))
		if index == count - 1:
			ids.append(end_boss(where))
		if not ids.has(enemy_id):
			continue
		var hp: float = base * float(data.get("hp_mult", 1.0))
		lowest = minf(lowest, hp)
		highest = maxf(highest, hp)
	return Vector2.ZERO if highest <= 0.0 else Vector2(lowest, highest)


## The picture of enemy `id` for menus: the first frame of its idle (or walk) sheet.
static func enemy_icon(id: String) -> Texture2D:
	var data: Dictionary = enemy(id)
	var base: String = String(data.get("sprite", ""))
	var path: String = base + ".png" if ResourceLoader.exists(base + ".png") else base + "_walk.png"
	if base.is_empty() or not ResourceLoader.exists(path):
		return null
	var sheet: Texture2D = load(path) as Texture2D
	var frame: Array = data.get("frame", [48, 48])
	var atlas := AtlasTexture.new()
	atlas.atlas = sheet
	atlas.region = Rect2(0, 0, mini(int(frame[0]), sheet.get_width()), mini(int(frame[-1]), sheet.get_height()))
	return atlas


## What enemy `id` can drop into the bag: a list of {id, chance, amount}.
static func enemy_loot(id: String) -> Array:
	return (get_file("loot").get("enemies", {}) as Dictionary).get(id, [])


## Dungeons on Egon's board (data/dungeons.json): id -> {name, region, desc, level}, in order.
static func dungeons() -> Dictionary:
	return get_file("dungeons").get("dungeons", {})


## Equipment that stays between runs (data/gear.json "gear"): id -> {name, desc, slot, icon, price, stats}.
static func gear() -> Dictionary:
	return get_file("gear").get("gear", {})


static func gear_item(id: String) -> Dictionary:
	return gear().get(id, {})


## The places on the hero (data/gear.json "slots"), in order: slot -> {name, hint, at}.
static func gear_slots() -> Dictionary:
	return get_file("gear").get("slots", {})


## Relics (data/relics.json): table_chance, tiers, items (item id -> tier).
static func relics() -> Dictionary:
	return get_file("relics")


## Potions (data/potions.json): unlock_deaths, slots, table_chance, potions (id -> {name, heal …}).
static func potions() -> Dictionary:
	return get_file("potions")


static func potion(id: String) -> Dictionary:
	return (potions().get("potions", {}) as Dictionary).get(id, {})


## Egon's shop rules (data/shop.json).
static func shop() -> Dictionary:
	return get_file("shop")


## Texts of the characters (data/story.json): `key` -> list of lines (or the barks dictionary).
static func story(key: String) -> Variant:
	return get_file("story").get(key, [])


## Values between runs (data/meta.json): "bag", "money_box", "ruby_quest".
static func meta(section: String) -> Dictionary:
	return get_file("meta").get(section, {})


## Every achievement: those of data/achievements.json, then one per item and hero with an
## "unlock" that is not an achievement reward ("item_<id>", "hero_<id>": condition = its unlock,
## reward = the thing itself, "item"/"hero" = its id). Each has name, desc, group, tier (1-5) and
## icon (the trophy of its tier, achievements.json tiers / group_icons). Built once.
static func achievements() -> Dictionary:
	if _cache.has("_achievements_all"):
		return _cache["_achievements_all"]
	var file: Dictionary = get_file("achievements")
	var all: Dictionary = {}
	for id: String in file.get("achievements", {}):
		all[id] = (file["achievements"][id] as Dictionary).duplicate()
	var rules: Dictionary = file.get("item_achievements", {})
	var by_relic: Array = rules.get("tier_by_relic", [1])
	var relics: Dictionary = get_file("relics").get("items", {})
	for id: String in items():
		var unlock: Dictionary = item(id).get("unlock", {})
		if unlock.is_empty() or String(unlock.get("type", "")) == "achievement":
			continue
		var relic: int = int(relics.get(id, 0))
		all["item_" + id] = {"name": item(id).get("name", id), "desc": item(id).get("desc", ""),
				"group": rules.get("group", ""), "tier": int(by_relic[clampi(relic, 0, by_relic.size() - 1)]),
				"unlock": unlock, "item": id}
	for id: String in characters():
		var unlock: Dictionary = character(id).get("unlock", {})
		if not unlock.is_empty():
			all["hero_" + id] = {"name": character(id).get("name", id), "desc": character(id).get("desc", ""),
					"group": rules.get("group", ""), "tier": int(by_relic[by_relic.size() - 1]), "unlock": unlock, "hero": id}
	for id: String in all:
		var data: Dictionary = all[id]
		if not data.has("icon"):
			data["icon"] = achievement_icon(String(data.get("group", "")), int(data.get("tier", 1)))
	_cache["_achievements_all"] = all
	return all


## The trophy of tier `tier` (achievements.json tiers; group_icons for some groups).
static func achievement_icon(group: String, tier: int) -> String:
	var list: Array = (get_file("achievements").get("group_icons", {}) as Dictionary).get(group, [])
	if tier >= 1 and tier <= list.size():
		return String(list[tier - 1])
	return String(achievement_tier(tier).get("icon", ""))


## Tier `tier` of the achievements (1-5): name, icon, color.
static func achievement_tier(tier: int) -> Dictionary:
	return (get_file("achievements").get("tiers", {}) as Dictionary).get(str(tier), {})


## Its colour (achievements.json tiers color).
static func achievement_color(tier: int) -> Color:
	var rgb: Array = achievement_tier(tier).get("color", [1, 1, 1])
	return Color(float(rgb[0]), float(rgb[1]), float(rgb[2]))


## The groups of the achievements in their order: id -> name.
static func achievement_groups() -> Dictionary:
	return get_file("achievements").get("groups", {})


## What achievement `id` unlocks: the items whose unlock is {type: achievement, id: `id`}, or for
## an item/hero achievement that item/hero (ids of items.json / characters.json).
static func achievement_rewards(id: String) -> Array[String]:
	var data: Dictionary = achievement(id)
	var list: Array[String] = []
	if data.has("item") or data.has("hero"):
		list.append(String(data.get("item", data.get("hero", ""))))
		return list
	for item_id: String in items():
		var unlock: Dictionary = item(item_id).get("unlock", {})
		if String(unlock.get("type", "")) == "achievement" and String(unlock.get("id", "")) == id:
			list.append(item_id)
	return list


static func achievement(id: String) -> Dictionary:
	return achievements().get(id, {})


## The end boss of a dungeon (dungeons.json "end_boss", waits in the Boss-Altar); "" = none.
static func end_boss(id: String = "") -> String:
	var boss: String = String(dungeon(id).get("end_boss", ""))
	return boss if not enemy(boss).is_empty() else ""


## Ids of all items in `pool`: "item" (item room) = every item that is not "secret": true;
## "secret" (secret rooms) = the secret ones;
## "shop", "boss" = the items that list it in "pools". Locked items are still in here
## (RunState.pick_item leaves them out). "admin_only" items (AK-47) are in no pool.
static func pool(pool_name: String) -> Array[String]:
	var ids: Array[String] = []
	for id: String in items():
		var data: Dictionary = items()[id]
		if is_admin_only(id):
			continue
		if pool_name == "item":
			if not bool(data.get("secret", false)):
				ids.append(id)
		elif pool_name == "secret":
			if bool(data.get("secret", false)):
				ids.append(id)
		elif (data.get("pools", []) as Array).has(pool_name):
			ids.append(id)
	return ids


## Picks one id from a list of [id, weight] pairs.
static func pick_weighted(table: Array, rng: RandomNumberGenerator) -> String:
	var total: float = 0.0
	for entry: Array in table:
		total += float(entry[1])
	var roll: float = rng.randf() * total
	for entry: Array in table:
		roll -= float(entry[1])
		if roll <= 0.0:
			return String(entry[0])
	return String(table.back()[0]) if not table.is_empty() else ""
