class_name Enemy
extends CharacterBody3D
## A monster: a flat Smithy battle sprite standing in the 3D room (billboard, always turned to the
## camera, looks left by default and is mirrored when it walks to the right of the screen).
## Values and behaviour come from data/enemies.json ("ai"):
##   lurk     stands still for "wake" seconds (or until hit / the player comes close), then
##            walks slowly towards the player (the rats)
##   chase    runs straight at the player          fly     flutters towards the player, over rocks
##   hop      jumps at the player in bursts         shooter keeps its distance and shoots orbs
##   guard    shield bearers (front_guard): keep their distance and circle, then wind up, ram
##            straight at where the player stood, and stand still afterwards without turning,
##            so the player can get behind them
##   boss     its own attacks (BossBrain)
##   charger, turret, wall, bouncer, spawner, shell: see EnemyMoves (each its own pattern)
## "pattern" (shooter, turret, wall, shell): how it shoots (shoot_pattern): aimed (a fan of "spray"
##    at the player), fan3, cross (+), diagonal (x), star (both), alternate (+ then x), ring.
## "tint": [r, g, b] colours the picture (one picture, several enemies).
## "death_shots": a pattern it shoots when it dies; "death_spawn": [id, count] = it bursts into
##    these; "death_blast": {"radius", "damage"} = it explodes (hurts the player and enemies near).
## "revive": {"time", "times", "down_life", "stand_life"}: when its life is gone it collapses first;
##    hit the body again while it lies there (it has "down_life" of its life left), else it stands
##    up again after "time" seconds with "stand_life" (default 0.5) of its full life. "times" = how
##    often (0 = every time: undead only stay down when their body is destroyed).
## "burrow" "shots": a pattern it shoots when it comes up.
## "invisible": {"every": [min, max], "duration", "hit_reveal", "whisper": voice}: every few
##    seconds it fades out (ghosts): no picture, ring or map dot, but it still moves and can be
##    hit (a hit shows it for "hit_reveal" seconds). Unseen it does not attack (no touch, no
##    shots); it whispers from where it is, and shimmers just before it shows again.
## "leap": {"every", "range", "height"}: crouches, then jumps high at the player and lands on them.
## "burrow": {"every", "time"}: digs into the floor (cannot be hit), a red mark shows where it
##    will come up (under the player), then it bursts out there.
## "front_guard": true: a shield in front; hits from the front do nothing, only from the side and
##    behind. It turns slowly, so the player can run around it.
## "cries": animal sounds (SoundSynth voices, plus "volume" in dB): idle (now and then, "every"
##    [min, max] seconds), wake (a lurker wakes up), near (the player comes within "range", at
##    most every "cooldown" seconds), attack (just BEFORE an attack: leap crouch, shooter, shield
##    ram, boss attack), so the player hears what is coming. Further away = quieter.
## Touching the player hurts them by "damage" half hearts.
## Hits of the player can add effects (Enemy.afflict, numbers in data/player.json "effects"):
## burn (orange) and poison (green) hurt over time, slow (blue) slows it, freeze (white) stops it,
## fear makes it run away, daze makes it stagger around. With "thorns" touching the player hurts it.

signal died(enemy: Enemy)
## A boss entered phase 2 or 3 (BossBrain), after its roar started (DragonHoard reacts).
signal phase_entered(phase: int)

const FRAMES: int = 6
const FRAME_SIZE: int = 48
const WALK_FPS: float = 8.0
const DEATH_FPS: float = 10.0
## Hit flash: the picture is all white for this long after a hit (then the red tint of _flash).
const HIT_WHITE: float = 0.05
const SPRITE_SHADER: Shader = preload("res://scenes/actors/enemy_sprite.gdshader")
const SEPARATION: float = 0.8
const CONFUSED_TIME: float = 2.5
const FLY_HEIGHT: float = 0.7
const ATTACK_PAUSE: float = 2.4
## Seconds between two burn damage ticks.
const BURN_TICK: float = 0.5
## "guard": seconds of holding back, winding up, ramming, standing still after it.
const GUARD_HOLD: float = 2.2
const GUARD_WINDUP: float = 0.55
const GUARD_RAM: float = 0.75
const GUARD_RECOVER: float = 1.7
const GUARD_DISTANCE: float = 4.0
## Thin ring on the floor around the body (Fx.ring).
const RING_COLOR := Color(1.0, 0.55, 0.1, 0.85)
## The filled quarter of the ring that shows where it looks (Fx.facing_wedge).
const WEDGE_COLOR := Color(1.0, 0.55, 0.1, 0.62)
## How fast the look direction follows the walking direction (radians per second).
const LOOK_TURN_SPEED: float = 7.0
## Shooters: the attack cry starts this many seconds before the shot.
const ATTACK_CUE_LEAD: float = 0.45
## Idle cries of all enemies together at most this often (a room full of rats is not a choir).
const IDLE_GAP_MS: int = 700
## A hit this strong is the boss taking its helpers along (Dungeon): no death tricks then.
const FORCED_DAMAGE: float = 9000.0

## When the last idle cry of any enemy was played.
static var _last_idle_ms: int = -IDLE_GAP_MS

var id: String = ""
var data: Dictionary = {}
var hp: float = 1.0
var max_hp: float = 1.0
var alive: bool = true
var radius: float = 0.4
var height: float = 1.2
var is_boss: bool = false
## A leader (mini boss in the middle of a floor, floors.json "mini_boss"): bigger, golden, more life.
var is_leader: bool = false
## Does not walk at all (the end boss on the dais of the Räderkluft, GearChasm).
var pinned: bool = false
## Hits bounce off (a closed shell). Set by EnemyMoves.
var armored: bool = false

var dungeon: Dungeon
var player: Player

var _ai: String = "chase"
var _speed: float = 2.0
var _sprite: Sprite3D
## Thin orange ring on the floor: how big the body is (the hit radius).
var _ring: MeshInstance3D
## The quarter of the ring towards look_direction(): is the player in front or behind it?
var _wedge: MeshInstance3D
## Where it looks on the floor: where it walks (turning smoothly); standing, at the player.
## Shield bearers (front_guard) use their shield direction (_facing).
var _look: Vector3 = Vector3.FORWARD
var _walk: Texture2D
var _idle: Texture2D
## Size of one picture in the sheets (data "frame" [width, height], default 48 x 48).
var _frame_w: int = FRAME_SIZE
var _frame_h: int = FRAME_SIZE
## Attack pictures (data "attack_sheets": attack -> suffix, e.g. "spray": "breath" =
## <sprite>_breath.png), shown while a boss does that attack (show_attack / end_attack).
var _attack_sheets: Dictionary[String, Texture2D] = {}
var _death: Texture2D
var _anim_time: float = 0.0
var _wake_left: float = 0.0
var _awake: bool = true
var _push: Vector3 = Vector3.ZERO
var _flash: float = 0.0
## Seconds of the white hit flash left; the sprite's own material (enemy_sprite.gdshader).
var _white_left: float = 0.0
var _material: ShaderMaterial
var _confused: float = 0.0
var _timer: float = 0.0
var _hop_phase: bool = false
## Boss: index into "attacks", current attack and its time left.
var _attack_index: int = 0
var _attack: String = ""
var _attack_left: float = 0.0
var _dash_dir: Vector3 = Vector3.ZERO
var _rng := RandomNumberGenerator.new()
## The boss's random numbers (BossBrain).
var rng: RandomNumberGenerator:
	get:
		return _rng
