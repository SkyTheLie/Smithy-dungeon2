class_name Dodge
extends RefCounted
## The dodge every hero has from the start (Shift): how many steps are ready and when the next one
## is. The values are normal run values (ShotStats: dodge_wait = seconds until a step is ready
## again, dodge_range = metres, dodge_charges = steps in a row), so items, skills and gear change
## them like damage or speed. The player (scenes/actors/player.gd) moves, the HUD (DodgeIcon) shows.

## Steps ready now.
var ready: int = 1
## Seconds until one more is ready (0 = all are).
var wait: float = 0.0
## The full waiting time of the step coming back now.
var _full: float = 1.0


func _init(stats: ShotStats = null) -> void:
	if stats:
		ready = stats.dodge_charges


func tick(delta: float, stats: ShotStats) -> void:
	if ready >= stats.dodge_charges:
		ready = stats.dodge_charges
		wait = 0.0
		return
	# A step more than before (item, skill) starts waiting too.
	if wait <= 0.0:
		_start(stats)
	wait -= delta
	if wait <= 0.0:
		ready += 1
		wait = 0.0


func can_dodge() -> bool:
	return ready > 0


func spend(stats: ShotStats) -> void:
	ready = maxi(0, ready - 1)
	if wait <= 0.0:
		_start(stats)


## How far the next step has come back, 0..1 (1 = all ready).
func progress() -> float:
	return 1.0 if wait <= 0.0 else clampf(1.0 - wait / _full, 0.0, 1.0)


func _start(stats: ShotStats) -> void:
	_full = maxf(0.05, stats.dodge_wait)
	# "blink" (jump to the crosshair) is stronger: it takes longer, by the same factor for everybody.
	if stats.has("blink"):
		_full *= float((Content.player().get("effects", {}) as Dictionary).get("blink_wait_mult", 1.5))
	wait = _full
