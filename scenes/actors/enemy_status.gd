class_name EnemyStatus
extends RefCounted
## The effects a player hit puts on an enemy (ShotStats.roll_flags, data/player.json "effects"),
## split off from Enemy so that file stays readable. Every Enemy has one (Enemy.status):
##   burn, poison  damage over time (a share of the hit), every BURN_TICK seconds;
##   bleed         stacks up to "bleed_max", damage per stack over time;
##   slow          the enemy walks slower ("slow_factor");
##   freeze        the enemy stands still and does not hurt;
##   daze          the enemy staggers in a changing direction.
## Fear is not here: it makes the enemy run away (Enemy._confused). Bosses get freeze and daze
## only for a short moment (boss_factor). Enemy reads the timers below to move and to colour itself.

## Seconds between two damage ticks (burn, poison, bleed).
const BURN_TICK: float = 0.5

var burn_left: float = 0.0
var burn_per_second: float = 0.0
var poison_left: float = 0.0
var poison_per_second: float = 0.0
var slow_left: float = 0.0
## Bleeding: stacks (each hit with "bleed" adds one, up to bleed_max), damage per stack.
var bleed_left: float = 0.0
var bleed_stacks: int = 0
var bleed_per_stack: float = 0.0
var freeze_left: float = 0.0
var daze_left: float = 0.0
var daze_dir: Vector3 = Vector3.ZERO
var _tick: float = 0.0


## A hit with `flags` for `amount` damage. `boss_factor` shortens freeze and daze (bosses 0.3);
## `rng` turns the daze direction (the enemy's own random numbers).
func afflict(flags: Dictionary, amount: float, boss_factor: float, rng: RandomNumberGenerator) -> void:
	var effects: Dictionary = Content.player().get("effects", {})
	if flags.has("burn"):
		burn_left = float(effects.get("burn_time", 3.0))
		burn_per_second = maxf(burn_per_second, amount * float(effects.get("burn_share", 0.4)))
	if flags.has("poison"):
		poison_left = float(effects.get("poison_time", 5.0))
		poison_per_second = maxf(poison_per_second, amount * float(effects.get("poison_share", 0.25)))
	if flags.has("slow"):
		slow_left = float(effects.get("slow_time", 2.0))
	if flags.has("bleed"):
		bleed_left = float(effects.get("bleed_time", 4.0))
		bleed_stacks = mini(bleed_stacks + 1, int(effects.get("bleed_max", 5)))
		bleed_per_stack = maxf(bleed_per_stack, amount * float(effects.get("bleed_share", 0.15)))
	if flags.has("freeze"):
		freeze_left = float(effects.get("freeze_time", 1.0)) * boss_factor
	if flags.has("daze"):
		daze_left = float(effects.get("daze_time", 2.5)) * boss_factor
		daze_dir = Vector3.FORWARD.rotated(Vector3.UP, rng.randf() * TAU)


## Counts the timers down. Returns the damage of a tick that is due now (0 = none this frame).
func tick(delta: float, rng: RandomNumberGenerator) -> float:
	slow_left = maxf(0.0, slow_left - delta)
	freeze_left = maxf(0.0, freeze_left - delta)
	if daze_left > 0.0:
		daze_left -= delta
		if rng.randf() < delta * 1.5:
			daze_dir = daze_dir.rotated(Vector3.UP, rng.randf_range(-2.0, 2.0))
	burn_left = maxf(0.0, burn_left - delta)
	poison_left = maxf(0.0, poison_left - delta)
	if burn_left <= 0.0:
		burn_per_second = 0.0
	if poison_left <= 0.0:
		poison_per_second = 0.0
	bleed_left = maxf(0.0, bleed_left - delta)
	if bleed_left <= 0.0:
		bleed_stacks = 0
		bleed_per_stack = 0.0
	var per_second: float = burn_per_second + poison_per_second + bleed_stacks * bleed_per_stack
	if per_second <= 0.0:
		return 0.0
	_tick -= delta
	if _tick > 0.0:
		return 0.0
	_tick = BURN_TICK
	return per_second * BURN_TICK
