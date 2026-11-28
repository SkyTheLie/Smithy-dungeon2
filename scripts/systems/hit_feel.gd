class_name HitFeel
extends RefCounted
## How hits feel (data/player.json "feel"): a tiny freeze of the whole game on a strong hit or a
## kill ("hit stop", longer for a boss), the view shakes when the player is hit, loot close by
## flies to the player, and coins picked up one after another sound higher and higher.
## Settings "Treffer-Gefühl" (ui/hit_feel) switches the freeze and the shaking off.

## The freeze ends at this time (Time.get_ticks_msec); a longer one wins.
static var _freeze_until: int = 0
## Number of the latest freeze: only its end lets the game run on.
static var _freeze_id: int = 0
static var _coin_streak: int = 0
static var _last_coin: int = -100000


static func rules() -> Dictionary:
	return Content.player().get("feel", {})


## Settings: freezes and shaking on (default) or off.
static func enabled() -> bool:
	return bool(WindowLayout.get_setting("ui", "hit_feel", true))


## Freezes the game for `seconds` of real time (Engine.time_scale), not with the setting off.
## A shorter freeze inside a longer one changes nothing.
static func freeze(tree: SceneTree, seconds: float) -> void:
	if not enabled() or tree == null or seconds <= 0.0:
		return
	var until: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	if until <= _freeze_until:
		return
	_freeze_until = until
	_freeze_id += 1
	Engine.time_scale = float(rules().get("freeze_scale", 0.05))
	tree.create_timer(seconds, true, false, true).timeout.connect(_end_freeze.bind(_freeze_id))


static func _end_freeze(id: int) -> void:
	if id == _freeze_id:
		Engine.time_scale = 1.0


## true while the game stands still for a hit.
static func freezing() -> bool:
	return Engine.time_scale < 1.0 and Time.get_ticks_msec() < _freeze_until


## A hit on an enemy: the freeze that fits (none, strong hit, kill, boss kill).
static func on_enemy_hit(tree: SceneTree, big: bool, killed: bool, boss: bool) -> void:
	var feel: Dictionary = rules()
	if killed and boss:
		freeze(tree, float(feel.get("freeze_boss_kill", 0.18)))
	elif killed:
		freeze(tree, float(feel.get("freeze_kill", 0.04)))
	elif big:
		freeze(tree, float(feel.get("freeze_big", 0.03)))


## Pitch of the coin sound: higher for every coin picked up soon after the one before.
static func coin_pitch() -> float:
	var feel: Dictionary = rules()
	var now: int = Time.get_ticks_msec()
	if now - _last_coin > int(float(feel.get("coin_streak_time", 0.7)) * 1000.0):
		_coin_streak = 0
	else:
		_coin_streak += 1
	_last_coin = now
	return minf(1.0 + _coin_streak * float(feel.get("coin_pitch_step", 0.06)), float(feel.get("coin_pitch_max", 1.6)))
