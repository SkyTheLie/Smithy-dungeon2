class_name PickupFilter
extends RefCounted
## The pickup filter of the bag (Tab, button Filter): what the player does not want to pick up
## in the dungeon any more. Three settings, kept in user://settings.cfg (section pickup_filter,
## for every save slot):
##   bombs: at most this many bombs in the bag (-1 = no limit)
##   keys:  at most this many keys (all kinds together, RunState.key_ids; -1 = no limit)
##   min_value: loot worth less than this (loot.json value, gold per piece) stays on the floor
##     (0 = pick up everything). Gold, bombs, keys, quest stones and things with a "use" (rolls,
##     rope) are never left because of their value.
## The choices come from data/meta.json pickup_filter. Pickup asks `wants` before it takes loot.

const SECTION: String = "pickup_filter"
const NO_LIMIT: int = -1


static func rules() -> Dictionary:
	return Content.meta("pickup_filter")


static func max_bombs() -> int:
	return int(WindowLayout.get_setting(SECTION, "bombs", NO_LIMIT))


static func max_keys() -> int:
	return int(WindowLayout.get_setting(SECTION, "keys", NO_LIMIT))


static func min_value() -> int:
	return int(WindowLayout.get_setting(SECTION, "min_value", 0))


## Sets a limit (`which`: "bombs", "keys", "min_value"); kept in range of meta.json.
static func set_value(which: String, value: int) -> void:
	match which:
		"bombs":
			value = clampi(value, NO_LIMIT, int(rules().get("bombs_max", 20)))
		"keys":
			value = clampi(value, NO_LIMIT, int(rules().get("keys_max", 9)))
		"min_value":
			value = maxi(0, value)
		_:
			return
	WindowLayout.set_setting(SECTION, which, value)


## The next choice up (`step` 1) or down (-1) for `which`: the limits go -1 (none), 0, 1 … max,
## then back to none; the value goes along meta.json value_steps.
static func step(which: String, direction: int) -> void:
	if which == "min_value":
		var steps: Array = rules().get("value_steps", [0])
		var index: int = maxi(0, steps.find(min_value()))
		set_value(which, int(steps[clampi(index + direction, 0, steps.size() - 1)]))
		return
	var top: int = int(rules().get("bombs_max" if which == "bombs" else "keys_max", 9))
	var now: int = max_bombs() if which == "bombs" else max_keys()
	var next: int = now + direction
	if next > top:
		next = NO_LIMIT
	elif next < NO_LIMIT:
		next = top
	set_value(which, next)


## true if any filter is on (the button shows it).
static func is_active() -> bool:
	return max_bombs() != NO_LIMIT or max_keys() != NO_LIMIT or min_value() > 0


## true if the player wants loot `id` now (bag of `run`): false while its limit is reached or it
## is worth too little.
static func wants(run: RunState, id: String) -> bool:
	if run == null or id == Bag.GOLD:
		return true
	if id == Bag.BOMB:
		return max_bombs() == NO_LIMIT or run.bombs < max_bombs()
	var data: Dictionary = Content.material(id)
	if bool(data.get("key", false)):
		return max_keys() == NO_LIMIT or run.keys < max_keys()
	if min_value() <= 0 or bool(data.get("quest", false)) or data.has("use"):
		return true
	return int(data.get("value", 0)) >= min_value()
