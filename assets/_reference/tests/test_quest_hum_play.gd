extends "res://assets/_reference/_lib/base_test.gd"
## Quest stones on the floor sound every few seconds from where they lie (Pickup._hum,
## loot.json quest_sound); normal loot stays silent.

var dungeon: Node
var player: Node3D
var room: Node3D


func run() -> void:
	var game: Node = root.get_node("Game")
	script("res://scripts/core/content.gd").set("active_dungeon", "")
	game.set("run", script("res://scripts/systems/run_state.gd").new(5))
	var scene: Node = (load("res://scenes/run/run.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	await physics_frame
	await physics_frame
	dungeon = scene.get_node("%Dungeon")
	player = scene.get_node("%Player") as Node3D
	room = dungeon.call("get_room", dungeon.get("current_cell"))
	# The player stands far away, so nothing is picked up or pulled.
	player.global_position = room.global_position + Vector3(-5.5, 0, -4.0)
	await physics_frame
	var rules: Dictionary = script("res://scripts/core/content.gd").call("get_file", "loot").get("quest_sound", {})
	check(float(rules.get("every", 0.0)) > 0.0, "loot.json quest_sound has an interval")
	var at: Vector3 = room.global_position + Vector3(3.0, 0, 2.0)
	var fur: Node3D = dungeon.call("drop_loot", room, at, "rat_fur", 1, false)
	check(fur != null, "normal loot dropped")
	await create_timer(float(rules.get("first", 0.6)) + 0.5).timeout
	check_eq(_sounds_in_room(), 0, "normal loot is silent")
	var stone: Node3D = dungeon.call("drop_loot", room, at + Vector3(-1.5, 0, 0), "glutrubin", 1, false)
	check(stone != null, "quest stone dropped")
	check(await wait_until(func() -> bool: return _sounds_in_room() > 0, float(rules.get("first", 0.6)) + 1.0), "the quest stone sounds")
	# It keeps sounding while it lies there.
	var heard: int = _sounds_in_room(true)
	check(await wait_until(func() -> bool: return _sounds_in_room(true) > heard, float(rules.get("every", 2.5)) + 1.0), "it sounds again")
	# Picked up: it is gone and no new sound comes (headless, sounds never end: count all).
	stone.queue_free()
	await physics_frame
	heard = _sounds_in_room(true)
	await create_timer(float(rules.get("every", 2.5)) + 1.0).timeout
	check_eq(_sounds_in_room(true), heard, "picked up, the stone is silent")


## Quest sounds playing in the room (the hum is made there; rooms have other sounds too).
## `all` = also those that ended (headless sounds never end; ended ones are freed anyway).
func _sounds_in_room(all: bool = false) -> int:
	var sound_id: String = String(script("res://scripts/core/content.gd").call("get_file", "loot").get("quest_sound", {}).get("sound", ""))
	var path: String = String(script("res://scripts/core/content.gd").call("get_file", "audio").get("sounds", {}).get(sound_id, ""))
	var count: int = 0
	for child: Node in room.get_children():
		if child is AudioStreamPlayer3D and (all or (child as AudioStreamPlayer3D).playing) and (child as AudioStreamPlayer3D).stream.resource_path == path:
			count += 1
	return count