## Bosses: underground / invisible (cannot be hit), mirror shield up, dazed (double damage).
var hidden_phase: bool = false
## "invisible": faded out right now (see is_unseen: a hit shows it for a moment).
var invisible: bool = false
var _invis_wait: float = -1.0
var _invis_left: float = 0.0
var _reveal_left: float = 0.0
var _whisper_wait: float = 0.0
var reflecting: bool = false
var stun_left: float = 0.0
var _brain: BossBrain = null
## The newer ai kinds (EnemyMoves.KINDS).
var _moves: EnemyMoves = null
## The colour of the picture ("tint"), white without.
var _base_color: Color = Color.WHITE
## Its own "tint" (or white); boss phases colour it on top.
var _own_tint: Color = Color.WHITE
## "revive": seconds before standing up when it twitches and groans; colour of the glow under it.
const RISE_WARNING: float = 0.8
## "invisible": seconds before showing again when it shimmers (the warning).
const INVISIBLE_SHIMMER: float = 0.5
const RISE_COLOR := Color(0.45, 1.0, 0.55, 0.45)
## Warnings before an attack: shaking, swelling up (seconds left).
var _wobble_left: float = 0.0
var _swell_left: float = 0.0
## "revive": lying on the floor (seconds left), how often it went down already.
var _downed_left: float = 0.0
## true if it died lying on the ground (an undead finished off), for Dungeon.
var finished_on_ground: bool = false
## A hit of its own orb is being dealt (gets through the "orb_guard").
var _orb_through: bool = false
## The shimmering shield around a boss with "orb_guard" while it holds.
var _guard_bubble: MeshInstance3D
var _downs: int = 0
## "revive": the glow under the body that grows until it stands up; the groan before it did.
var _rise_glow: MeshInstance3D
var _groaned: bool = false
## "alternate" pattern: cross or diagonal next.
var _pattern_flip: bool = false
## Killed by the boss's death (no death effects then).
var _forced: bool = false
var _last_hit: float = 0.0
## "leap" enemies: time to the next jump, crouch / air time left, landing spot, height now.
var _leap_wait: float = 2.0
var _crouch_left: float = 0.0
var _air_left: float = 0.0
var _air_time: float = 0.6
var _leap_from: Vector3 = Vector3.ZERO
var _leap_to: Vector3 = Vector3.ZERO
var _jump_y: float = 0.0
## "burrow": time to the next dig, time underground left, where it comes up.
var _burrow_wait: float = 3.0
var _under_left: float = 0.0
var _rise_at: Vector3 = Vector3.ZERO
var _marked: bool = false
## Where it looks (front_guard turns slowly towards the player).
var _facing: Vector3 = Vector3.FORWARD
var _facing_set: bool = false
## "guard": 0 hold, 1 wind-up, 2 ram, 3 recover; time left; direction of the ram.
var _guard_step: int = 0
var _guard_left: float = GUARD_HOLD
var _ram_dir: Vector3 = Vector3.ZERO
var _burn_left: float = 0.0
var _burn_per_second: float = 0.0
var _burn_tick: float = 0.0
var _slow_left: float = 0.0
var _poison_left: float = 0.0
## Bleeding: stacks (each hit with "bleed" adds one, up to bleed_max), damage per stack.
var _bleed_left: float = 0.0
var _bleed_stacks: int = 0
var _bleed_per_stack: float = 0.0
var _poison_per_second: float = 0.0
var _freeze_left: float = 0.0
var _daze_left: float = 0.0
var _daze_dir: Vector3 = Vector3.ZERO
var _thorns_wait: float = 0.0
## "cries": time to the next idle cry, to the next near cry; shooter cry already played.
var _idle_wait: float = 0.0
var _near_wait: float = 0.0
var _cued: bool = false


func setup(enemy_id: String, the_dungeon: Dungeon, the_player: Player, rng_seed: int) -> void:
	id = enemy_id
	data = Content.enemy(enemy_id)
	dungeon = the_dungeon
	player = the_player
	_rng.seed = rng_seed
	# Deeper floors of a theme: more life (data/floors.json "hp_mult").
	max_hp = float(data.get("hp", 3)) * float(dungeon.floor_data.get("hp_mult", 1.0))
	hp = max_hp
	radius = float(data.get("radius", 0.4))
	height = float(data.get("height", 1.2))
	_ai = String(data.get("ai", "chase"))
	_speed = float(data.get("speed", 2.0))
	is_boss = _ai == "boss"
	if is_boss:
		_brain = BossBrain.new(self)
	if EnemyMoves.KINDS.has(_ai):
		_moves = EnemyMoves.new(self)
	var tint: Array = data.get("tint", [])
	if tint.size() >= 3:
		_base_color = Color(float(tint[0]), float(tint[1]), float(tint[2]))
	_own_tint = _base_color
	if _ai == "lurk":
		var wake: Array = data.get("wake", [1.0, 3.0])
		_wake_left = _rng.randf_range(float(wake[0]), float(wake[1]))
		_awake = false
	_timer = _rng.randf_range(0.5, float(data.get("fire_interval", ATTACK_PAUSE)))
	# Not all at once when the room starts (own random numbers stay untouched).
	_idle_wait = randf_range(0.8, 4.0)


## Makes this enemy a leader (call after setup, before it enters the tree): floors.json
## "mini_boss" hp_mult, size, speed_mult, tint.
func make_leader(rules: Dictionary) -> void:
	is_leader = true
	max_hp *= float(rules.get("hp_mult", 4.0))
	hp = max_hp
	var size: float = float(rules.get("size", 1.35))
	height *= size
	radius *= size
	_speed *= float(rules.get("speed_mult", 1.0))
	var tint: Array = rules.get("tint", [])
	if tint.size() >= 3:
		_base_color = Color(float(tint[0]), float(tint[1]), float(tint[2]))
	_own_tint = _base_color


func _ready() -> void:
	collision_layer = RoomBuilder.LAYER_ENEMIES
	collision_mask = RoomBuilder.LAYER_WORLD if _ai == "fly" else RoomBuilder.LAYER_WORLD | RoomBuilder.LAYER_ROCKS
	if _moves and _moves.places_itself():
		collision_mask = 0
	var shape := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = radius * 0.8
	cylinder.height = 1.0
	shape.shape = cylinder
	shape.position.y = 0.5
	add_child(shape)
	var base: String = String(data.get("sprite", ""))
	var frame_size: Array = data.get("frame", [FRAME_SIZE, FRAME_SIZE])
	_frame_w = maxi(1, int(frame_size[0]))
	_frame_h = maxi(1, int(frame_size[-1]))
	var sheets: Dictionary = data.get("attack_sheets", {})
	for attack: String in sheets:
		var path: String = "%s_%s.png" % [base, sheets[attack]]
		if ResourceLoader.exists(path):
			_attack_sheets[attack] = load(path) as Texture2D
	# data "walk": another walk sheet (<sprite>_<walk>.png), e.g. the lich's one-row battle sheet.
	_walk = load("%s_%s.png" % [base, String(data.get("walk", "walk"))]) as Texture2D
	_idle = load(base + ".png") as Texture2D if ResourceLoader.exists(base + ".png") else _walk
	_death = load(base + "_death.png") as Texture2D if ResourceLoader.exists(base + "_death.png") else null
	_sprite = Fx.billboard(_walk if _awake else _idle, height)
	_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_sprite.pixel_size = height / float(_frame_h)
	# Own material, so a hit can paint just this enemy white (billboard is done in the shader).
	_material = ShaderMaterial.new()
	_material.shader = SPRITE_SHADER
	_sprite.material_override = _material
	_set_sheet(_walk if _awake else _idle)
	_sprite.position.y = height / 2.0 + (FLY_HEIGHT if _ai == "fly" else 0.0)
	add_child(_sprite)
	_ring = Fx.ring(self, radius, RING_COLOR)
	_wedge = Fx.facing_wedge(self, radius, WEDGE_COLOR)
	# High up on the wall: no ring on the floor.
	_ring.visible = not (_moves and _moves.places_itself())
	_wedge.visible = _ring.visible


## A boss starts `attack`: its attack picture (data "attack_sheets") plays while it lasts.
func show_attack(attack: String) -> void:
	if alive and _attack_sheets.has(attack):
		_set_sheet(_attack_sheets[attack])
		_anim_time = 0.0


