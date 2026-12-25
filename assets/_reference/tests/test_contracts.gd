extends "res://assets/_reference/_lib/base_test.gd"
## Egon's daily contracts (Contracts, ContractTracker, ContractWindow): three different notes a day
## with every text filled in, one can be taken with a stake from the box and given back, the run
## counts towards it, limits fail it, the settlement pays or keeps the stake, loot is handed over;
## the shop window shows the notes and takes one.

var meta: Script
var contracts: Script


func run() -> void:
	meta = script("res://scripts/systems/meta_state.gd")
	contracts = script("res://scripts/systems/contracts.gd")
	meta.call("start_new")
	check(not contracts.call("unlocked"), "no contracts on the first day")
	meta.call("finish_tutorial")
	meta.call("write_value", "day", 5)
	meta.call("write_value", "box", 500)
	check(contracts.call("unlocked"), "a few days later there are")
	_notes()
	_every_kind()
	_take_and_back()
	_tracking()
	_settle()
	await _window()


func _rng(number: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = number
	return rng


func _notes() -> void:
	for seed_value in 30:
		var notes: Array = contracts.call("roll_today", _rng(seed_value))
		check_eq(notes.size(), 3, "three notes")
		var ids: Dictionary = {}
		for note: Dictionary in notes:
			ids[note["id"]] = true
			check(meta.call("is_dungeon_open", note["dungeon"]), "only open dungeons")
		check_eq(ids.size(), 3, "all different")
	var first: Array = contracts.call("today")
	check_eq(str(contracts.call("today")), str(first), "they stay the whole day")
	meta.call("write_value", "day", 6)
	contracts.call("today")
	check_eq(int((meta.call("read_value", "contracts_today", {}) as Dictionary)["day"]), 6, "the next day new ones hang there")


## Every kind of note in every dungeon: a text without holes, a pay, stakes, better with a stake.
func _every_kind() -> void:
	var content: Script = script("res://scripts/core/content.gd")
	var goals: Array[String] = ["kill", "loot", "leader", "boss_clean", "floor", "floor_clean", "narrow", "win"]
	for id: String in (contracts.call("rules") as Dictionary)["contracts"]:
		check(goals.has(String((contracts.call("data", id) as Dictionary).get("goal", ""))), "%s: known goal" % id)
		for dungeon: String in content.call("dungeons"):
			var note: Dictionary = contracts.call("make_note", id, dungeon, _rng(7))
			check(not note.is_empty(), "%s goes in %s" % [id, dungeon])
			if note.is_empty():
				continue
			var text: String = contracts.call("text", note)
			check(not text.is_empty() and not "%" in text, "%s: %s" % [id, text])
			check(int(note["n"]) < (content.call("floors", dungeon) as Array).size() or String((contracts.call("data", id) as Dictionary)["goal"]) != "floor", "%s: that floor exists" % id)
			var stakes: Array = contracts.call("stakes", note)
			check(int(note["gold"]) > 0 and int(stakes[0]) == 0, "%s pays, also without a stake" % id)
			check(int(contracts.call("payout", note, stakes[-1])) > int(note["gold"]) + int(stakes[-1]), "%s: a won stake brings more than it cost" % id)


func _take_and_back() -> void:
	meta.call("write_value", "box", 500)
	var note: Dictionary = (contracts.call("today") as Array)[0]
	var stake: int = (contracts.call("stakes", note) as Array)[1]
	check(not contracts.call("take", 0, stake + 1), "only the stakes on the note")
	check(contracts.call("take", 0, stake), "taken")
	check_eq(int(meta.call("box")), 500 - stake, "the stake left the box")
	check(not contracts.call("take", 1, 0), "only one at a time")
	check(contracts.call("give_back"), "given back")
	check_eq(int(meta.call("box")), 500, "the stake is back")
	check((contracts.call("active") as Dictionary).is_empty(), "none running")
	meta.call("write_value", "box", 0)
	check(not contracts.call("take", 0, stake) and contracts.call("take", 0, 0), "no gold: only without a stake")
	contracts.call("give_back")


func _tracker(note: Dictionary) -> Object:
	return script("res://scripts/systems/contract_tracker.gd").new(note)


func _tracking() -> void:
	var hunt: Object = _tracker({"id": "jagd", "dungeon": "glut", "n": 2, "what": "rat"})
	hunt.call("add", "kill", "bat")
	hunt.call("add", "kill", "rat")
	check_eq(int(hunt.get("progress")), 1, "only the wanted enemy counts")
	check("1/2" in String(hunt.call("line")), "the HUD line shows it: %s" % hunt.call("line"))
	hunt.call("add", "kill", "rat")
	check(hunt.call("is_won"), "both beaten: won")
	var dry: Object = _tracker({"id": "trocken", "dungeon": "glut", "n": 3, "limit": {"potions": 0}})
	dry.call("add", "floor", "", 2)
	check(not dry.call("is_won"), "not deep enough yet")
	dry.call("add", "potions")
	dry.call("add", "floor", "", 3)
	check(not dry.call("is_won"), "a potion spoils it")
	var light: Object = _tracker({"id": "karg", "dungeon": "glut", "n": 3, "limit": {"items": 1}})
	light.call("add", "items")
	light.call("add", "floor", "", 3)
	check(light.call("is_won"), "one item is allowed")
	light.call("add", "items")
	light.call("add", "items")
	check(light.call("is_won"), "won stays won")
	var hurry: Object = _tracker({"id": "eilig", "dungeon": "glut", "n": 2, "minutes": 1})
	hurry.call("tick", 59.0)
	hurry.call("tick", 2.0)
	hurry.call("add", "floor", "", 2)
	check(not hurry.call("is_won"), "too late")


func _settle() -> void:
	# Won with a stake.
	meta.call("write_value", "box", 100)
	var note: Dictionary = {"id": "jagd", "dungeon": "glut", "n": 1, "what": "rat", "gold": 20, "odds": 1.5, "stake": 20}
	meta.call("write_value", "contract", note)
	check(contracts.call("tracker_for", "moor") == null, "another dungeon: it waits")
	var tracker: Object = contracts.call("tracker_for", "glut")
	tracker.call("add", "kill", "rat")
	var kept: Array[Dictionary] = []
	var result: Dictionary = contracts.call("settle", tracker, kept)
	check(bool(result["won"]) and int(result["gold"]) == 50, "pay and stake times the odds")
	check_eq(int(meta.call("box")), 150, "in the box")
	check((contracts.call("active") as Dictionary).is_empty(), "it is done")
	check(bool((contracts.call("take_result") as Dictionary)["won"]) and (contracts.call("take_result") as Dictionary).is_empty(), "Egon hears about it once")
	# Lost.
	meta.call("write_value", "contract", note)
	result = contracts.call("settle", contracts.call("tracker_for", "glut"), kept)
	check(not bool(result["won"]) and int(meta.call("box")) == 150, "lost: nothing comes back")
	# Loot: found in the run and brought home, Egon keeps it.
	note = {"id": "beute", "dungeon": "glut", "n": 2, "what": "rat_fur", "gold": 30, "odds": 1.7, "stake": 0}
	meta.call("write_value", "contract", note)
	tracker = contracts.call("tracker_for", "glut")
	kept = [{"id": "rat_fur", "count": 3}]
	check(not bool((contracts.call("settle", tracker, kept) as Dictionary)["won"]), "carried in from home does not count")
	meta.call("write_value", "contract", note)
	tracker = contracts.call("tracker_for", "glut")
	tracker.call("add", "loot", "rat_fur", 2)
	check(bool((contracts.call("settle", tracker, kept) as Dictionary)["won"]), "found and brought home")
	check_eq(int(kept[0]["count"]), 1, "Egon keeps two of them")


func _window() -> void:
	meta.call("write_value", "box", 500)
	meta.call("write_value", "day", 7)
	var shop: Node = (load("res://scenes/shop/shop.tscn") as PackedScene).instantiate()
	root.add_child(shop)
	await process_frame
	await process_frame
	var button: Button = shop.get("_contracts_button")
	check(button.visible, "the button is there")
	button.pressed.emit()
	await process_frame
	await process_frame
	var window: Control = shop.call("get_contract_window")
	check(window.visible, "it opens the notes")
	var height: int = ProjectSettings.get_setting("display/window/size/viewport_height")
	var width: int = ProjectSettings.get_setting("display/window/size/viewport_width")
	check(window.size.y <= height and window.size.x <= width, "it fits on the screen: %s" % window.size)
	var notes: Node = window.find_child("Notes", true, false)
	check_eq(notes.get_child_count(), 3, "three notes")
	var stakes: Node = notes.get_child(1).find_child("Stakes", true, false)
	(stakes.get_child(2) as Button).button_pressed = true
	(stakes.get_child(2) as Button).pressed.emit()
	(notes.get_child(1).find_child("Take", true, false) as Button).pressed.emit()
	check(not (contracts.call("active") as Dictionary).is_empty() and int((contracts.call("active") as Dictionary)["stake"]) > 0, "one click takes it with the stake")
	check((window.find_child("GiveBack", true, false) as Button).visible, "it can be given back")
	shop.queue_free()
	await process_frame
