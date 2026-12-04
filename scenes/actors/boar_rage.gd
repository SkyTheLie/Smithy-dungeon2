class_name BoarRage
extends RefCounted
## The Riesenkeiler's rage (BossBrain attack "rage_charge"; values: enemies.json, the boss's
## "rage"). While he rages he is red and hits bounce off (BossBrain.blocks_hit).
##   warn     `warn` seconds: he snorts (steam, a snort sound), stamps, turns red.
##   charges  `charges` times: he paws the floor `windup` seconds (blinks, a scrape, his aim
##            follows the player until the last moment), then rushes in a straight line, each
##            time faster ("speed" list, × his speed). The first ones stop after `run` seconds or
##            at a wall (he only shakes it off); the last one goes on until he hits a wall.
##   stun     the last rush ends at the wall: a crash, he stands dazed for `stun` seconds (double
##            damage, the rage is over).
## While rushing his hooves tear up furrows (`furrow` hazard, slows the player) every
## `furrow_step` metres, lying `furrow_life` seconds.

const SNORT := {"wave": "noise", "freq": 380, "slide": 0.7, "length": 0.35, "noise": 0.9, "rough": 4, "rise": 0.05, "fade": 1.6, "repeat": 2, "gap": 0.12, "repeat_pitch": 0.9}
const SCRAPE := {"wave": "noise", "freq": 900, "slide": 0.8, "length": 0.18, "noise": 1.0, "rough": 2, "repeat": 2, "gap": 0.1}

var boss: Enemy
var brain: BossBrain
var _rules: Dictionary = {}
## 0 warn, 1 windup, 2 rush, 3 dazed, 4 over.
var _step: int = 0
var _time: float = 0.0
var _charge: int = 0
var _dir: Vector3 = Vector3.FORWARD
var _furrow_last: Vector3 = Vector3.INF


func _init(the_boss: Enemy, the_brain: BossBrain, rules: Dictionary) -> void:
	boss = the_boss
	brain = the_brain
	_rules = rules


func start() -> void:
	_step = 0
	_time = 0.0
	_charge = 0
	boss.raging = true
	boss.wobble(float(_rules.get("warn", 1.0)))
	boss.cry("attack")
	AudioManager.play_stream_at(SoundSynth.make(SNORT, "boar_snort"), boss.aim_point(), boss.dungeon.effects, 1.0, 2.0)
	boss.dungeon.message.emit("Er tobt! Weich aus, bis er gegen die Wand rennt!")


## true while he rages (hits bounce off).
func raging() -> bool:
	return boss.raging


## true once the rage is over (he stood dazed long enough).
func done() -> bool:
	return _step == 4


## One frame; returns how he moves.
func update(delta: float, toward: Vector3) -> Vector3:
	_time += delta
	match _step:
		0:
			# Steam out of the nose.
			if int(_time * 8.0) != int((_time - delta) * 8.0):
				Fx.puff(boss.dungeon.effects, boss.aim_point() + toward * boss.radius, "ghost_puff", 0.5)
			if _time >= float(_rules.get("warn", 1.0)):
				_windup()
		1:
			boss.flash(0.05)
			_dir = toward
			if _time >= float(_rules.get("windup", 0.55)):
				_step = 2
				_time = 0.0
				_furrow_last = Vector3.INF
				boss.sound("dash", 0.7 + 0.1 * _charge)
		2:
			var last: bool = _charge >= _charges() - 1
			if boss.hit_wall() and _time > 0.1:
				if last:
					_crash()
					return Vector3.ZERO
				boss.shake(0.2)
				_next()
				return Vector3.ZERO
			if not last and _time >= float(_rules.get("run", 1.3)):
				_next()
				return Vector3.ZERO
			if last and _time >= 4.0:
				# Never found a wall (should not happen): he stops anyway.
				_crash()
				return Vector3.ZERO
			_lay_furrow()
			return _dir * boss.speed() * _speed_of(_charge)
		3:
			if _time >= float(_rules.get("stun", 2.0)):
				_step = 4
	return Vector3.ZERO


func _charges() -> int:
	return maxi(1, int(_rules.get("charges", 3)))


## Factor on his speed for rush `index` (the list "speed", the last value for more).
func _speed_of(index: int) -> float:
	var list: Array = _rules.get("speed", [4.5, 5.5, 6.5])
	if list.is_empty():
		return 5.0
	return float(list[mini(index, list.size() - 1)])


func _windup() -> void:
	_step = 1
	_time = 0.0
	AudioManager.play_stream_at(SoundSynth.make(SCRAPE, "boar_scrape"), boss.global_position + Vector3(0, 0.2, 0), boss.dungeon.effects, 1.0 + 0.1 * _charge, 0.0)
	Fx.puff(boss.dungeon.effects, boss.global_position + Vector3(0, 0.2, 0), "dust", 1.0)


func _next() -> void:
	_charge += 1
	_windup()


## The last rush hit the wall: dazed, the rage is over.
func _crash() -> void:
	_step = 3
	_time = 0.0
	boss.raging = false
	boss.stun_left = float(_rules.get("stun", 2.0))
	boss.shake(0.5)
	boss.sound("boss_land", 0.8)
	Fx.puff(boss.dungeon.effects, boss.aim_point(), "spark", 1.6)
	Fx.puff(boss.dungeon.effects, boss.global_position + Vector3(0, 0.4, 0), "dust", 2.2)


## Furrows behind him while he rushes.
func _lay_furrow() -> void:
	var kind: String = String(_rules.get("furrow", ""))
	if kind.is_empty():
		return
	var at: Vector3 = boss.global_position * Vector3(1, 0, 1)
	if _furrow_last != Vector3.INF and at.distance_to(_furrow_last) < float(_rules.get("furrow_step", 0.9)):
		return
	_furrow_last = at
	brain.lay_patch(kind, at, float(_rules.get("furrow_life", 6.0)))


## Stops early (a new phase): no more rage.
func stop() -> void:
	boss.raging = false
	_step = 4


## Which rush he is on, 0-based (tests).
func charge_index() -> int:
	return _charge
