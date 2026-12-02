extends "res://assets/_reference/_lib/base_test.gd"
## Egon's dungeon board shows only open dungeons, with their enemies (beaten ones by name, the
## others as silhouettes); the lexicon has a tab "Gegner": every enemy grouped by dungeon, known
## after the first kill (Progress.meet_enemy) with life, damage, loot and where it lives.

var meta: Script
var content: Script
var progress: Script


func run() -> void:
	meta = script("res://scripts/systems/meta_state.gd")
	content = script("res://scripts/core/content.gd")
	progress = script("res://scripts/systems/progress.gd")
	meta.call("start_new")
	_data()
	await _board()
	await _lexicon()


func _data() -> void:
	var glut: Array = content.call("dungeon_enemies", "glut")
	check(glut.has("rat") and glut.has("rat_king"), "the first dungeon has rats and the rat king")
	check(glut.has(String(content.call("end_boss", "glut"))), "and its end boss")
	check_eq(glut.size(), glut.filter(func(id: String) -> bool: return glut.count(id) == 1).size(), "each enemy once")
	check(content.call("enemy_icon", "rat") is Texture2D, "an enemy has a picture for menus")
	check(not progress.call("has_met", "rat"), "nothing beaten yet")
	check_eq(progress.call("meet_enemy", "nobody"), [], "unknown enemies are not noted")
	# Life in a dungeon = hp x floor hp_mult x dungeon hp_mult, lowest to highest floor.
	var bat_hp: float = float(content.call("enemy", "bat").get("hp", 0))
	var bat_glut: Vector2 = content.call("enemy_hp_range", "bat", "glut")
	var deepest: float = 0.0
	for index: int in (content.call("floors", "glut") as Array).size():
		var floor_info: Dictionary = content.call("floor_data", index, "glut")
		var has_bat: bool = false
		for entry: Variant in floor_info.get("enemies", []):
			has_bat = has_bat or String(entry[0] if entry is Array else entry) == "bat"
		if has_bat:
			deepest = maxf(deepest, bat_hp * float(floor_info.get("hp_mult", 1.0)))
	check(bat_glut.x >= bat_hp and bat_glut.y > bat_glut.x, "bats: more life on deeper floors")
	check(is_equal_approx(bat_glut.y, deepest), "the highest = the deepest floor with bats")
	check_eq(content.call("enemy_hp_range", "bat", "wiese"), Vector2.ZERO, "no bats in the meadow")
	var wasp: Vector2 = content.call("enemy_hp_range", "meadow_wasp", "wiese")
	var wiese_mult: float = float(content.call("dungeon", "wiese").get("hp_mult", 1.0))
	check(wasp.x >= float(content.call("enemy", "meadow_wasp").get("hp", 0)) * wiese_mult - 0.01, "the meadow's own factor counts")
	var boss: String = String(content.call("end_boss", "glut"))
	check(content.call("enemy_hp_range", boss, "glut") != Vector2.ZERO, "the end boss has a life on the last floor")


func _board() -> void:
	var board: Control = script("res://scenes/shop/dungeon_board.gd").new()
	root.add_child(board)
	await process_frame
	board.call("open")
	await process_frame
	check(board.find_child("Dungeon_glut", true, false) != null, "the open dungeon is on the board")
	check(board.find_child("Dungeon_moor", true, false) == null, "a locked one is not")
	check_eq(board.call("get_selected"), "glut", "the open one is chosen")
	var rat: TextureButton = board.find_child("Enemy_rat", true, false)
	check(rat != null and rat.tooltip_text == "???", "its enemies: a silhouette before the first kill")
	progress.call("meet_enemy", "rat")
	board.call("open")
	await process_frame
	rat = board.find_child("Enemy_rat", true, false)
	check(rat != null and rat.tooltip_text == "Ratte", "after it: the rat by name")
	rat.pressed.emit()
	await process_frame
	var book: Control = board.call("get_lexicon")
	check(book != null and book.visible, "a click on an enemy opens the lexicon")
	check_eq((book.get_node("%DetailName") as Label).text, "Ratte", "at that enemy")
	(board.find_child("Enemy_rat_king", true, false) as TextureButton).pressed.emit()
	await process_frame
	check_eq((book.get_node("%DetailName") as Label).text, "???", "an unknown one: ???")
	board.hide()
	check(not book.visible, "closing the board closes the lexicon")
	book.queue_free()
	meta.call("write_value", "quests_done", ["glutrubin"])
	board.call("open")
	await process_frame
	check(board.find_child("Dungeon_moor", true, false) != null, "Egon's quest opens the next dungeon on the board")
	# The board keeps its size, whatever dungeon is chosen and with Egon's warning.
	var sizes: Array[Vector2] = [board.size]
	(board.find_child("Dungeon_glut", true, false) as Button).pressed.emit()
	await process_frame
	sizes.append(board.size)
	board.call("show_warning", "Ein sehr langer Warnhinweis von Egon, der über mehrere Zeilen geht und das Brett trotzdem nicht größer machen darf, egal wie viel er redet.")
	await process_frame
	sizes.append(board.size)
	for size: Vector2 in sizes:
		check_eq(size, board.get("SIZE"), "the board always has the same size")
	board.queue_free()
	await process_frame


func _lexicon() -> void:
	var window: Control = (load("res://scenes/ui/menus/lexicon_window.tscn") as PackedScene).instantiate()
	root.add_child(window)
	await process_frame
	window.call("open")
	window.call("show_tab", 1)
	await process_frame
	check(window.find_child("Enemy_rat", true, false) != null, "the Gegner tab lists the rat")
	check(window.find_child("Enemy_rat_king", true, false) != null, "and the bosses")
	window.call("_show_enemy", "rat")
	check_eq((window.get_node("%DetailName") as Label).text, "Ratte", "a beaten enemy: its name")
	check((window.get_node("%DetailDesc") as Label).text.contains("Leben"), "its life and damage")
	check((window.get_node("%DetailDesc") as Label).text.contains("Leben in Dungeon der Glut: "), "its life in each dungeon where it lives")
	check((window.get_node("%DetailExtra") as Label).text.contains("Dungeon der Glut"), "where it lives")
	window.call("_show_enemy", "rat_king")
	check_eq((window.get_node("%DetailName") as Label).text, "???", "not beaten yet: ???")
	check((window.get_node("%Count") as Label).text.begins_with("Besiegt: 1 /"), "the count of beaten enemies")
	# Even the enemy in the most dungeons (a line each) fits on the screen.
	var screen_height: int = int(ProjectSettings.get_setting("display/window/size/viewport_height"))
	var tallest: float = 0.0
	for id: String in content.call("enemies").keys():
		progress.call("meet_enemy", id)
		window.call("_show_enemy", id)
		await process_frame
		tallest = maxf(tallest, (window as Control).get_combined_minimum_size().y)
	check(tallest <= screen_height, "the lexicon fits on the screen with every enemy (%d <= %d)" % [tallest, screen_height])
	window.call("show_tab", 0)
	await process_frame
	check((window.get_node("%Count") as Label).text.begins_with("Entdeckt:"), "the Items tab as before")
	window.queue_free()
	await process_frame
