class_name SecretNotes
extends RefCounted
## The notes lying in the dungeons (Egon's secret, data/notes.json), only rules: every dungeon has
## its notes, found one after another in their order. A found note is saved at once and stays, also
## when the player dies. Saved in MetaState: "notes_found" (ids), "notes_seen" (how many the player
## looked at in the shop), "notes_told" (dungeons Egon already talked his way out of).


static func rules() -> Dictionary:
	return Content.get_file("notes")


static func all() -> Array:
	return rules().get("notes", [])


## The note with this id ({} = none).
static func data(id: String) -> Dictionary:
	for note: Dictionary in all():
		if String(note["id"]) == id:
			return note
	return {}


## The notes of a dungeon, in their order.
static func of_dungeon(dungeon: String) -> Array[Dictionary]:
	var notes: Array[Dictionary] = []
	for note: Dictionary in all():
		if String(note["dungeon"]) == dungeon:
			notes.append(note)
	return notes


## The dungeons that have notes, in the order of the notes.
static func dungeons() -> Array[String]:
	var ids: Array[String] = []
	for note: Dictionary in all():
		if not ids.has(String(note["dungeon"])):
			ids.append(String(note["dungeon"]))
	return ids


# --- Finding ----------------------------------------------------------------------------

static func is_found(id: String) -> bool:
	return (MetaState.read_value("notes_found", []) as Array).has(id)


static func found_count() -> int:
	return (MetaState.read_value("notes_found", []) as Array).size()


## The next note of a dungeon the player does not have ("" = has them all).
static func next_id(dungeon: String) -> String:
	for note: Dictionary in of_dungeon(dungeon):
		if not is_found(String(note["id"])):
			return String(note["id"])
	return ""


## The note that lies on a floor ("" = none). `found_in_run` = notes already found in this run.
static func roll(dungeon: String, found_in_run: int, rng: RandomNumberGenerator) -> String:
	if not MetaState.tutorial_done() or found_in_run >= int(rules().get("per_run", 1)):
		return ""
	if rng.randf() >= float(rules().get("chance", 0.0)):
		return ""
	return next_id(dungeon)


## Picked up: saved at once. false if it is unknown or already there.
static func find(id: String) -> bool:
	if data(id).is_empty() or is_found(id):
		return false
	var found: Array = (MetaState.read_value("notes_found", []) as Array).duplicate()
	found.append(id)
	MetaState.write_value("notes_found", found)
	MetaState.save_game()
	return true


# --- In the shop --------------------------------------------------------------------------

## true while there are found notes the player did not look at in the shop yet.
static func has_unseen() -> bool:
	return found_count() > int(MetaState.read_value("notes_seen", 0))


static func mark_seen() -> void:
	if has_unseen():
		MetaState.write_value("notes_seen", found_count())
		MetaState.save_game()


## The dungeon Egon has to talk his way out of now: all its notes found, not told yet ("" = none).
static func excuse_due() -> String:
	var told: Array = MetaState.read_value("notes_told", [])
	for dungeon: String in dungeons():
		if not told.has(dungeon) and next_id(dungeon).is_empty():
			return dungeon
	return ""


## Egon's excuse for a dungeon; from now on it counts as told.
static func take_excuse(dungeon: String) -> String:
	var told: Array = (MetaState.read_value("notes_told", []) as Array).duplicate()
	told.append(dungeon)
	MetaState.write_value("notes_told", told)
	MetaState.save_game()
	return String((rules().get("egon", {}) as Dictionary).get(dungeon, ""))
