extends "res://assets/_reference/_lib/base_test.gd"
## The title page ("Hier klicken") comes only once per program start: after the player got past
## it, the main menu (e.g. "Hauptmenü" from Egon's shop) starts right at the anvil.

var menu_script: Script


func run() -> void:
	menu_script = script("res://scenes/ui/main_menu/main_menu.gd")
	menu_script.set("slot_chosen", true)
	# The language question would come first on a fresh user://.
	script("res://scripts/core/language.gd").call("set_current", "de")
	var first: Node = await _open()
	check((first.get_node("%TitlePage") as Control).visible, "first start: the title page")
	check(not (first.get_node("%MenuPage") as Control).visible, "the menu waits behind the door")
	(first.get_node("Backdrop") as Node).call("skip")
	check((first.get_node("%MenuPage") as Control).visible, "past the door: the menu")
	check(menu_script.get("title_seen"), "the title page was seen")
	first.queue_free()
	await process_frame
	var again: Node = await _open()
	check(not (again.get_node("%TitlePage") as Control).visible, "back in the main menu: no title page")
	check(not (again.get_node("%DoorHint") as Control).visible, "no \"Hier klicken\"")
	check((again.get_node("%MenuPage") as Control).visible, "right at the anvil")
	# Every button fits on the 640×360 screen (the last one, "Beenden", too), with "Weiter" shown.
	# The test window has another size: measure the height against the project's screen.
	(again.get_node("%ContinueButton") as Control).show()
	await process_frame
	await process_frame
	var page: Control = again.get_node("%MenuPage")
	var screen_height: float = float(ProjectSettings.get_setting("display/window/size/viewport_height"))
	check(page.size.y <= screen_height - 8.0, "the menu fits on the screen (%d of %d px)" % [roundi(page.size.y), roundi(screen_height)])
	check(page.get_global_rect().encloses((again.get_node("%ExitButton") as Control).get_global_rect()), "\"Beenden\" is inside the menu")
	again.queue_free()
	await process_frame


func _open() -> Node:
	var menu: Node = (load("res://scenes/ui/main_menu/main_menu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	current_scene = menu
	await process_frame
	await process_frame
	return menu