## The attack is over: back to walking.
func end_attack() -> void:
	if alive and _sprite and _sprite.texture != _walk and _attack_sheets.values().has(_sprite.texture):
		_set_sheet(_walk)


## true if a ball at `point` with `ball_radius` touches this enemy.
func hits(point: Vector3, ball_radius: float) -> bool:
	if not alive or hidden_phase:
		return false
	var offset := Vector2(point.x - global_position.x, point.z - global_position.z)
	var bottom: float = global_position.y + _jump_y + (FLY_HEIGHT * 0.6 if _ai == "fly" else 0.0)
	return offset.length() < radius + ball_radius and point.y > bottom - ball_radius and point.y < bottom + height + ball_radius


## Middle of the body (homing shots aim here).
func aim_point() -> Vector3:
	return global_position + Vector3(0, height * 0.5 + (FLY_HEIGHT if _ai == "fly" else 0.0), 0)


## `push` = knockback (bosses barely move). `confuse` (bread): runs away for a while.
func take_damage(amount: float, push: Vector3, confuse: bool) -> void:
	if not alive or amount <= 0.0 or hidden_phase:
		return
	# Roaring between two phases: hits do nothing (sparks, a clank).
	if _brain and _brain.in_transition() and amount < FORCED_DAMAGE:
		sound("blocked", randf_range(0.7, 0.8))
		return
	# "orb_guard": from its guard phase only its own orb, batted back, gets through (ReturnOrb).
	if _brain and _brain.guarded() and not _orb_through and amount < FORCED_DAMAGE:
		_flash = 0.0
		sound("blocked", randf_range(1.1, 1.3))
		Fx.puff(dungeon.effects, aim_point(), "spark", 0.4)
		_brain.note_blocked()
		return
	# The boss died: its helpers go too, without their death tricks.
	_forced = amount >= FORCED_DAMAGE
	if armored and not _forced:
		_flash = 0.0
		sound("blocked", randf_range(0.9, 1.1))
		Fx.puff(dungeon.effects, aim_point(), "spark", 0.4)
		return
	# Shield in front: a hit coming against its face bounces off.
	if bool(data.get("front_guard", false)) and push.length() > 0.01 and Vector3(push.x, 0, push.z).normalized().dot(_facing) < -0.35:
		_flash = 0.0
		sound("blocked", randf_range(0.9, 1.1))
		Fx.puff(dungeon.effects, global_position + Vector3(0, height * 0.6, 0) + _facing * radius, "spark", 0.4)
		return
	if stun_left > 0.0:
		amount *= 2.0
	_last_hit = _anim_time
	if invisible:
		_reveal_left = float((data.get("invisible", {}) as Dictionary).get("hit_reveal", 0.6))
	hp -= amount
	_flash = 0.12
	_white_left = HIT_WHITE
	_material.set_shader_parameter("flash", 1.0)
	_awake = true
	_push += Vector3(push.x, 0, push.z) * (0.15 if is_boss else 1.0)
	if confuse and not is_boss:
		_confused = CONFUSED_TIME
	_voice("hit", randf_range(0.9, 1.15))
	if dungeon and not _forced:
		dungeon.on_enemy_damaged(self, amount, hp <= 0.0)
	if hp <= 0.0:
		_out_of_life()


## Its own orb, batted back by the player, hit it (ReturnOrb): `amount` gets through the guard,
## then it stands dazed for `stun` seconds (guard down, double damage).
func take_orb_hit(amount: float, push: Vector3, stun: float) -> void:
	if not alive:
		return
	_orb_through = true
	take_damage(amount, push, false)
	_orb_through = false
	if alive and _brain:
		_brain.orb_struck(stun)


## Where fire comes out of its mouth (data "mouth" = height share of the picture, default 0.62).
func mouth_point() -> Vector3:
	return global_position + Vector3(0, _jump_y + height * float(data.get("mouth", 0.62)), 0)


## The hoard dragon's glow (a child "DragonGlow", DragonHoard) climbs from the belly to the mouth
## in `time` seconds before it breathes fire. Nothing for other enemies.
func charge_glow(time: float) -> void:
	var glow: Node = get_node_or_null("DragonGlow")
	if glow:
		glow.call("charge", time)


## The picture (DragonHoard puts the glow on top of it, frame by frame).
func picture() -> Sprite3D:
	return _sprite


## Shows or hides the shield of "orb_guard" (a pale blue shimmer round the body).
func set_guard_look(on: bool) -> void:
	if _guard_bubble == null:
		if not on:
			return
		_guard_bubble = Fx.halo(Color(0.45, 0.7, 1.0, 0.4), (radius + 0.5) * 2.4)
		_guard_bubble.position.y = height * 0.5
		add_child(_guard_bubble)
	_guard_bubble.visible = on
	if on:
		_guard_bubble.scale = Vector3.ONE * (1.0 + 0.05 * sin(_anim_time * 6.0))


## A player hit with these `flags` (ShotStats.roll_flags) for `amount`: adds the effects.
func afflict(flags: Dictionary, amount: float) -> void:
	if not alive:
		return
	var effects: Dictionary = Content.player().get("effects", {})
	if flags.has("burn"):
		_burn_left = float(effects.get("burn_time", 3.0))
		_burn_per_second = maxf(_burn_per_second, amount * float(effects.get("burn_share", 0.4)))
	if flags.has("poison"):
		_poison_left = float(effects.get("poison_time", 5.0))
		_poison_per_second = maxf(_poison_per_second, amount * float(effects.get("poison_share", 0.25)))
	if flags.has("slow"):
		_slow_left = float(effects.get("slow_time", 2.0))
	if flags.has("bleed"):
		_bleed_left = float(effects.get("bleed_time", 4.0))
		_bleed_stacks = mini(_bleed_stacks + 1, int(effects.get("bleed_max", 5)))
		_bleed_per_stack = maxf(_bleed_per_stack, amount * float(effects.get("bleed_share", 0.15)))
	# Bosses are only stopped / scared for a short moment.
	var boss_factor: float = 0.3 if is_boss else 1.0
	if flags.has("freeze"):
		_freeze_left = float(effects.get("freeze_time", 1.0)) * boss_factor
	if flags.has("fear"):
		_confused = maxf(_confused, float(effects.get("fear_time", 2.5)) * boss_factor)
	if flags.has("daze"):
		_daze_left = float(effects.get("daze_time", 2.5)) * boss_factor
		_daze_dir = Vector3.FORWARD.rotated(Vector3.UP, _rng.randf() * TAU)


func is_burning() -> bool:
	return _burn_left > 0.0


func is_slowed() -> bool:
	return _slow_left > 0.0


func _update_effects(delta: float) -> void:
	_slow_left = maxf(0.0, _slow_left - delta)
	_freeze_left = maxf(0.0, _freeze_left - delta)
	_thorns_wait = maxf(0.0, _thorns_wait - delta)
	stun_left = maxf(0.0, stun_left - delta)
	if _daze_left > 0.0:
		_daze_left -= delta
		if _rng.randf() < delta * 1.5:
			_daze_dir = _daze_dir.rotated(Vector3.UP, _rng.randf_range(-2.0, 2.0))
	_burn_left = maxf(0.0, _burn_left - delta)
	_poison_left = maxf(0.0, _poison_left - delta)
	if _burn_left <= 0.0:
		_burn_per_second = 0.0
	if _poison_left <= 0.0:
		_poison_per_second = 0.0
	_bleed_left = maxf(0.0, _bleed_left - delta)
	if _bleed_left <= 0.0:
		_bleed_stacks = 0
		_bleed_per_stack = 0.0
	var bleed: float = _bleed_stacks * _bleed_per_stack
	if _burn_per_second + _poison_per_second + bleed <= 0.0:
		return
	_burn_tick -= delta
	if _burn_tick <= 0.0:
		_burn_tick = BURN_TICK
		hp -= (_burn_per_second + _poison_per_second + bleed) * BURN_TICK
		_flash = 0.06
		if hp <= 0.0:
			_out_of_life()


