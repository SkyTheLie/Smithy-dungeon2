class_name ReturnOrb
extends Node3D
## The big orb of a boss with "orb_guard" (Torwächter, BossBrain attack "return_orb").
## First it grows in front of the boss (hum, the boss shakes), then it flies slowly at the player.
## A fireball of the player that touches it bats it away like a billiard ball: it flies off at the
## angle of the hit (hit in the middle = straight back, hit at the side = off to the side), a bit
## faster each time, and turns gold (now it is the player's). A gold orb that hits the boss hurts
## it (the only way through its guard) and leaves it dazed; one that hits a helper hurts that.
## A gold orb bounces off walls ("bounces" times), the red one bursts into shots at a wall. From
## phase 3 the boss may bat it back once ("return_chance").
## Values: enemies.json, the boss's "orb_guard".

const GROUP: StringName = &"return_orbs"
const HEIGHT: float = 0.9
const LIFETIME: float = 16.0
## How long the boss holds it after batting it back, before it flies.
const RETURN_PAUSE: float = 0.25
const RED_CORE := Color(1.0, 0.85, 0.6)
const RED := Color(0.95, 0.25, 0.1)
const GOLD_CORE := Color(1.0, 1.0, 0.85)
const GOLD := Color(1.0, 0.75, 0.15)
## The hum while it grows and every few metres of flight; the clang when it is batted.
const HUM := {"wave": "sine", "freq": 110, "slide": 1.6, "length": 0.9, "noise": 0.15, "vibrato": 0.5, "rise": 0.6}
const BAT := {"wave": "square", "freq": 520, "slide": 1.8, "length": 0.22, "noise": 0.2, "rise": 0.03, "fade": 3.0}
const PULSE := {"wave": "sine", "freq": 90, "slide": 0.9, "length": 0.35, "noise": 0.1, "vibrato": 0.3}

var boss: Enemy
var dungeon: Dungeon
var player: Player
var velocity: Vector3 = Vector3.ZERO
## true once the player batted it (gold): it hurts the boss and its helpers, not the player.
var batted: bool = false
## How often the player batted it.
var hits: int = 0

var _rules: Dictionary = {}
var _charge_left: float = 0.0
var _charge_time: float = 1.0
var _hold_left: float = 0.0
var _age: float = 0.0
var _bounces_left: int = 0
var _boss_returns_left: int = 0
var _size: float = 1.0
var _sprite: Sprite3D
var _halo: MeshInstance3D
var _light: OmniLight3D
var _pulse_left: float = 0.0
var _done: bool = false


## Grows in front of `the_boss` for `charge` seconds, then flies at the player. `rules` = the
## boss's "orb_guard", `phase` its phase (for return_chance / boss_returns).
func setup(the_boss: Enemy, rules: Dictionary, phase: int) -> void:
	boss = the_boss
	dungeon = boss.dungeon
	player = boss.player
	_rules = rules
	_charge_time = float(rules.get("charge", 1.1))
	_charge_left = _charge_time
	_size = float(rules.get("size", 1.0))
	var returns: Array = rules.get("boss_returns", [0, 0, 1])
	_boss_returns_left = int(returns[clampi(phase - 1, 0, returns.size() - 1)])


func _ready() -> void:
	Fx.smooth(self)
	add_to_group(GROUP)
	_sprite = Fx.billboard(Fx.colored_ball("return_orb_red", RED_CORE, RED), 0.9 * _size)
	add_child(_sprite)
	_halo = Fx.halo(Color(RED.r, RED.g, RED.b, 0.55), 1.9 * _size)
	add_child(_halo)
	_light = OmniLight3D.new()
	_light.light_color = RED
	_light.light_energy = 1.0
	_light.omni_range = 3.0
	add_child(_light)
	scale = Vector3.ONE * 0.2
	_play(HUM, 0.0)


func radius() -> float:
	return 0.45 * _size


## true while it still grows in front of the boss.
func charging() -> bool:
	return _charge_left > 0.0


