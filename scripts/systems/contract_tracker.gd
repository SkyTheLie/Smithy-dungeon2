class_name ContractTracker
extends RefCounted
## Watches Egon's contract during a run (RunState.contract): the run tells it what happens
## (RunState.note), it counts towards the goal and notices a broken limit (a potion too many, too
## late). Once won it stays won, whatever comes after. Loot to bring home is only settled at the end
## (Contracts.settle).

signal changed
## Won or failed just now.
signal decided(won: bool)

enum State { OPEN, WON, FAILED }

var note: Dictionary = {}
## data/contracts.json "goal".
var goal: String = ""
var state: State = State.OPEN
var progress: int = 0
var _limits: Dictionary = {}
var _seconds: float = 0.0


func _init(the_note: Dictionary = {}) -> void:
	note = the_note
	goal = String(Contracts.data(String(note.get("id", ""))).get("goal", ""))


func is_won() -> bool:
	return state == State.WON


func needed() -> int:
	return maxi(1, int(note.get("n", 1)))


## Something happened in the run: `what` (kill, loot, leader, boss_clean, floor, floor_clean, narrow,
## win, potions, items), `id` = which enemy / loot, `amount` = how many (floor: the floor reached).
func add(what: String, id: String = "", amount: int = 1) -> void:
	if state != State.OPEN:
		return
	var limit: Dictionary = note.get("limit", {})
	if limit.has(what):
		_limits[what] = int(_limits.get(what, 0)) + amount
		if int(_limits[what]) > int(limit[what]):
			_decide(State.FAILED)
			return
	if what != goal or (note.has("what") and String(note["what"]) != id):
		return
	progress = maxi(progress, amount) if what == "floor" else progress + amount
	if progress >= needed() and goal != "loot":
		_decide(State.WON)
	else:
		changed.emit()


## Every physics frame of the run.
func tick(delta: float) -> void:
	if state != State.OPEN or not note.has("minutes"):
		return
	var before: int = seconds_left()
	_seconds += delta
	if _seconds >= float(note["minutes"]) * 60.0:
		_decide(State.FAILED)
	elif seconds_left() != before:
		changed.emit()


func seconds_left() -> int:
	return ceili(float(note.get("minutes", 0)) * 60.0 - _seconds)


## One short line for the HUD (translated): the name and how far it is.
func line() -> String:
	var name: String = Contracts.title(note)
	match state:
		State.WON:
			return "%s: %s" % [name, Language.translate("geschafft")]
		State.FAILED:
			return "%s: %s" % [name, Language.translate("verpatzt")]
	var parts: PackedStringArray = []
	if goal == "floor":
		parts.append(Language.translate("Ebene %d") % needed())
	elif note.has("what"):
		parts.append("%s %d/%d" % [Contracts.what_name(note), mini(progress, needed()), needed()])
	elif needed() > 1:
		parts.append("%d/%d" % [progress, needed()])
	if note.has("minutes"):
		parts.append("%d:%02d" % [seconds_left() / 60, seconds_left() % 60])
	return name if parts.is_empty() else "%s: %s" % [name, " · ".join(parts)]


func _decide(to: State) -> void:
	state = to
	changed.emit()
	decided.emit(to == State.WON)