## front_guard enemies turn slowly (others look at the player at once).
func _turn_facing(delta: float, toward: Vector3) -> void:
	# Ramming or standing after it: the shield keeps pointing where it rammed.
	if _ai == "guard" and _guard_step >= 2:
		_facing = _ram_dir
		return
	if not bool(data.get("front_guard", false)) or not _facing_set:
		# Others look at the player at once; a guard does so when it appears.
		_facing = toward
		_facing_set = true
		return
	var angle: float = _facing.signed_angle_to(toward, Vector3.UP)
	_facing = _facing.rotated(Vector3.UP, clampf(angle, -1.6 * delta, 1.6 * delta)).normalized()


## The look direction on the floor (look_direction) and the wedge under the enemy that shows it.
func _turn_look(delta: float, move: Vector3, toward: Vector3) -> void:
	var target: Vector3 = toward
	if bool(data.get("front_guard", false)) or _ai == "guard":
		target = _facing
	elif Vector3(move.x, 0, move.z).length() > 0.2:
		target = Vector3(move.x, 0, move.z).normalized()
	target.y = 0.0
	if target.length() > 0.01:
		var angle: float = _look.signed_angle_to(target.normalized(), Vector3.UP)
		_look = _look.rotated(Vector3.UP, clampf(angle, -LOOK_TURN_SPEED * delta, LOOK_TURN_SPEED * delta)).normalized()
	_wedge.rotation.y = atan2(-_look.x, -_look.z)


## Where the enemy looks, flat on the floor (the wedge under it points there).
func look_direction() -> Vector3:
	return _look


## Shield bearer: circle at a distance, wind up, ram straight, then stand still (back open).
func _guard(delta: float, toward: Vector3, distance: float) -> Vector3:
	_guard_left -= delta
	match _guard_step:
		0:
			if _guard_left <= 0.0:
				_guard_step = 1
				_guard_left = GUARD_WINDUP
				cry("attack")
			# Keep the distance and walk around the player, shield first.
			var side: Vector3 = toward.cross(Vector3.UP) * (1.0 if sin(_anim_time * 0.6 + float(get_instance_id() % 7)) > 0.0 else -1.0)
			var keep: Vector3 = toward * clampf(distance - GUARD_DISTANCE, -1.0, 1.0)
			return (side * 0.6 + keep).normalized() * _speed * 0.6
		1:
			_flash = 0.05
			_ram_dir = toward
			if _guard_left <= 0.0:
				_guard_step = 2
				_guard_left = GUARD_RAM
				sound("dash", 0.6)
			return Vector3.ZERO
		2:
			if _guard_left <= 0.0 or is_on_wall():
				_guard_step = 3
				_guard_left = GUARD_RECOVER
				return Vector3.ZERO
			return _ram_dir * _speed * 3.5
		_:
			if _guard_left <= 0.0:
				_guard_step = 0
				_guard_left = GUARD_HOLD * _rng.randf_range(0.8, 1.3)
			return Vector3.ZERO


## The dig of "burrow" enemies; true while it is underground (it does not walk then).
func _burrowing(delta: float, distance: float) -> bool:
	var burrow: Dictionary = data.get("burrow", {})
	if burrow.is_empty():
		return false
	if _under_left > 0.0:
		_under_left -= delta
		if not _marked and _under_left < 0.8:
			_marked = true
			_rise_at = player.global_position
			mark(_rise_at, radius + 0.6, 0.8)
		if _under_left <= 0.0:
			move_to(_rise_at)
			hidden_phase = false
			collision_layer = RoomBuilder.LAYER_ENEMIES
			Fx.puff(dungeon.effects, global_position + Vector3(0, 0.3, 0), "spark", 1.0)
			sound("boss_burrow", 1.3)
			hurt_player_near(0.9)
			if burrow.has("shots"):
				shoot_pattern(String(burrow["shots"]), {})
		return true
	_burrow_wait -= delta
	if _burrow_wait <= 0.0 and _awake and distance > 2.5:
		_burrow_wait = float(burrow.get("every", 4.0)) * _rng.randf_range(0.8, 1.3)
		_under_left = float(burrow.get("time", 1.6))
		_marked = false
		hidden_phase = true
		collision_layer = 0
		Fx.puff(dungeon.effects, global_position + Vector3(0, 0.3, 0), "spark", 1.0)
		sound("boss_burrow", 1.3)
		return true
	return false


## The jump of "leap" enemies; true while crouching or in the air (it moves itself then).
func _leaping(delta: float, distance: float) -> bool:
	var leap: Dictionary = data.get("leap", {})
	if leap.is_empty():
		return false
	if _air_left > 0.0:
		_air_left -= delta
		var t: float = 1.0 - _air_left / _air_time
		var next: Vector3 = _leap_from.lerp(_leap_to, clampf(t, 0.0, 1.0))
		velocity = (next - global_position) / maxf(delta, 0.001) * Vector3(1, 0, 1)
		_jump_y = sin(PI * clampf(t, 0.0, 1.0)) * float(leap.get("height", 1.4))
		move_and_slide()
		if _air_left <= 0.0:
			_jump_y = 0.0
			Fx.puff(dungeon.effects, global_position + Vector3(0, 0.2, 0), "spark", 0.6)
		return true
	if _crouch_left > 0.0:
		_crouch_left -= delta
		_sprite.scale = Vector3(1.15, 0.75, 1.0)
		if _crouch_left <= 0.0:
			_sprite.scale = Vector3.ONE
			_leap_from = global_position
			var target: Vector3 = player.global_position
			var rect: Rect2 = room_rect(radius + 0.2)
			_leap_to = Vector3(clampf(target.x, rect.position.x, rect.end.x), 0.0, clampf(target.z, rect.position.y, rect.end.y))
			_air_time = clampf(_leap_from.distance_to(_leap_to) / 7.0, 0.35, 0.8)
			_air_left = _air_time
			sound("dash", 0.7)
		return true
	_leap_wait -= delta
	if _leap_wait <= 0.0 and _awake and distance < float(leap.get("range", 5.0)) and distance > 1.2:
		_leap_wait = float(leap.get("every", 3.0)) * _rng.randf_range(0.8, 1.2)
		_crouch_left = float(leap.get("windup", 0.35))
		cry("attack")
		return true
	return false


## The enemy's own sound (data "voice", made by SoundSynth); without one the usual sounds.
func _voice(kind: String, pitch: float) -> void:
	var voice: Dictionary = data.get("voice", {})
	if voice.is_empty():
		sound("enemy_hit" if kind == "hit" else "enemy_die", pitch)
		return
	AudioManager.play_stream_at(SoundSynth.make(voice, kind), global_position, dungeon.effects if dungeon else null, pitch, -4.0 if kind == "hit" else 0.0)


## The animal sound `kind` from "cries" (idle, wake, near, attack); nothing if it has none.
## In 3D: from where it stands, quieter further away (AudioManager.play_stream_at).
func cry(kind: String) -> void:
	var cries: Dictionary = data.get("cries", {})
	if not alive or not cries.has(kind):
		return
	var sound: Dictionary = cries[kind]
	AudioManager.play_stream_at(SoundSynth.make(sound, "cry"), global_position, dungeon.effects if dungeon else null, randf_range(0.94, 1.06), float(sound.get("volume", 0.0)))


