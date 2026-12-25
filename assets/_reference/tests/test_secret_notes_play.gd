extends "res://assets/_reference/_lib/base_test.gd"
## A note in the dungeon (SecretNotes): the room of the floor that has one drops it when it is
## cleared, walking over it stops the game and shows the paper, a click closes it only after a
## moment, and the note is kept; in the endless dungeon it belongs to the place the floor shows.

var game: Node
var notes: Script


func run() -> void:
	game = root.get_node("Game")
	notes = script("res://scripts/systems/secret_notes.gd")
	var meta: Script = script("res://scripts/systems/meta_state.gd")
	meta.call("start_new")
	check_eq(await _floor_with_note("glut", {}), null, "no note during the tutorial")
	meta.call("finish_tutorial")
	meta.call("finish_guide")
	var room: Node3D = await _floor_with_note("glut", {})
	check(room != null, "a room of some floor has a note")
	if room == null:
		return
	check_eq(room.get("note_id"), "glut_1", "the first one of the dungeon")
	var dungeon: Node = current_scene.get_node("%Dungeon")
	var player: Node3D = current_scene.get_node("%Player")
	dungeon.call("_drop_note", room)
	var pickup: Node3D = (room.get("loot") as Array)[-1]
	check_eq(pickup.get("kind"), "note", "it falls to the floor")
	for i in 30:
		await physics_frame
	player.global_position = pickup.global_position
	var reader: CanvasLayer = current_scene.get("note_reader")
	check(await wait_until(func() -> bool: return reader.visible, 3.0), "walking over it opens the paper")
	check(paused, "and stops the game")
	check(notes.call("is_found", "glut_1"), "it is kept at once")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	reader.call("_input", click)
	check(reader.visible, "a click right away does not close it")
	await create_timer(0.9, true).timeout
	reader.call("_input", click)
	check(not reader.visible and not paused, "after a moment it does, the game goes on")
	check_eq(int((game.get("run") as Object).get("notes_found")), 1, "one found in this run")
	room = await _floor_with_note("tiefe", {"from": "moor", "index": 0, "dangers": [], "reward": ""})
	check(room != null and room.get("note_id") == "moor_1", "the endless dungeon has the notes of the place")


## Builds floors of `dungeon` with different seeds until one has a note; its room (null = none).
func _floor_with_note(dungeon: String, plan: Dictionary) -> Node3D:
	script("res://scripts/core/content.gd").set("active_dungeon", dungeon)
	for seed_value in 12:
		var run_state: Object = script("res://scripts/systems/run_state.gd").new(seed_value + 1)
		if not plan.is_empty():
			run_state.call("start_depth", plan, 1, 0)
		game.set("run", run_state)
		if current_scene:
			current_scene.free()
		var scene: Node = (load("res://scenes/run/run.tscn") as PackedScene).instantiate()
		root.add_child(scene)
		current_scene = scene
		await process_frame
		for room: Node3D in (scene.get_node("%Dungeon").get("rooms") as Dictionary).values():
			if not String(room.get("note_id")).is_empty():
				return room
	return null
