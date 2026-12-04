extends "res://assets/_reference/_lib/base_test.gd"
## Admin menu, page "Bosse" (AdminBossPage): a slot with a picture for every boss; every boss has
## a home (dungeon, floor, boss room or end hall); a click travels there and the player stands
## in the room with exactly that boss; [Nächster] / [Letzter] / [Selber] step through the list.

var game: Node


func run() -> void:
	var page_script: Script = script("res://scenes/ui/menus/admin_boss_page.gd")
	var ids: Array = page_script.call("boss_ids")
	check(ids.size() >= 10, "many bosses (%d)" % ids.size())
	var content: Script = script("res://scripts/core/content.gd")
	var end_home: String = ""
	var room_home: String = ""
	for id: String in ids:
		check(content.call("enemy_icon", id) != null, "boss %s has a picture" % id)
		var home: Dictionary = page_script.call("home_of", id)
		if home.is_empty():
			continue
		if String(home["place"]) == "end" and end_home.is_empty():
			end_home = id
		if String(home["place"]) == "room" and room_home.is_empty():
			room_home = id
	check(not end_home.is_empty() and not room_home.is_empty(), "end bosses and floor bosses have homes")

	game = root.get_node("Game")
	content.set("active_dungeon", "")
	game.set("run", script("res://scripts/systems/run_state.gd").new(9))
	var scene: Node = (load("res://scenes/run/run.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	await physics_frame
	await physics_frame
	var menu: Node = scene.get("admin_menu")
	menu.call("open")
	var page: Node = menu.get("_boss_page")
	check(page != null, "the admin menu has the page Bosse")
	var slots: Array[Node] = (page.find_child("Slots", true, false) as Node).find_children("Boss_*", "Button", true, false)
	check_eq(slots.size(), ids.size(), "one slot per boss")
	# Grouped by dungeon: every dungeon's end boss is in its group under "ENDBOSS", in a gold frame.
	var groups: Array = page_script.call("groups_of_bosses")
	var grouped: int = 0
	for group: Dictionary in groups:
		grouped += (group["end"] as Array).size() + (group["rooms"] as Array).size()
		var dungeon_id: String = String(group["dungeon"])
		if not dungeon_id.is_empty() and not String(content.call("end_boss", dungeon_id)).is_empty():
			check_eq(group["end"], [content.call("end_boss", dungeon_id)], "%s: its end boss in its group" % dungeon_id)
	check_eq(grouped, ids.size(), "every boss in exactly one group")
	var end_slot: Button = page.find_child("Boss_" + end_home, true, false) as Button
	check(end_slot != null and end_slot.has_theme_stylebox_override("normal"), "the end boss slot has a gold frame")
	# A floor boss: travel, its boss room, exactly that boss.
	page.call("fight", room_home)
	check(not paused, "the menu closes for the travel")
	await _check_fight(room_home, false)
	# The end boss of a dungeon: its end hall.
	page = current_scene.get("admin_menu").get("_boss_page")
	page.call("fight", end_home)
	await _check_fight(end_home, true)
	# Next / previous / same step through the list.
	page = current_scene.get("admin_menu").get("_boss_page")
	var at: int = ids.find(end_home)
	check_eq(page.call("step", 1), ids[(at + 1) % ids.size()], "Nächster: the next boss")
	check_eq(page.call("step", -1), ids[posmod(at - 1, ids.size())], "Letzter: the one before")
	check_eq(page.call("step", 0), end_home, "Selber: the same again")


func _check_fight(id: String, end_hall: bool) -> void:
	# By id: the old scene is freed while we wait (a lambda must not hold it).
	var old_id: int = current_scene.get_instance_id() if current_scene else 0
	await wait_until(func() -> bool: return current_scene != null and current_scene.get_instance_id() != old_id and current_scene.is_node_ready(), 3.0)
	var dungeon: Node = current_scene.get_node("%Dungeon")
	var home: Dictionary = script("res://scenes/ui/menus/admin_boss_page.gd").call("home_of", id)
	check_eq(String(script("res://scripts/core/content.gd").call("dungeon_id")), String(home["dungeon"]), "%s: in its dungeon" % id)
	if end_hall:
		check(await wait_until(func() -> bool: return dungeon.call("in_end_hall"), 2.0), "%s: in the end hall" % id)
		check_eq(String(dungeon.get("end_boss_id")), id, "%s: the end boss of this hall" % id)
	else:
		var boss_cell: Vector2i = (dungeon.get("layout") as Object).call("cell_of", "boss")
		check(await wait_until(func() -> bool: return dungeon.get("current_cell") == boss_cell, 2.0), "%s: in the boss room" % id)
		var boss: Node = dungeon.get("boss")
		check(boss != null and String(boss.get("id")) == id, "%s: fights exactly this boss" % id)