## Idle cries now and then, the near cry when the player comes close.
func _update_cries(delta: float, distance: float) -> void:
	var cries: Dictionary = data.get("cries", {})
	if cries.is_empty() or hidden_phase or invisible:
		return
	_near_wait = maxf(0.0, _near_wait - delta)
	if cries.has("near") and _awake and _near_wait <= 0.0:
		var near: Dictionary = cries["near"]
		if distance < float(near.get("range", 2.0)):
			_near_wait = float(near.get("cooldown", 3.0))
			cry("near")
	if cries.has("idle"):
		_idle_wait -= delta
		if _idle_wait <= 0.0:
			var every: Array = (cries["idle"] as Dictionary).get("every", [3.0, 7.0])
			_idle_wait = randf_range(float(every[0]), float(every[1]))
			var now: int = Time.get_ticks_msec()
			if now - _last_idle_ms >= IDLE_GAP_MS:
				_last_idle_ms = now
				cry("idle")


## Life gone: "revive" enemies collapse first (hit them again!), the others die.
func _out_of_life() -> void:
	var revive: Dictionary = data.get("revive", {})
	var times: int = int(revive.get("times", 2))
	if not revive.is_empty() and not _forced and _downed_left <= 0.0 and (times <= 0 or _downs < times):
		_downs += 1
		_downed_left = float(revive.get("time", 3.0))
		_groaned = false
		hp = max_hp * float(revive.get("down_life", 0.3))
		sound("enemy_die", 0.7)
		_show_rise_glow()
		return
	# Hit again while lying: finished for good (unlocks count it).
	finished_on_ground = _downed_left > 0.0
	_die()


func is_downed() -> bool:
	return _downed_left > 0.0


## How long it still lies on the floor ("revive"), 0 when standing.
func downed_left() -> float:
	return _downed_left


## Lying on the floor ("revive"): the glow under it grows, shortly before standing up it twitches
## and groans (the warning), then it stands up with "stand_life" of its full life.
func _update_downed(delta: float) -> void:
	_downed_left -= delta
	var revive: Dictionary = data.get("revive", {})
	var total: float = maxf(0.1, float(revive.get("time", 3.0)))
	if _rise_glow:
		var grown: float = clampf(1.0 - _downed_left / total, 0.0, 1.0)
		_rise_glow.scale = Vector3.ONE * (0.4 + 0.8 * grown)
	if _downed_left <= RISE_WARNING and not _groaned:
		_groaned = true
		wobble(RISE_WARNING)
		_voice("die", 0.55)
		cry("wake")
	if _downed_left <= 0.0:
		_downed_left = 0.0
		hp = max_hp * float(revive.get("stand_life", 0.5))
		_hide_rise_glow()
		_voice("hit", 0.6)
		Fx.puff(dungeon.effects, aim_point(), "spark", 0.8)


## A pale green light on the floor under the body: it is not over yet.
func _show_rise_glow() -> void:
	_hide_rise_glow()
	_rise_glow = Fx.halo(RISE_COLOR, radius * 3.0)
	_rise_glow.position = Vector3(0, 0.15, 0)
	add_child(_rise_glow)


func _hide_rise_glow() -> void:
	if _rise_glow and is_instance_valid(_rise_glow):
		_rise_glow.queue_free()
	_rise_glow = null


## "invisible": hidden right now (faded out and not just shown by a hit). Map, aiming help and
## homing shots skip it.
func is_unseen() -> bool:
	return invisible and _reveal_left <= 0.0


func _update_invisible(delta: float) -> void:
	var cfg: Dictionary = data.get("invisible", {})
	if cfg.is_empty():
		return
	_reveal_left = maxf(0.0, _reveal_left - delta)
	if _downed_left > 0.0 or not _awake or _freeze_left > 0.0:
		if invisible:
			_appear(cfg)
		return
	if invisible:
		_invis_left -= delta
		_whisper_wait -= delta
		if _whisper_wait <= 0.0:
			_whisper_wait = randf_range(0.8, 1.4)
			var whisper: Dictionary = cfg.get("whisper", {})
			if not whisper.is_empty():
				AudioManager.play_stream_at(SoundSynth.make(whisper, "cry"), aim_point(), dungeon.effects if dungeon else null, randf_range(0.9, 1.1), float(whisper.get("volume", -10.0)))
		if _invis_left <= 0.0:
			_appear(cfg)
		return
	if _invis_wait < 0.0:
		_invis_wait = _next_vanish(cfg)
	_invis_wait -= delta
	if _invis_wait <= 0.0:
		invisible = true
		_invis_left = float(cfg.get("duration", 2.5))
		_whisper_wait = 0.3
		sound("boss_teleport", 1.6)
		if dungeon:
			Fx.puff(dungeon.effects, aim_point(), "ghost_puff", 0.9)


func _appear(cfg: Dictionary) -> void:
	invisible = false
	_reveal_left = 0.0
	_invis_wait = _next_vanish(cfg)
	sound("boss_teleport", 2.0)
	if dungeon:
		Fx.puff(dungeon.effects, aim_point(), "ghost_puff", 0.9)


func _next_vanish(cfg: Dictionary) -> float:
	var every: Array = cfg.get("every", [3.0, 5.0])
	return randf_range(float(every[0]), float(every[1]))


## Damage in half hearts after the dungeon's "damage_mult" (dungeons.json, floors.json): deeper
## dungeons hurt more. Never less than half a heart; 0 stays 0 (the practice rat).
func hit_damage(halves: int) -> int:
	if halves <= 0:
		return 0
	var mult: float = float(dungeon.floor_data.get("damage_mult", 1.0)) * dungeon.curse_damage_mult if dungeon else 1.0
	return maxi(1, roundi(halves * mult))


## A cursed Mysterium-Raum: this enemy moves `mult` times as fast.
func hasten(mult: float) -> void:
	_speed *= maxf(0.1, mult)


## Height above the floor of its picture (a boss jumping in an arc).
func set_jump(height_now: float) -> void:
	_jump_y = height_now


## Acid worm: a blob of acid flies in an arc to `at` (a mark shows where), lands after `time`
## seconds: hurts the player standing there (not flying) and leaves an acid puddle.
func lob_acid(at: Vector3, time: float) -> void:
	if dungeon == null:
		return
	var target := Vector3(at.x, 0.0, at.z)
	mark(target, 0.8, time)
	var blob := Fx.billboard(EnemyShot.ball_for(1), 0.5)
	dungeon.effects.add_child(blob)
	var from: Vector3 = aim_point()
	blob.global_position = from
	sound("enemy_shoot", 0.7)
	var effects: Node3D = dungeon.effects
	var fly := func(t: float) -> void:
		blob.global_position = from.lerp(target, t) + Vector3(0, sin(PI * t) * 2.2 + (1.0 - t) * 0.2, 0)
	var land := func() -> void:
		blob.queue_free()
		if not is_instance_valid(effects) or not effects.is_inside_tree():
			return
		Fx.puff(effects, target + Vector3(0, 0.2, 0), "shot_1", 1.0)
		AudioManager.play_sound_at("enemy_shoot", target, effects, 0.55)
		if player and not player.flying() and Vector2(player.global_position.x - target.x, player.global_position.z - target.z).length() < 0.9:
			player.take_hit(hit_damage(1), "enemy:" + id)
		if is_instance_valid(dungeon):
			dungeon.add_hazard("acid", target, float(data.get("acid_life", 6.0)))
	var tween := blob.create_tween()
	tween.tween_method(fly, 0.0, 1.0, time)
	tween.tween_callback(land)


