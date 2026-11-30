extends "res://assets/_reference/_lib/base_test.gd"
## Achievements (data/achievements.json): the data is complete; an achievement with an "unlock"
## opens by itself once its condition is met (Progress), only once; the run shows it
## (RunState.achievement_reached, achievements_run); every achievement unlocks something, the
## harder the better (relic tier fits its tier); every item/hero unlock is an achievement too;
## the achievements page (AchievementsWindow) shows every achievement by group with its reward.

const KNOWN_TYPES: Array[String] = ["boss", "wins", "kills", "discovered", "best", "fast_win", "kill", "count",
		"met", "dungeon_enemies", "achievements", "all_achievements"]

var progress: Script
var content: Script


func run() -> void:
	progress = script("res://scripts/systems/progress.gd")
	content = script("res://scripts/core/content.gd")
	_data()
	_rewards()
	_opening()
	_in_run()
	_chain()
	await _window()


func _data() -> void:
	var file: Dictionary = content.call("get_file", "achievements")
	var groups: Dictionary = file.get("groups", {})
	var all: Dictionary = content.call("achievements")
	check(all.size() >= 30, "many achievements (%d)" % all.size())
	var counts: Array = progress.get("COUNT_KEYS")
	for id: String in all:
		var data: Dictionary = all[id]
		check(not String(data.get("name", "")).is_empty() and not String(data.get("desc", "")).is_empty(), "%s: name and text" % id)
		check(ResourceLoader.exists(String(data.get("icon", ""))), "%s: picture" % id)
		check(groups.has(String(data.get("group", ""))), "%s: known group" % id)
		check(int(data.get("tier", 0)) >= 1 and int(data.get("tier", 0)) <= 5, "%s: tier 1-5" % id)
		var unlock: Dictionary = data.get("unlock", {})
		if unlock.is_empty():
			continue
		check(KNOWN_TYPES.has(String(unlock.get("type", ""))), "%s: known condition" % id)
		if String(unlock.get("type", "")) == "count":
			check(counts.has(String(unlock.get("key", ""))), "%s: counted key" % id)
		if String(unlock.get("type", "")) == "boss":
			check(not (content.call("enemy", String(unlock.get("id", ""))) as Dictionary).is_empty(), "%s: a real boss" % id)
		if String(unlock.get("type", "")) == "dungeon_enemies" and unlock.has("id"):
			check(not (content.call("dungeon", String(unlock.get("id", ""))) as Dictionary).is_empty() and (content.call("dungeons") as Dictionary).has(String(unlock.get("id", ""))), "%s: a real dungeon" % id)


## Every achievement unlocks something; a reward item's relic tier fits the achievement's tier
## (item_achievements tier_by_relic); every item and hero with an unlock is an achievement.
func _rewards() -> void:
	var all: Dictionary = content.call("achievements")
	var by_relic: Array = (content.call("get_file", "achievements").get("item_achievements", {}) as Dictionary).get("tier_by_relic", [])
	var relics: Dictionary = content.call("get_file", "relics").get("items", {})
	var rewarded: Array[String] = []
	for id: String in all:
		var rewards: Array = content.call("achievement_rewards", id)
		check(not rewards.is_empty(), "%s: unlocks something" % id)
		var tier: int = int((all[id] as Dictionary).get("tier", 1))
		for reward: Variant in rewards:
			if (content.call("item", String(reward)) as Dictionary).is_empty():
				continue
			rewarded.append(String(reward))
			check_eq(int(by_relic[int(relics.get(String(reward), 0))]), tier, "%s: reward %s fits the tier" % [id, reward])
	var items: Dictionary = content.call("items")
	for item_id: String in items:
		var unlock: Dictionary = (items[item_id] as Dictionary).get("unlock", {})
		if unlock.is_empty():
			continue
		check(rewarded.has(item_id), "item %s: its unlock is an achievement" % item_id)
		if String(unlock.get("type", "")) == "achievement":
			check(all.has(String(unlock.get("id", ""))) and not (all[String(unlock.get("id", ""))] as Dictionary).has("item"), "item %s: a real achievement" % item_id)
	for hero: String in content.call("characters"):
		if (content.call("character", hero) as Dictionary).has("unlock"):
			check(all.has("hero_" + hero), "hero %s: its unlock is an achievement" % hero)


