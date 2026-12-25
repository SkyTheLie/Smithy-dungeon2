class_name BatSwarm
extends Node3D
## The Vampir's Fledermaus-Form (BossBrain attack "bat_swarm"; values: enemies.json, the boss's
## "bats"). He bursts into `count` bats with a screech (he is gone: cannot be hurt). They flutter
## through the room for `fly` seconds (touching the player hurts, `damage` half hearts, once per
## bat), then all of them fly to one spot (a dark red disc on the floor shows it: "die übrigen
## zeigen wo") for `gather` seconds, and he forms there again with a screech.
## Every bat is a ShotTarget: a shot kills it (a squeak, it falls), and for each one shot he
## takes `boss_damage` of his full life when he forms again.

const FRAME: int = 48
const SCREECH := {"wave": "saw", "freq": 2400, "slide": 1.5, "length": 0.4, "noise": 0.3, "vibrato": 0.8, "rise": 0.02, "fade": 1.4, "repeat": 3, "gap": 0.05, "repeat_pitch": 1.1}
const SQUEAK := {"wave": "square", "freq": 2200, "slide": 1.6, "length": 0.08, "noise": 0.2, "vibrato": 0.4}
const FLUTTER := {"wave": "noise", "freq": 500, "slide": 1.0, "length": 0.08, "noise": 1.0, "rough": 3, "repeat": 4, "gap": 0.04}

var boss: Enemy
var player: Player
var dungeon: Dungeon
var _rules: Dictionary = {}
var _bats: Array[Bat] = []
var _age: float = 0.0
var _fly: float = 2.2
var _gather: float = 0.9
var _spot: Vector3 = Vector3.ZERO
var _marked: bool = false
var _shot_down: int = 0
var _formed: bool = false
var _flutter_wait: float = 0.0


## One bat: flutters to wander points, then to the spot where he forms.
class Bat extends ShotTarget:
	var swarm: BatSwarm
	var target: Vector3 = Vector3.ZERO
	var speed: float = 6.0
	var bit: bool = false
	var _sprite: Sprite3D
	var _time: float = 0.0
	var _height: float = 1.4

	func build(texture: Texture2D) -> void:
		_sprite = Fx.billboard(texture, 0.7)
		_sprite.hframes = maxi(1, texture.get_width() / BatSwarm.FRAME)
		_sprite.pixel_size = 0.7 / float(BatSwarm.FRAME)
		_sprite.modulate = Color(0.75, 0.55, 0.65)
		add_child(_sprite)
		_height = randf_range(1.1, 1.9)
		_time = randf() * 3.0

	func fly(delta: float, to: Vector3) -> void:
		_time += delta
		_sprite.frame = int(_time * 12.0) % _sprite.hframes
		var flat: Vector3 = (to - global_position) * Vector3(1, 0, 1)
		var step: Vector3 = flat.normalized() * minf(flat.length(), speed * delta) if flat.length() > 0.01 else Vector3.ZERO
		global_position += step
		global_position.y = _height + sin(_time * 7.0) * 0.25
		_sprite.flip_h = step.x > 0.0

	func touches(at: Vector3, ball_radius: float) -> bool:
		return at.distance_to(global_position) < 0.35 + ball_radius

	func take_shot(_damage: float, _velocity: Vector3) -> void:
		swarm.shoot_down(self)


func setup(the_boss: Enemy, rules: Dictionary) -> void:
	boss = the_boss
	player = boss.player
	dungeon = boss.dungeon
	_rules = rules
	_fly = float(rules.get("fly", 2.2))
	_gather = float(rules.get("gather", 0.9))


## Seconds from the burst until he stands again.
func total_time() -> float:
	return _fly + _gather + 0.1