## Moormutter (wall_toss): throws up to `count` helpers ("summon", an "ai": "wall" enemy) in arcs
## onto free spots of the walls (not the doors). A red mark under each spot shows where it lands,
## after `time` seconds it sticks there with a splat. Returns how many were thrown (0 = the
## helper limit is reached).
func toss_to_walls(count: int, time: float) -> int:
	if dungeon == null:
		return 0
	var free: int = mini(Dungeon.summon_max() - dungeon.helper_count(), Dungeon.MAX_ENEMIES - dungeon.enemies.size())
	count = mini(count, free)
	if count <= 0:
		return 0
	var helper_id: String = String(data.get("summon", "rat"))
	var helper: Dictionary = Content.enemy(helper_id)
	var sheet := load(String(helper.get("sprite", "")) + "_walk.png") as Texture2D
	var frame_size: Array = helper.get("frame", [48, 48])
	var worm_picture := AtlasTexture.new()
	worm_picture.atlas = sheet
	worm_picture.region = Rect2(0, 0, float(frame_size[0]), float(frame_size[1]))
	var climb: float = float(helper.get("climb", 1.2))
	var rect: Rect2 = room_rect(EnemyMoves.WALL_GAP)
	var mid: Vector2 = rect.get_center()
	var perimeter: float = 2.0 * (rect.size.x + rect.size.y)
	var effects: Node3D = dungeon.effects
	var the_dungeon: Dungeon = dungeon
	for i in count:
		# A spot along the walls, away from the middle of each wall (the doors are there).
		var spot: Vector2 = mid
		for attempt in 12:
			spot = EnemyMoves.point_along(rect, rng.randf_range(0.0, perimeter))
			if absf(spot.x - mid.x) > 1.6 and absf(spot.y - mid.y) > 1.6:
				break
		var target := Vector3(spot.x, climb, spot.y)
		var floor_spot: Vector2 = spot.lerp(mid, 0.6 / maxf(0.6, spot.distance_to(mid)))
		var land_time: float = time + 0.12 * i
		mark(Vector3(floor_spot.x, 0.0, floor_spot.y), 0.7, land_time)
		var worm := Fx.billboard(worm_picture, 0.7)
		effects.add_child(worm)
		var from: Vector3 = aim_point()
		worm.global_position = from
		sound("swing", 0.6 + 0.08 * i)
		var fly := func(t: float) -> void:
			worm.global_position = from.lerp(target, t) + Vector3(0, sin(PI * t) * 2.0, 0)
			worm.rotation.z = t * TAU * 2.0
		var land := func() -> void:
			worm.queue_free()
			if not is_instance_valid(effects) or not effects.is_inside_tree() or not is_instance_valid(the_dungeon):
				return
			Fx.puff(effects, target, "shot_1", 0.8)
			AudioManager.play_sound_at("prop_soft", target, effects, 0.7)
			the_dungeon.summon(helper_id, Vector3(target.x, 0.0, target.z))
		var tween := worm.create_tween()
		tween.tween_method(fly, 0.0, 1.0, land_time)
		tween.tween_callback(land)
	return count


## A meteor falls on `at` in `time` seconds (a red circle shows where first): hurts the player
## within 1.1 m (flying too: it comes from above), embers lie there a moment.
func drop_meteor(at: Vector3, time: float) -> void:
	if dungeon == null:
		return
	var target := Vector3(at.x, 0.0, at.z)
	var rect: Rect2 = room_rect(0.6)
	target = Vector3(clampf(target.x, rect.position.x, rect.end.x), 0.0, clampf(target.z, rect.position.y, rect.end.y))
	mark(target, 1.1, time)
	var rock := Fx.billboard(Fx.ball_texture("fire"), 0.8)
	dungeon.effects.add_child(rock)
	var top: Vector3 = target + Vector3(0.8, 7.0, 0.4)
	rock.global_position = top
	var effects: Node3D = dungeon.effects
	var fall := func(t: float) -> void:
		rock.global_position = top.lerp(target + Vector3(0, 0.3, 0), t * t)
	var hit := func() -> void:
		rock.queue_free()
		if not is_instance_valid(effects) or not effects.is_inside_tree():
			return
		Fx.explosion(effects, target, 1.1)
		AudioManager.play_sound_at("explosion", target, effects, randf_range(0.8, 0.95))
		if player and Vector2(player.global_position.x - target.x, player.global_position.z - target.z).length() < 1.1:
			player.take_hit(hit_damage(int(data.get("damage", 2))), "enemy:" + id)
		if player:
			player.shake(0.15)
		if is_instance_valid(dungeon):
			dungeon.add_hazard("embers", target, float(data.get("ember_life", 1.5)))
	AudioManager.play_sound_at("boss_teleport", target, effects, 0.5)
	var tween := rock.create_tween()
	tween.tween_method(fall, 0.0, 1.0, time)
	tween.tween_callback(hit)


## Boss phases: the colour of the new phase (multiplied onto its own tint).
func set_phase_tint(color: Color) -> void:
	_base_color = _own_tint * color


## Boss phases: roars, shakes for `time` seconds, the player's view shakes too.
func roar(time: float) -> void:
	wobble(time)
	_voice("die", 0.5)
	sound("boss_burrow", 0.55)
	if player:
		player.shake(minf(0.8, time))
	if dungeon:
		Fx.puff(dungeon.effects, aim_point(), "spark", 1.6)


## The boss's phase (1 for every other enemy).
func boss_phase() -> int:
	return _brain.phase if _brain else 1


func _die() -> void:
	alive = false
	invisible = false
	collision_layer = 0
	collision_mask = 0
	_downed_left = 0.0
	_hide_rise_glow()
	if not _forced:
		_death_tricks()
	died.emit(self)
	_voice("die", randf_range(0.9, 1.05))
	if dungeon and not _forced:
		Fx.confetti(dungeon.effects, aim_point(), 22 if is_boss else 12)
	if _death == null:
		queue_free()
		return
	_ring.visible = false
	_set_sheet(_death)
	_sprite.modulate = Color.WHITE
	_anim_time = 0.0


func _set_sheet(texture: Texture2D) -> void:
	_sprite.texture = texture
	if _material:
		_material.set_shader_parameter("sprite_texture", texture)
	_sprite.hframes = maxi(1, texture.get_width() / _frame_w)
	# A sheet with several rows (e.g. one per direction) shows only its first row; without this
	# the whole column would be squeezed into one picture.
	_sprite.vframes = maxi(1, texture.get_height() / _frame_h)
	_sprite.frame = 0


func _physics_process(delta: float) -> void:
	_anim_time += delta
	if _white_left > 0.0:
		_white_left = maxf(0.0, _white_left - delta)
		if _white_left <= 0.0:
			_material.set_shader_parameter("flash", 0.0)
	if not alive:
		var frame: int = int(_anim_time * DEATH_FPS)
		if frame >= _sprite.hframes:
			queue_free()
		else:
			_sprite.frame = frame
			_sprite.modulate.a = 1.0 - float(frame) / _sprite.hframes * 0.5
		return
	if player == null:
		return
	_flash = maxf(0.0, _flash - delta)
	_confused = maxf(0.0, _confused - delta)
	_update_effects(delta)
	if not alive:
		return
	var to_player: Vector3 = player.global_position - global_position
	to_player.y = 0.0
	var distance: float = to_player.length()
	var toward: Vector3 = to_player / maxf(distance, 0.001)
	var move := Vector3.ZERO
	_update_cries(delta, distance)
	_update_invisible(delta)
	_wobble_left = maxf(0.0, _wobble_left - delta)
	_swell_left = maxf(0.0, _swell_left - delta)
	if _downed_left > 0.0:
		_update_downed(delta)
		velocity = _push
		_push = _push.move_toward(Vector3.ZERO, 12.0 * delta)
		move_and_slide()
		global_position.y = 0.0
		_animate(Vector3.ZERO)
		return
	if _moves and _moves.places_itself():
		# On the wall: moves itself, never touches the player.
		if _freeze_left <= 0.0:
			_moves.update(delta, toward, distance)
		var before: Vector3 = global_position
		global_position = _moves.place
		_animate(global_position - before)
		return
	if not _awake:
		_wake_left -= delta
		if _wake_left <= 0.0 or distance < 1.8:
			_awake = true
			_set_sheet(_walk)
			cry("wake")
	elif _freeze_left > 0.0:
		move = Vector3.ZERO
	elif _leaping(delta, distance) or _burrowing(delta, distance):
		move = Vector3.ZERO
	elif _confused > 0.0:
		move = -toward * _speed
	elif _daze_left > 0.0:
		move = _daze_dir * _speed * 0.7
	else:
		move = _think(delta, toward, distance)
	if _slow_left > 0.0:
		move *= float((Content.player().get("effects", {}) as Dictionary).get("slow_factor", 0.5))
	move += _separation()
	if _moves and _moves.rooted():
		_push = Vector3.ZERO
	velocity = move + _push
	_push = _push.move_toward(Vector3.ZERO, 12.0 * delta)
	move_and_slide()
	if _moves:
		_moves.after_move()
	global_position.y = 0.0
	_turn_facing(delta, toward)
	_turn_look(delta, move, toward)
	_animate(move)
	# "damage" 0 (the practice rat of the guide): touching does nothing.
	if distance < radius + player.hit_radius() + 0.1 and _freeze_left <= 0.0 and not hidden_phase and not invisible and _jump_y < 1.0 and int(data.get("damage", 1)) > 0:
		var life_before: int = player.run.health + player.run.blue if player.run else 0
		player.take_hit(hit_damage(int(data.get("damage", 1))), "enemy:" + id)
		# lifesteal: the boss heals when it hurts the player.
		if player.run and (data.get("traits", []) as Array).has("lifesteal") and player.run.health + player.run.blue < life_before:
			hp = minf(max_hp, hp + max_hp * 0.08)
		# Dornen: touching the player hurts the enemy too.
		if player.run and player.run.stats.has("thorns") and _thorns_wait <= 0.0:
			_thorns_wait = 0.5
			take_damage(float((Content.player().get("effects", {}) as Dictionary).get("thorns_damage", 3.0)), -toward * 3.0, false)


