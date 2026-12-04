class_name BloodBond
extends Node3D
## The Vampir's Blutband (BossBrain attack "blood_bond"; values: enemies.json, the boss's
## "blood_bond"). "Ich sehe dich … du siehst mich.": a red band between his eyes and the player's.
##   aim   `aim` seconds: a thin dark-red line flickers from him to the player, a low hum rises
##         (the warning); the hint shows.
##   suck  `time` seconds: the band holds only while BOTH see each other: nothing (a wall, a rock)
##         between them AND the player looks at him (within `look`, a dot of the view direction).
##         Linked: thick, pulsing red; every `tick` seconds the player loses `damage` half hearts
##         and he heals `heal` of his full life (a heartbeat thump, red drops fly to him).
##         Broken (looked away or hidden): the line turns pale and thin, nothing happens.
## The boss stands still meanwhile.

const HUM := {"wave": "sine", "freq": 70, "slide": 1.6, "length": 0.8, "noise": 0.15, "vibrato": 0.4, "rise": 0.7, "fade": 1.0}
const THUMP := {"wave": "sine", "freq": 55, "slide": 0.7, "length": 0.18, "noise": 0.1, "rise": 0.01, "fade": 3.0, "repeat": 2, "gap": 0.14, "repeat_pitch": 0.9}
const SNAP := {"wave": "noise", "freq": 1800, "slide": 0.6, "length": 0.12, "noise": 0.9, "rise": 0.01, "fade": 3.0}

var boss: Enemy
var player: Player
var dungeon: Dungeon
var _rules: Dictionary = {}
var _aim: float = 0.9
var _time: float = 4.0
var _tick: float = 1.0
var _age: float = 0.0
var _tick_left: float = 0.0
var _linked: bool = false
var _was_linked: bool = false
var _band: MeshInstance3D
var _material: StandardMaterial3D
## Hint shown once per run of the game (the first band explains how to break it).
static var _explained: bool = false


func setup(the_boss: Enemy, rules: Dictionary) -> void:
	boss = the_boss
	player = boss.player
	dungeon = boss.dungeon
	_rules = rules
	_aim = float(rules.get("aim", 0.9))
	_time = float(rules.get("time", 4.0))
	_tick = maxf(0.3, float(rules.get("tick", 1.0)))
	_tick_left = _tick * 0.5


## Seconds the whole band lasts (warning + sucking).
func total_time() -> float:
	return _aim + _time


func _ready() -> void:
	_band = MeshInstance3D.new()
	var line := BoxMesh.new()
	line.size = Vector3(1.0, 1.0, 1.0)
	_band.mesh = line
	_material = StandardMaterial3D.new()
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.albedo_color = Color(0.6, 0.05, 0.08, 0.5)
	_band.material_override = _material
	_band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_band)
	boss.wobble(_aim)
	boss.cry("attack")
	AudioManager.play_stream_at(SoundSynth.make(HUM, "blood_hum"), boss.aim_point(), dungeon.effects, 1.0, 0.0)
	if not _explained:
		_explained = true
		dungeon.message.emit("„Ich sehe dich … du siehst mich.“ Schau weg oder geh hinter einen Stein!")
	else:
		dungeon.message.emit("„Ich sehe dich … du siehst mich.“")


func _physics_process(delta: float) -> void:
	_age += delta
	if boss == null or not is_instance_valid(boss) or not boss.alive or boss.hidden_phase or _age >= _aim + _time:
		queue_free()
		return
	var from: Vector3 = boss.global_position + Vector3(0, boss.height * 0.8, 0)
	var to: Vector3 = player.global_position + Vector3(0, Player.EYE_HEIGHT - 0.2, 0)
	if _age < _aim:
		# The warning: a thin flickering line.
		_draw(from, to, 0.03, Color(0.6, 0.05, 0.08, 0.35 + 0.3 * float(sin(_age * 40.0) > 0.0)))
		return
	_linked = sees_each_other()
	if _linked != _was_linked and _age > _aim + 0.05:
		AudioManager.play_stream_at(SoundSynth.make(SNAP, "blood_snap"), from.lerp(to, 0.5), dungeon.effects, 1.4 if _linked else 0.8, -4.0)
	_was_linked = _linked
	if not _linked:
		_draw(from, to, 0.025, Color(0.9, 0.7, 0.7, 0.18))
		return
	var pulse: float = 0.5 + 0.5 * sin(_age * 12.0)
	_draw(from, to, 0.07 + 0.04 * pulse, Color(0.85, 0.05, 0.1, 0.6 + 0.3 * pulse))
	_tick_left -= delta
	if _tick_left <= 0.0:
		_tick_left = _tick
		_suck(from, to)


## true while the band holds: nothing solid between them, and the player looks at him.
func sees_each_other() -> bool:
	var from: Vector3 = boss.global_position + Vector3(0, boss.height * 0.8, 0)
	var eye: Vector3 = player.global_position + Vector3(0, Player.EYE_HEIGHT, 0)
	var query := PhysicsRayQueryParameters3D.create(from, eye, RoomBuilder.LAYER_WORLD | RoomBuilder.LAYER_ROCKS)
	if not get_world_3d().direct_space_state.intersect_ray(query).is_empty():
		return false
	var view: Vector3 = player.aim_direction() * Vector3(1, 0, 1)
	var to_boss: Vector3 = (boss.global_position - player.global_position) * Vector3(1, 0, 1)
	if view.length() < 0.01 or to_boss.length() < 0.01:
		return true
	return view.normalized().dot(to_boss.normalized()) >= float(_rules.get("look", 0.55))


## One sip: the player loses life, he heals; a heartbeat and red drops flying to him.
func _suck(from: Vector3, to: Vector3) -> void:
	var life_before: int = player.run.health + player.run.blue if player.run else 0
	player.take_hit(boss.hit_damage(int(_rules.get("damage", 1))), "enemy:" + boss.id)
	if player.run and player.run.health + player.run.blue < life_before:
		boss.hp = minf(boss.max_hp, boss.hp + boss.max_hp * float(_rules.get("heal", 0.03)))
	AudioManager.play_stream_at(SoundSynth.make(THUMP, "blood_thump"), to, dungeon.effects, 1.0, 2.0)
	# The red ball of a 1-heart shot (made first, so its kind is known to Fx).
	EnemyShot.ball_for(2)
	var drop: String = EnemyShot.ball_kind(2)
	for i in 4:
		Fx.puff(dungeon.effects, to.lerp(from, (i + 1) / 5.0), drop, 0.35)


func _draw(from: Vector3, to: Vector3, thickness: float, color: Color) -> void:
	var length: float = from.distance_to(to)
	if length < 0.1:
		_band.visible = false
		return
	_band.visible = true
	_material.albedo_color = color
	_band.global_transform = Transform3D(Basis.looking_at(to - from, Vector3.UP) * Basis.from_scale(Vector3(thickness, thickness, length)), from.lerp(to, 0.5))


## true while the band holds (tests).
func linked() -> bool:
	return _linked