func _ready() -> void:
	var texture: Texture2D = load("res://assets/sprites/enemies/bat_walk.png") as Texture2D
	var start: Vector3 = boss.global_position
	for i in maxi(1, int(_rules.get("count", 7))):
		var bat := Bat.new()
		bat.swarm = self
		bat.build(texture)
		bat.speed = float(_rules.get("speed", 6.0)) * randf_range(0.85, 1.15)
		add_child(bat)
		Fx.smooth(bat)
		bat.global_position = start + Vector3(randf_range(-0.5, 0.5), 1.4, randf_range(-0.5, 0.5))
		bat.target = _wander_point()
		_bats.append(bat)
	# Where he forms again: far from the player.
	var rect: Rect2 = dungeon.room_rect(1.5)
	var best: Vector3 = start
	var best_far: float = -1.0
	for attempt in 8:
		var spot := Vector3(randf_range(rect.position.x, rect.end.x), 0.0, randf_range(rect.position.y, rect.end.y))
		var far: float = Vector2(spot.x - player.global_position.x, spot.z - player.global_position.z).length()
		if far > best_far:
			best_far = far
			best = spot
	_spot = best
	boss.hidden_phase = true
	Fx.puff(dungeon.effects, boss.aim_point(), "dust", 2.0)
	AudioManager.play_stream_at(SoundSynth.make(SCREECH, "bat_screech"), boss.aim_point(), dungeon.effects, 1.0, 0.0)


## Somewhere in the room, often close to the player (they swoop through).
func _wander_point() -> Vector3:
	var rect: Rect2 = dungeon.room_rect(0.8)
	if randf() < 0.5:
		var near: Vector3 = player.global_position + Vector3(randf_range(-1.5, 1.5), 0, randf_range(-1.5, 1.5))
		return Vector3(clampf(near.x, rect.position.x, rect.end.x), 0.0, clampf(near.z, rect.position.y, rect.end.y))
	return Vector3(randf_range(rect.position.x, rect.end.x), 0.0, randf_range(rect.position.y, rect.end.y))


func _physics_process(delta: float) -> void:
	_age += delta
	if boss == null or not is_instance_valid(boss) or not boss.alive:
		queue_free()
		return
	# Something else brought him back (a new phase stops every attack): the bats are gone.
	if not boss.hidden_phase and _age > 0.1:
		for bat: Bat in _bats:
			Fx.puff(dungeon.effects, bat.global_position, "dust", 0.5)
		queue_free()
		return
	var gathering: bool = _age >= _fly
	if gathering and not _marked:
		_marked = true
		boss.mark(_spot, 1.3, _gather)
		boss.cry("attack")
	_flutter_wait -= delta
	if _flutter_wait <= 0.0 and not _bats.is_empty():
		_flutter_wait = 0.35
		AudioManager.play_stream_at(SoundSynth.make(FLUTTER, "bat_flutter"), _bats[0].global_position, dungeon.effects, randf_range(0.9, 1.2), -6.0)
	for bat: Bat in _bats:
		if gathering:
			bat.speed = maxf(bat.speed, bat.global_position.distance_to(_spot) / maxf(0.1, _fly + _gather - _age))
			bat.fly(delta, _spot)
			continue
		if Vector2(bat.global_position.x - bat.target.x, bat.global_position.z - bat.target.z).length() < 0.4:
			bat.target = _wander_point()
		bat.fly(delta, bat.target)
		# A bite: once per bat.
		if not bat.bit and Vector2(bat.global_position.x - player.global_position.x, bat.global_position.z - player.global_position.z).length() < 0.35 + player.hit_radius():
			bat.bit = true
			player.take_hit(boss.hit_damage(int(_rules.get("damage", 1))), "enemy:" + boss.id)
	if _age >= _fly + _gather and not _formed:
		_form()


## A shot killed `bat`: it falls with a squeak.
func shoot_down(bat: Bat) -> void:
	if not _bats.has(bat):
		return
	_bats.erase(bat)
	_shot_down += 1
	AudioManager.play_stream_at(SoundSynth.make(SQUEAK, "bat_squeak"), bat.global_position, dungeon.effects, randf_range(0.9, 1.2), 0.0)
	Fx.puff(dungeon.effects, bat.global_position, "dust", 0.6)
	bat.queue_free()


## He stands again where the bats met (a screech, a puff); each bat shot down costs him life.
func _form() -> void:
	_formed = true
	boss.move_to(_spot)
	boss.hidden_phase = false
	Fx.puff(dungeon.effects, boss.aim_point(), "dust", 2.0)
	AudioManager.play_stream_at(SoundSynth.make(SCREECH, "bat_screech"), boss.aim_point(), dungeon.effects, 0.8, 0.0)
	if _shot_down > 0:
		boss.take_damage(boss.max_hp * float(_rules.get("boss_damage", 0.015)) * _shot_down, Vector3.ZERO, false)
	queue_free()


## Bats still flying (tests).
func bats_left() -> int:
	return _bats.size()


## Where he will form (tests).
func spot() -> Vector3:
	return _spot