## Velocity this frame, by "ai".
func _think(delta: float, toward: Vector3, distance: float) -> Vector3:
	match _ai:
		"lurk", "chase":
			return toward * _speed
		"fly":
			var wobble := Vector3(sin(_anim_time * 3.1), 0, cos(_anim_time * 2.3)) * 1.5
			return toward * _speed + wobble
		"hop":
			_timer -= delta
			if _timer <= 0.0:
				_hop_phase = not _hop_phase
				_timer = 0.45 if _hop_phase else 0.7
			return toward * _speed if _hop_phase else Vector3.ZERO
		"guard":
			return _guard(delta, toward, distance)
		"shooter":
			_timer -= delta
			if not _cued and _timer <= ATTACK_CUE_LEAD:
				_cued = true
				cry("attack")
			if _timer <= 0.0:
				_cued = false
				_timer = float(data.get("fire_interval", 2.5))
				if data.has("pattern"):
					shoot_pattern(String(data["pattern"]), {})
				else:
					_shoot_spray(int(data.get("spray", 1)), 14.0)
			var keep: float = float(data.get("keep_distance", 4.0))
			if distance < keep - 1.0:
				return -toward * _speed
			if distance > keep + 1.0:
				return toward * _speed
			return toward.cross(Vector3.UP) * _speed * 0.6 * (1.0 if sin(_anim_time * 0.7) > 0.0 else -1.0)
		"boss":
			return _brain.update(delta, toward, distance)
	if _moves:
		return _moves.update(delta, toward, distance)
	return Vector3.ZERO


## Boss: walks at the player; every few seconds the next attack from "attacks". Below half life
## the pauses get shorter.
func _shoot_spray(count: int, step_degrees: float) -> void:
	shoot_spray(count, step_degrees, {})


func _shoot(direction: Vector3) -> void:
	shoot(direction, {})


# --- Used by BossBrain (and _shoot) -----------------------------------------------------

## A shot towards `direction`. `options`: speed (factor), slows, returns, burst, size, life, homing,
## arrow (looks like an arrow), damage (half hearts).
func shoot(direction: Vector3, options: Dictionary) -> void:
	shoot_from(global_position + Vector3(0, 0.8, 0) + direction * (radius + 0.2), direction, options)


func shoot_from(at: Vector3, direction: Vector3, options: Dictionary) -> void:
	# Unseen ghosts do not attack (fair: nothing comes out of nowhere).
	if invisible:
		return
	var shot := EnemyShot.new()
	shot.velocity = direction * float(data.get("shot_speed", 4.0)) * float(options.get("speed", 1.0)) * (_brain.shot_factor() if _brain else 1.0)
	shot.player = player
	shot.slows = bool(options.get("slows", false))
	shot.burst = int(options.get("burst", 0))
	shot.size = float(options.get("size", 1.0))
	shot.homing = float(options.get("homing", 0.0))
	shot.lifetime = float(options.get("life", EnemyShot.LIFETIME))
	shot.arrow = bool(options.get("arrow", false))
	shot.damage = hit_damage(maxi(1, int(options.get("damage", 1))))
	shot.cause = "enemy:" + id
	if bool(options.get("returns", false)):
		shot.returns_to = self
	dungeon.effects.add_child(shot)
	shot.global_position = Vector3(at.x, 0.8, at.z)
	var pitch: float = EnemyShot.pitch_for(shot.damage)
	sound("enemy_shoot", randf_range(pitch - 0.1, pitch + 0.1))


## A fan of `count` shots at the player.
func shoot_spray(count: int, step_degrees: float, options: Dictionary) -> void:
	var to_player: Vector3 = (player.global_position - global_position) * Vector3(1, 0, 1)
	var forward: Vector3 = to_player.normalized()
	for i in count:
		var angle: float = (i - (count - 1) / 2.0) * step_degrees
		shoot(forward.rotated(Vector3.UP, deg_to_rad(angle)), options)


## Shots in a fixed pattern (the player learns where it is safe): aimed (a fan of "spray" at the
## player), fan3 (3 at the player), cross (+ along the room's axes), diagonal (x), star (+ and x),
## alternate (+, next time x), ring ("ring" shots all around). `options` like shoot().
func shoot_pattern(pattern: String, options: Dictionary) -> void:
	var angles: Array[float] = []
	match pattern:
		"fan3":
			shoot_spray(3, 18.0, options)
			return
		"cross":
			angles = [0.0, 90.0, 180.0, 270.0]
		"diagonal":
			angles = [45.0, 135.0, 225.0, 315.0]
		"star":
			angles = [0.0, 45.0, 90.0, 135.0, 180.0, 225.0, 270.0, 315.0]
		"alternate":
			_pattern_flip = not _pattern_flip
			# Not a ternary: it would give an untyped Array (script error on Array[float]).
			if _pattern_flip:
				angles = [0.0, 90.0, 180.0, 270.0]
			else:
				angles = [45.0, 135.0, 225.0, 315.0]
		"ring":
			var count: int = maxi(3, int(data.get("ring", 8)))
			for i in count:
				angles.append(360.0 * i / count)
		_:
			shoot_spray(maxi(1, int(data.get("spray", 1))), 14.0, options)
			return
	for angle: float in angles:
		shoot(Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(angle)), options)


## A laser (EnemyBeam) along `direction`. `options`: aim (warning seconds), fire (seconds),
## width, damage (half hearts), sweep (turning while firing, radians per second), track (the
## warning line follows the player), color (only for an intended exception; normally the colour
## comes from the damage like a shot's, EnemyShot.color_for).
func fire_beam(direction: Vector3, options: Dictionary) -> EnemyBeam:
	var beam := EnemyBeam.new()
	beam.source = self
	beam.player = player
	beam.direction = direction
	beam.aim_time = float(options.get("aim", 0.8))
	beam.fire_time = float(options.get("fire", 0.6))
	beam.width = float(options.get("width", 0.5))
	beam.damage = hit_damage(int(options.get("damage", 1)))
	beam.sweep = float(options.get("sweep", 0.0))
	beam.track = bool(options.get("track", false))
	beam.flames = bool(options.get("flames", false))
	beam.color = EnemyShot.color_for(beam.damage)
	if options.has("color"):
		beam.color = options["color"]
	dungeon.effects.add_child(beam)
	return beam