## Reaching an achievement opens its reward item at once; achievements count for "achievements"
## achievements; beating every enemy of a dungeon reaches its hunt.
func _chain() -> void:
	progress.call("take_new_achievements")
	check(not progress.call("is_unlocked", "drachenleder"), "Drachenleder locked before Bossjäger")
	var opened: Array = progress.call("add_count", "boss_kills", 10)
	check(progress.call("has_achievement", "boss_kills_10"), "10 bosses: Bossjäger")
	check(opened.has("drachenleder"), "and its reward opens with it")
	check(progress.call("has_achievement", "boss_first"), "Erster Boss on the way")
	var fresh: Array = progress.call("take_new_achievements")
	check(fresh.has("boss_kills_10"), "the window will show it")
	var hunt: Array = progress.call("dungeon_hunt", "glut")
	check(hunt[1] > 0 and hunt[0] < hunt[1], "the hunt in the Glut is open")
	for enemy: String in content.call("dungeon_enemies", "glut"):
		progress.call("meet_enemy", enemy)
	check(progress.call("has_achievement", "hunt_glut"), "every enemy of the Glut: Glutjäger")
	check(not progress.call("has_achievement", "hunt_all"), "not yet every dungeon")
	# Item achievements come with the item, but not as a second window.
	progress.call("add_enemy_kill", "rat")
	for i in 149:
		progress.call("add_enemy_kill", "rat")
	check(progress.call("has_achievement", "item_brotkanone"), "the Brotkanone unlock is an achievement")
	check(not (progress.call("take_new_achievements") as Array).has("item_brotkanone"), "shown as an unlock, not twice")
	var reached: int = (progress.call("achievements") as Array).size()
	check(reached >= 10 == progress.call("has_achievement", "achievements_10"), "Erste Pokale with 10 achievements")


func _opening() -> void:
	check(not progress.call("has_achievement", "floors_10"), "not reached at first")
	progress.call("add_count", "floors", 9)
	check(not progress.call("has_achievement", "floors_10"), "9 floors: not yet")
	check_eq(progress.call("achievement_progress", "floors_10"), [9, 10], "progress 9 / 10")
	progress.call("take_new_achievements")
	progress.call("add_count", "floors", 1)
	check(progress.call("has_achievement", "floors_10"), "10 floors: reached by itself")
	check_eq(progress.call("take_new_achievements"), ["floors_10"], "shown once")
	check((progress.call("take_new_achievements") as Array).is_empty(), "and not again")
	progress.call("add_count", "floors", 1)
	check((progress.call("take_new_achievements") as Array).is_empty(), "no second time for the same one")
	check_eq(progress.call("achievement_progress", "boss_lich"), [], "a boss has no counter")
	progress.call("reload")
	check(progress.call("has_achievement", "floors_10"), "saved")


func _in_run() -> void:
	var run_state: Object = script("res://scripts/systems/run_state.gd").new(3)
	var heard: Array[String] = []
	run_state.connect("achievement_reached", func(id: String) -> void: heard.append(id))
	run_state.call("count", "chests", 50)
	check(heard.has("chests_50"), "the run hears the achievement")
	check((run_state.get("achievements_run") as Array).has("chests_50"), "the end screen can list it")


func _window() -> void:
	var window: Control = script("res://scenes/ui/menus/achievements_window.gd").new()
	root.add_child(window)
	await process_frame
	window.call("open")
	await process_frame
	check(window.visible, "the page opens")
	check(window.find_child("Achievement_floors_10", true, false) != null, "it lists the trophies")
	check(window.find_child("Achievement_boss_dragon", true, false) != null, "also the ones not reached")
	check(window.find_child("Achievement_item_brotkanone", true, false) != null, "and the item unlocks")
	var total: int = (content.call("achievements") as Dictionary).size()
	var reached: int = (progress.call("achievements") as Array).size()
	check_eq(String((window.find_child("Total", true, false) as Label).text), "%d / %d" % [reached, total], "count of reached ones")
	for group: String in content.call("achievement_groups"):
		check(window.find_child("Group_" + group, true, false) != null, "group %s in the sidebar" % group)
	window.call("_show_group", "bosse")
	await process_frame
	check(window.find_child("Achievement_boss_dragon", true, false) != null, "Bosse: the dragon")
	check(window.find_child("Achievement_floors_10", true, false) == null, "Bosse: no floors")
	window.call("_set_filter", 2)
	await process_frame
	check(window.find_child("Achievement_boss_dragon", true, false) == null, "Erreicht: the dragon is not there")
	check(window.find_child("Achievement_boss_kills_10", true, false) != null, "Erreicht: Bossjäger is")
	window.call("close")
	check(not window.visible, "closes")
	window.queue_free()
	await process_frame