func _physics_process(delta: float) -> void:
	if _done:
		return
	_age += delta
	_halo.scale = Vector3.ONE * (1.0 + 0.12 * sin(_age * 14.0))
	if boss == null or not is_instance_valid(boss) or not boss.alive or _age > LIFETIME:
		pop(false)
		return
	if _charge_left > 0.0:
		_charge(delta)
		return
	if _hold_left > 0.0:
		_hold_left -= delta
		return
	_pulse_left -= delta
	if _pulse_left <= 0.0:
		_pulse_left = 0.45
		_play(PULSE, -4.0)
	if _move(delta):
		return
	_catch_player_shots()
	if batted:
		_hit_enemies()
	elif player and player.is_hit_by(global_position, radius()):
		player.take_hit(boss.hit_damage(int(_rules.get("damage", 3))), "enemy:" + boss.id)
		pop(false)


## Grows in front of the boss (it stands still and shakes), then flies at the player.
func _charge(delta: float) -> void:
	_charge_left -= delta
	var to_player: Vector3 = ((player.global_position - boss.global_position) * Vector3(1, 0, 1)).normalized()
	global_position = boss.global_position + to_player * (boss.radius + radius() + 0.3) + Vector3(0, HEIGHT, 0)
	scale = Vector3.ONE * lerpf(0.2, 1.0, 1.0 - _charge_left / _charge_time)
	if _charge_left <= 0.0:
		scale = Vector3.ONE
		_fly(to_player, float(_rules.get("speed", 3.2)))
		boss.sound("boss_mirror", 0.6)


func _fly(direction: Vector3, speed: float) -> void:
	velocity = Vector3(direction.x, 0, direction.z).normalized() * speed


## Moves; at a wall the red orb bursts, the gold one bounces. true if it ended.
func _move(delta: float) -> bool:
	var from: Vector3 = global_position
	var motion: Vector3 = velocity * delta
	var query := PhysicsRayQueryParameters3D.create(from, from + motion + motion.normalized() * radius(), RoomBuilder.LAYER_WORLD | RoomBuilder.LAYER_ROCKS)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		global_position = from + motion
		return false
	var normal: Vector3 = Vector3(hit["normal"]) * Vector3(1, 0, 1)
	if batted and _bounces_left > 0 and normal.length() > 0.1:
		_bounces_left -= 1
		velocity = velocity.bounce(normal.normalized())
		global_position = Vector3(hit["position"]) + normal.normalized() * radius() + Vector3(0, HEIGHT - Vector3(hit["position"]).y, 0)
		AudioManager.play_stream_at(SoundSynth.make(BAT, "orb_bounce"), global_position, dungeon.effects, 0.7, -2.0)
		Fx.puff(dungeon.effects, global_position, "spark", 0.5)
		return false
	pop(not batted)
	return true


## A fireball of the player touching it bats it away at the angle of the hit; the fireball is
## used up. Bombs pass by.
func _catch_player_shots() -> void:
	for node: Node in get_tree().get_nodes_in_group(Projectile.GROUP):
		var shot := node as Projectile
		if shot == null or shot.is_bomb or shot.used_up():
			continue
		var offset: Vector3 = (global_position - shot.global_position) * Vector3(1, 0, 1)
		if offset.length() > radius() + shot.radius + 0.1:
			continue
		var push: Vector3 = shot.velocity * Vector3(1, 0, 1)
		shot.use_up()
		bat(offset, push)
		return


## Batted by the player: `normal` points from the fireball to the orb's middle, `push` is the
## fireball's flight. Like a billiard ball: it bounces off along the hit (the middle = straight
## back the way it came), a bit faster each time.
func bat(normal: Vector3, push: Vector3) -> void:
	var n: Vector3 = Vector3(normal.x, 0, normal.z)
	if n.length() < 0.01:
		n = push
	n = n.normalized()
	var incoming: Vector3 = velocity
	var out: Vector3 = incoming.bounce(n) if incoming.dot(n) < 0.0 else n
	if out.length() < 0.01:
		out = n
	hits += 1
	var speed: float = float(_rules.get("speed", 3.2)) * pow(float(_rules.get("speedup", 1.15)), hits)
	_fly(out, speed)
	_turn_gold()
	AudioManager.play_stream_at(SoundSynth.make(BAT, "orb_bat"), global_position, dungeon.effects, 1.0 + 0.08 * hits)
	Fx.puff(dungeon.effects, global_position, "spark", 0.8)