## Warning before an attack: the picture shakes for `time` seconds.
func wobble(time: float) -> void:
	_wobble_left = maxf(_wobble_left, time)


## Warning before it lets something out: the picture swells for `time` seconds.
func swell(time: float) -> void:
	_swell_left = maxf(_swell_left, time)


## A shot of the player flying at this enemy (within `reach` metres, coming closer), or null.
func incoming_shot(reach: float) -> Node3D:
	for node: Node in get_tree().get_nodes_in_group(Projectile.GROUP):
		var shot := node as Projectile
		if shot == null:
			continue
		var offset: Vector3 = (global_position - shot.global_position) * Vector3(1, 0, 1)
		var flat_velocity: Vector3 = shot.velocity * Vector3(1, 0, 1)
		if offset.length() < reach and flat_velocity.length() > 0.1 and flat_velocity.normalized().dot(offset.normalized()) > 0.8:
			return shot
	return null


## A snare (data "snare": a floors.json hazard_types kind) lands at `at` after a short red mark;
## gone after `life` seconds.
func throw_snare(at: Vector3, life: float) -> void:
	mark(at, 0.5, 0.5)
	await get_tree().create_timer(0.5, false).timeout
	if not is_inside_tree() or not alive:
		return
	dungeon.add_hazard(String(data.get("snare", "snare_thrown")), at, life)
	sound("blocked", 1.4)


## What happens when it dies (not when the boss takes its helpers with it): death_shots,
## death_blast, death_spawn. Called before `died`, so the room is never empty in between.
func _death_tricks() -> void:
	if data.has("death_shots"):
		shoot_pattern(String(data["death_shots"]), {})
	var blast: Dictionary = data.get("death_blast", {})
	if not blast.is_empty():
		dungeon.explode(global_position, float(blast.get("radius", 1.8)), float(blast.get("damage", 4.0)), true, "enemy:" + id)
	var spawn: Array = data.get("death_spawn", [])
	if spawn.size() >= 2:
		for i in int(spawn[1]):
			var offset := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / float(spawn[1])) * 0.6
			dungeon.spawn_enemy(String(spawn[0]), global_position + offset)


func speed() -> float:
	return _speed * (1.25 if is_boss and hp < max_hp * 0.5 else 1.0)


func age() -> float:
	return _anim_time


func flash(time: float) -> void:
	_flash = maxf(_flash, time)


func time_since_hit() -> float:
	return _anim_time - _last_hit


func summon_near(offset: Vector3) -> void:
	dungeon.summon(String(data.get("summon", "rat")), global_position + offset)


func summon_at(at: Vector3) -> void:
	dungeon.summon(String(data.get("summon", "rat")), at)


func room_rect(margin: float) -> Rect2:
	return dungeon.room_rect(margin)


## Jumps to `at` (kept inside the room).
func move_to(at: Vector3) -> void:
	var rect: Rect2 = room_rect(radius + 0.3)
	global_position = Vector3(clampf(at.x, rect.position.x, rect.end.x), 0.0, clampf(at.z, rect.position.y, rect.end.y))


## true right after running into a wall or rock.
func hit_wall() -> bool:
	return is_on_wall()


## A red mark on the floor (where something will land).
func mark(at: Vector3, size: float, time: float) -> void:
	Fx.marker(dungeon.effects, at, size, time)


func shake(time: float) -> void:
	player.shake(time)
	sound("explosion", 0.7)


## The player takes a hit if closer than `distance`.
func hurt_player_near(distance: float) -> void:
	var offset: Vector3 = player.global_position - global_position
	offset.y = 0.0
	if offset.length() < distance + radius:
		player.take_hit(hit_damage(int(data.get("damage", 2))), "enemy:" + id)


## A sound of this enemy: it comes from where it stands (3D, AudioManager.play_sound_at).
func sound(id: String, pitch: float = 1.0) -> void:
	AudioManager.play_sound_at(id, global_position + Vector3(0, height * 0.5, 0), dungeon.effects if dungeon else null, pitch)


## Keeps enemies of a room from standing inside each other.
func _separation() -> Vector3:
	var push := Vector3.ZERO
	for other: Enemy in dungeon.get_enemies():
		if other == self:
			continue
		var offset: Vector3 = global_position - other.global_position
		offset.y = 0.0
		var distance: float = offset.length()
		var wanted: float = (radius + other.radius) * SEPARATION
		if distance < wanted and distance > 0.001:
			push += offset / distance * (wanted - distance) * 4.0
	return push


func _animate(move: Vector3) -> void:
	if _awake and _downed_left <= 0.0:
		_sprite.frame = int(_anim_time * WALK_FPS) % _sprite.hframes
	# Warnings: shaking, swelling; lying flat while downed; a closed shell is squat.
	_sprite.position.x = randf_range(-0.05, 0.05) if _wobble_left > 0.0 else 0.0
	if _downed_left > 0.0:
		_sprite.scale = Vector3(1.2, 0.35, 1.0)
	elif _swell_left > 0.0:
		_sprite.scale = Vector3.ONE * (1.0 + 0.3 * (1.0 - _swell_left / EnemyMoves.TELEGRAPH))
	elif armored:
		_sprite.scale = Vector3(1.1, 0.7, 1.0)
	elif _crouch_left <= 0.0:
		_sprite.scale = Vector3.ONE
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera and move.length() > 0.1:
		# Sprites look left; walking to the right of the screen mirrors them.
		_sprite.flip_h = move.dot(camera.global_basis.x) > 0.0
	# Underground / invisible: no ring either.
	_ring.visible = not hidden_phase and not is_unseen()
	_wedge.visible = _ring.visible
	if is_unseen() and not hidden_phase:
		# Faded out: only a faint flicker in the air; just before it shows again it shimmers.
		var alpha: float = 0.05 + 0.04 * sin(_anim_time * 9.0)
		if _invis_left < INVISIBLE_SHIMMER:
			alpha = 0.3 + 0.15 * sin(_anim_time * 40.0)
		_sprite.modulate = Color(0.8, 0.85, 1.0, alpha)
	elif hidden_phase:
		_sprite.modulate = Color(0.6, 0.6, 0.8, 0.12 if is_boss else 0.0)
	elif reflecting:
		_sprite.modulate = Color(0.75 + sin(_anim_time * 20.0) * 0.2, 0.75, 1.0)
	elif stun_left > 0.0:
		_sprite.modulate = Color(1.0, 1.0, 0.45)
	elif _flash > 0.0:
		_sprite.modulate = Color(1, 0.35, 0.35)
	elif _confused > 0.0:
		_sprite.modulate = Color(1, 0.95, 0.5)
	elif _freeze_left > 0.0:
		_sprite.modulate = Color(0.85, 0.95, 1.0)
	elif _burn_left > 0.0:
		_sprite.modulate = Color(1, 0.65 + sin(_anim_time * 18.0) * 0.1, 0.35)
	elif _poison_left > 0.0:
		_sprite.modulate = Color(0.55, 1.0, 0.5)
	elif _bleed_stacks > 0:
		_sprite.modulate = Color(0.85, 0.3, 0.35)
	elif _slow_left > 0.0:
		_sprite.modulate = Color(0.6, 0.8, 1.0)
	elif _downed_left > 0.0:
		_sprite.modulate = _base_color.darkened(0.45)
	elif armored:
		_sprite.modulate = _base_color.darkened(0.3)
	else:
		_sprite.modulate = _base_color
	if _ai == "fly":
		_sprite.position.y = height / 2.0 + FLY_HEIGHT + sin(_anim_time * 6.0) * 0.12
	else:
		_sprite.position.y = height / 2.0 + _jump_y
