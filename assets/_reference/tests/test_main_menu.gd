extends "res://assets/_reference/_lib/base_test.gd"
## The title page ("Hier klicken") comes only once per program start: after the player got past
## it, the main menu (e.g. "Hauptmenü" from Egon's shop) starts right in the cave hall. There every
## menu button sits on its archery target, and a click shoots an arrow into it before the choice.

var menu_script: Script


func run() -> void:
	menu_script = script("res://scenes/ui/main_menu/main_menu.gd")
	menu_script.set("slot_chosen", true)
	# The language question would come first on a fresh user://.
	script("res://scripts/core/language.gd").call("set_current", "de")
	var first: Node = await _open()
	check((first.get_node("%TitlePage") as Control).visible, "first start: the title page")
	check(not (first.get_node("%MenuPage") as Control).visible, "the menu waits inside the cave")
	(first.get_node("Backdrop") as Node).call("skip")
	check((first.get_node("%MenuPage") as Control).visible, "in the cave: the menu")
	check(menu_script.get("title_seen"), "the title page was seen")
	first.queue_free()
	await process_frame
	var again: Node = await _open()
	check(not (again.get_node("%TitlePage") as Control).visible, "back in the main menu: no title page")
	check(not (again.get_node("%DoorHint") as Control).visible, "no \"Hier klicken\"")
	check((again.get_node("%MenuPage") as Control).visible, "right in the cave hall")
	# Every button (with "Weiter" shown) sits on the screen, on its own target, with its word.
	(again.get_node("%ContinueButton") as Control).show()
	await process_frame
	await process_frame
	var page: Control = again.get_node("%MenuPage")
	var names: Array[String] = ["%ContinueButton", "%NewGameButton", "%LexiconButton", "%AchievementsButton", "%SettingsButton", "%ExitButton"]
	var rects: Array[Rect2] = []
	for name in names:
		var button: Button = again.get_node(name)
		var word: Label = button.find_child("Word", true, false) as Label
		check(word != null and not word.text.is_empty(), "%s has its word on a sign below the target" % name)
		check(button.size.x > 10.0 and button.size.y > 20.0, "%s covers its target" % name)
		check(page.get_global_rect().encloses(button.get_global_rect()), "%s is on the screen" % name)
		for other in rects:
			check(not other.intersects(button.get_global_rect()), "%s does not cover another target" % name)
		rects.append(button.get_global_rect())
	# A click shoots an arrow into the target, then the choice happens (Lexikon opens).
	var backdrop: Node = again.get_node("Backdrop")
	var hits: Array[int] = [0]
	backdrop.connect("hit", func() -> void: hits[0] += 1)
	(again.get_node("%LexiconButton") as Button).pressed.emit()
	check(await wait_until(func() -> bool: return hits[0] == 1, 3.0), "the arrow hits the target")
	check(await wait_until(func() -> bool: return (again.get_node("%LexiconWindow") as Control).visible, 3.0), "then the Lexikon opens")
	again.queue_free()
	await process_frame


func _open() -> Node:
	var menu: Node = (load("res://scenes/ui/main_menu/main_menu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	current_scene = menu
	await process_frame
	await process_frame
	return menu
