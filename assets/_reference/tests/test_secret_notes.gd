extends "res://assets/_reference/_lib/base_test.gd"
## Egon's secret in the notes (SecretNotes, data/notes.json): every dungeon has its notes, they are
## found in order and kept, Egon has an excuse once a dungeon's notes are complete, the shop shows
## them (missing ones as "?") and the window fits on the screen in every language.

var meta: Script
var notes: Script


func run() -> void:
	meta = script("res://scripts/systems/meta_state.gd")
	notes = script("res://scripts/systems/secret_notes.gd")
	meta.call("start_new")
	_data()
	_finding()
	await _window()


func _data() -> void:
	var content: Script = script("res://scripts/core/content.gd")
	var rules: Dictionary = notes.call("rules")
	var ids: Dictionary = {}
	for note: Dictionary in notes.call("all"):
		check(not ids.has(note["id"]), "every note has its own id: %s" % note["id"])
		ids[note["id"]] = true
		check((content.call("dungeons") as Dictionary).has(note["dungeon"]), "%s lies in a real dungeon" % note["id"])
		check((rules["papers"] as Dictionary).has(note["by"]), "%s has its paper" % note["id"])
	for dungeon: String in content.call("dungeons"):
		check_eq((notes.call("of_dungeon", dungeon) as Array).size(), 2, "two notes in %s" % dungeon)
		check((rules["egon"] as Dictionary).has(dungeon), "Egon has an excuse for %s" % dungeon)


func _finding() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var hits: int = 0
	for i in 200:
		hits += 0 if String(notes.call("roll", "glut", 0, rng)).is_empty() else 1
	check_eq(hits, 0, "none during the tutorial")
	meta.call("finish_tutorial")
	for i in 200:
		hits += 0 if String(notes.call("roll", "glut", 0, rng)).is_empty() else 1
	check(hits > 40 and hits < 120, "sometimes one lies there: %d of 200" % hits)
	for i in 50:
		check_eq(notes.call("roll", "glut", 1, rng), "", "one per run is enough")
	check_eq(notes.call("next_id", "glut"), "glut_1", "the first one comes first")
	check(notes.call("find", "glut_1"), "found")
	check(not notes.call("find", "glut_1"), "only once")
	check(not notes.call("find", "nonsense"), "unknown ones do not count")
	check_eq(notes.call("next_id", "glut"), "glut_2", "then the second one")
	check_eq(notes.call("excuse_due"), "", "Egon says nothing yet")
	notes.call("find", "glut_2")
	check_eq(notes.call("next_id", "glut"), "", "no more here")
	check_eq(notes.call("excuse_due"), "glut", "now he needs an excuse")


func _window() -> void:
	meta.call("finish_guide")
	# The quest of the day comes first, the excuse at the next visit.
	var shop: Node = await _shop()
	check_eq(notes.call("excuse_due"), "glut", "news about a quest come first")
	shop.free()
	shop = await _shop()
	check_eq(notes.call("excuse_due"), "", "then he makes his excuse, once")
	var button: Button = shop.get("_notes_button")
	check(button.visible and (button.get_node("Badge") as Label).visible, "the button is there, with a !")
	button.pressed.emit()
	await process_frame
	var window: Control = shop.call("get_notes_window")
	check(window.visible and not (button.get_node("Badge") as Label).visible, "it opens the notes, the ! is gone")
	check_eq(window.find_children("Text", "Label", true, false).size(), 2, "both notes can be read")
	notes.call("find", "moor_1")
	window.call("open")
	await process_frame
	check_eq(window.find_children("Text", "Label", true, false).size(), 1, "one of the moor, the other is a ?")
	for note: Dictionary in notes.call("all"):
		notes.call("find", note["id"])
	var width: int = ProjectSettings.get_setting("display/window/size/viewport_width")
	var height: int = ProjectSettings.get_setting("display/window/size/viewport_height")
	var before: String = TranslationServer.get_locale()
	for language: String in ["de", "en", "es", "fr", "pt", "ru", "ja", "zh", "fa"]:
		TranslationServer.set_locale(language)
		for dungeon: String in notes.call("dungeons"):
			window.call("_show_dungeon", dungeon)
			await process_frame
			window.reset_size()
			await process_frame
			check(window.size.x <= width and window.size.y <= height, "%s %s fits: %s" % [language, dungeon, window.size])
	TranslationServer.set_locale(before)
	shop.queue_free()
	await process_frame


func _shop() -> Node:
	var shop: Node = (load("res://scenes/shop/shop.tscn") as PackedScene).instantiate()
	root.add_child(shop)
	await process_frame
	await process_frame
	return shop