func _turn_gold() -> void:
	if batted:
		_bounces_left = int(_rules.get("bounces", 2))
		return
	batted = true
	_bounces_left = int(_rules.get("bounces", 2))
	_sprite.texture = Fx.colored_ball("return_orb_gold", GOLD_CORE, GOLD)
	_halo.queue_free()
	_halo = Fx.halo(Color(GOLD.r, GOLD.g, GOLD.b, 0.6), 1.9 * _size)
	add_child(_halo)
	_light.light_color = GOLD


## The gold orb: the boss takes the hit (and is dazed) unless it bats it back; helpers take
## "minion_damage".
func _hit_enemies() -> void:
	for enemy: Enemy in dungeon.get_enemies():
		if not enemy.alive or enemy.untouchable():
			continue
		var offset: Vector3 = (enemy.global_position - global_position) * Vector3(1, 0, 1)
		if offset.length() > enemy.radius + radius():
			continue
		if enemy == boss:
			if _boss_returns_left > 0 and boss.rng.randf() < _return_chance():
				_boss_returns_left -= 1
				_bat_back()
				return
			boss.take_orb_hit(boss.max_hp * float(_rules.get("boss_damage", 0.08)), velocity.normalized() * 3.0, float(_rules.get("stun", 2.5)))
			pop(false)
			return
		enemy.take_damage(float(_rules.get("minion_damage", 6.0)), velocity.normalized() * 4.0, false)
		pop(false)
		return


func _return_chance() -> float:
	var list: Array = _rules.get("return_chance", [0.0, 0.0, 0.5])
	var phase: int = boss.boss_phase()
	return float(list[clampi(phase - 1, 0, list.size() - 1)])


## Phase 3: the boss bats it back at the player (red again, faster): a short wind-up first.
func _bat_back() -> void:
	batted = false
	_sprite.texture = Fx.colored_ball("return_orb_red", RED_CORE, RED)
	_halo.queue_free()
	_halo = Fx.halo(Color(RED.r, RED.g, RED.b, 0.55), 1.9 * _size)
	add_child(_halo)
	_light.light_color = RED
	hits += 1
	var to_player: Vector3 = (player.global_position - global_position) * Vector3(1, 0, 1)
	_fly(to_player, float(_rules.get("speed", 3.2)) * pow(float(_rules.get("speedup", 1.15)), hits))
	_hold_left = RETURN_PAUSE
	boss.wobble(RETURN_PAUSE)
	boss.sound("swing", 0.8)
	AudioManager.play_stream_at(SoundSynth.make(BAT, "orb_bat"), global_position, dungeon.effects, 0.8)


## Ends with a flash. `burst`: the red orb at a wall bursts into "wall_burst" shots.
func pop(burst: bool) -> void:
	if _done:
		return
	_done = true
	if dungeon and is_inside_tree():
		Fx.puff(dungeon.effects, global_position, "return_orb_gold" if batted else "return_orb_red", 1.2 * _size)
		AudioManager.play_sound_at("explosion", global_position, dungeon.effects, 1.4)
		var count: int = int(_rules.get("wall_burst", 6))
		if burst and count > 0 and boss and is_instance_valid(boss) and boss.alive:
			var back: Vector3 = -velocity.normalized()
			for i in count:
				var angle: float = (i - (count - 1) / 2.0) * (150.0 / maxf(1.0, count - 1))
				boss.shoot_from(global_position + back * 0.4, back.rotated(Vector3.UP, deg_to_rad(angle)), {"speed": 0.8})
	queue_free()


func _play(voice: Dictionary, volume_db: float) -> void:
	if dungeon and is_inside_tree():
		AudioManager.play_stream_at(SoundSynth.make(voice, "cry"), global_position, dungeon.effects, 1.0, volume_db)
