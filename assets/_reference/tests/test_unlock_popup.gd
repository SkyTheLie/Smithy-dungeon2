extends "res://assets/_reference/_lib/base_test.gd"
## The window for something new (UnlockPopup): new items show as a silhouette with name and text,
## achievements with their trophy; several wait in a line. In the dungeon it only comes while the
## bag (Tab) is open; otherwise the entry waits (and a melody plays).

var popup_script: Script


func run() -> void:
	popup_script = script("res://scenes/ui/menus/unlock_popup.gd")
	await _window()
	await _in_dungeon()


func _window() -> void:
	(popup_script.get("pending") as Array).clear()
	popup_script.call("note", "item:glutkern")
	popup_script.call("note", "achievement:floors_10")
	popup_script.call("note", "item:glutkern")
	check_eq((popup_script.get("pending") as Array).size(), 2, "each entry waits once")
	var popup: Control = popup_script.new()
	root.add_child(popup)
	await process_frame
	check(not popup.visible, "hidden until asked")
	popup.call("show_pending")
	check(popup.visible, "shows what waits")
	check((popup_script.get("pending") as Array).is_empty(), "nothing waits any more")
	check((popup.get("_icon") as TextureRect).modulate.v < 0.2, "a new item: only its silhouette")
	check(String((popup.get("_name") as Label).text) != "", "with its name")
	popup.call("_advance")
	check(popup.visible and (popup.get("_icon") as TextureRect).modulate == Color.WHITE, "then the achievement, in colour")
	popup.call("put_back")
	check(not popup.visible and (popup_script.get("pending") as Array).size() == 1, "closed early: the rest waits again")
	popup.call("show_pending")
	popup.call("_advance")
	check(not popup.visible, "all read: gone")
	popup.queue_free()
	await process_frame


func _in_dungeon() -> void:
	(popup_script.get("pending") as Array).clear()
	var run_state: Object = script("res://scripts/systems/run_state.gd").new(4)
	root.get_node("Game").set("run", run_state)
	var scene: Node = (load("res://scenes/run/run.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	await physics_frame
	await physics_frame
	var popup: Control = scene.get("unlock_popup")
	run_state.emit_signal("unlocked", "glutkern")
	await process_frame
	await process_frame
	check(not popup.visible, "while playing: no window, it waits")
	check_eq((popup_script.get("pending") as Array).size(), 1, "the item waits")
	(scene.get("bag_window") as Object).call("open")
	await process_frame
	await process_frame
	check(popup.visible, "Tab open: the window comes")
	(scene.get("bag_window") as Object).call("close")
	await process_frame
	check(not popup.visible and (popup_script.get("pending") as Array).size() == 1, "Tab closed: it waits again")
	scene.queue_free()
	await process_frame
