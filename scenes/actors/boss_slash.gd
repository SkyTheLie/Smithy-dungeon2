class_name BossSlash
extends Node3D
## Grimbald Eisenfaust's vertical sword stroke (BossBrain attack "slash"). Values: enemies.json,
## the boss's "slash".
##   1. Charge (`charge` seconds): he raises the sword (shakes and swells, a rising scrape from
##      him, 3D). A line on the floor runs from him through the player to the wall: the whole room,
##      however far away the player is. It follows the player; the last `lock` seconds it stays put
##      and blinks red (beep): now step aside (or dash).
##   2. The stroke: down it comes (swoosh, a boom, the screen shakes) and a tall blade of light
##      races along the line (`speed` m/s) to the wall. A player within `width` / 2 of the line
##      when it passes takes `damage` half hearts. A crack stays on the floor for a moment.
## Phase 2+: `fan_angry` more strokes at once, `fan_angle` degrees apart.

const GROUP: StringName = &"boss_slashes"
const MAX_LENGTH: float = 60.0
const LINE_HEIGHT: float = 0.04
const BLADE_HEIGHT: float = 3.2
## Seconds the crack on the floor stays after the stroke.
const CRACK_TIME: float = 0.7
const SCRAPE := {"wave": "saw", "freq": 900, "slide": 1.35, "length": 0.18, "noise": 0.45, "rough": 1, "rise": 0.4, "fade": 2.0}
const LOCK := {"wave": "square", "freq": 980, "slide": 1.0, "length": 0.07, "noise": 0.1, "repeat": 2, "gap": 0.05}
const SWOOSH := {"wave": "noise", "freq": 1300, "slide": 0.4, "length": 0.3, "noise": 1.0, "rough": 2, "rise": 0.15, "fade": 2.2}

enum State { CHARGE, STRIKE, CRACK }

var boss: Enemy
var player: Player
var dungeon: Dungeon
## Floor direction of the stroke and its length (to the wall).
var direction: Vector3 = Vector3.FORWARD
var length: float = 10.0

var _rules: Dictionary = {}
var _state: State = State.CHARGE
var _time: float = 0.0
var _charge: float = 0.9
var _lock: float = 0.35
var _width: float = 1.2
var _speed: float = 45.0
var _turn: float = 0.0
var _locked: bool = false
var _hit: bool = false
var _scrape_wait: float = 0.0
var _start: Vector3 = Vector3.ZERO
var _run: float = 0.0
var _line: MeshInstance3D
var _line_box: BoxMesh
var _line_material: StandardMaterial3D
var _blade: MeshInstance3D
var _blade_material: StandardMaterial3D


## `rules` = the boss's "slash"; `angry` (phase 2+): a shorter lock; `turn` (radians) turns this
## stroke away from the line at the player (the fan when angry).
func setup(the_boss: Enemy, rules: Dictionary, angry: bool, turn: float) -> void:
	boss = the_boss
	player = boss.player
	dungeon = boss.dungeon
	_rules = rules
	_turn = turn
	_charge = float(rules.get("charge", 0.9))
	_lock = float(rules.get("lock_angry" if angry else "lock", 0.35))
	_width = float(rules.get("width", 1.2))
	_speed = float(rules.get("speed", 45.0))


## Seconds from the start until the stroke comes down.
func strike_time() -> float:
	return _charge


## true once the stroke came down (the blade runs or the crack is left).
func struck() -> bool:
	return _state != State.CHARGE


func _ready() -> void:
	add_to_group(GROUP)
	_line_box = BoxMesh.new()
	_line_material = _material(Color(0.9, 0.9, 1.0, 0.3))
	_line = MeshInstance3D.new()
	_line.mesh = _line_box
	_line.material_override = _line_material
	_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_line)
	var blade_box := BoxMesh.new()
	blade_box.size = Vector3(0.18, BLADE_HEIGHT, 1.4)
	_blade_material = _material(Color(0.85, 0.95, 1.0, 0.85))
	_blade = MeshInstance3D.new()
	_blade.mesh = blade_box
	_blade.material_override = _blade_material
	_blade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_blade.visible = false
	add_child(_blade)
	boss.wobble(_charge)
	boss.swell(_charge)
	_aim()


func _material(colour: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = colour
	return material


func _physics_process(delta: float) -> void:
	_time += delta
	if player == null or not is_instance_valid(player):
		queue_free()
		return
	match _state:
		State.CHARGE:
			_charging(delta)
		State.STRIKE:
			_striking(delta)
		State.CRACK:
			_line_material.albedo_color.a = 0.6 * clampf(1.0 - _time / CRACK_TIME, 0.0, 1.0)
			if _time >= CRACK_TIME:
				queue_free()


## From the boss along `direction` to the first wall or rock (the whole room).
func _aim() -> void:
	var to_player: Vector3 = (player.global_position - boss.global_position) * Vector3(1, 0, 1)
	if to_player.length() > 0.05:
		direction = to_player.normalized().rotated(Vector3.UP, _turn)
	_start = boss.global_position * Vector3(1, 0, 1)
	var from: Vector3 = _start + Vector3(0, 0.5, 0)
	var query := PhysicsRayQueryParameters3D.create(from, from + direction * MAX_LENGTH, RoomBuilder.LAYER_WORLD | RoomBuilder.LAYER_ROCKS)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	length = MAX_LENGTH if hit.is_empty() else maxf(1.0, from.distance_to(Vector3(hit["position"])))
	_show_line(_width if _locked else _width * 0.35)


func _show_line(line_width: float) -> void:
	_line_box.size = Vector3(line_width, LINE_HEIGHT, length)
	_line.global_position = _start + direction * (length * 0.5) + Vector3(0, 0.03, 0)
	_line.look_at(_line.global_position + direction, Vector3.UP)


## The sword goes up: the line follows, then locks and blinks; the blade scrapes.
func _charging(delta: float) -> void:
	if boss == null or not is_instance_valid(boss) or not boss.alive:
		queue_free()
		return
	if _time < _charge - _lock:
		_aim()
	elif not _locked:
		_locked = true
		_show_line(_width)
		AudioManager.play_stream_at(SoundSynth.make(LOCK, "slash_lock"), boss.global_position + Vector3(0, 2.0, 0), dungeon.effects, 1.0, -2.0)
	_scrape_wait -= delta
	if _scrape_wait <= 0.0:
		_scrape_wait = 0.15
		# Rises while the sword goes up.
		var pitch: float = 0.8 + 0.6 * clampf(_time / _charge, 0.0, 1.0)
		AudioManager.play_stream_at(SoundSynth.make(SCRAPE, "slash_scrape"), boss.global_position + Vector3(0, 2.2, 0), dungeon.effects, pitch, -5.0)
	var blink: bool = _locked and fmod(_time * 14.0, 2.0) < 1.0
	_line_material.albedo_color = Color(1.0, 0.3, 0.25, 0.75) if blink else (Color(1.0, 0.55, 0.4, 0.5) if _locked else Color(0.9, 0.9, 1.0, 0.3))
	if _time >= _charge:
		_strike()


func _strike() -> void:
	_state = State.STRIKE
	_time = 0.0
	_run = 0.0
	_blade.visible = true
	_line_material.albedo_color = Color(0.15, 0.12, 0.1, 0.6)
	_line_box.size = Vector3(_width * 0.3, LINE_HEIGHT, length)
	boss.sound("swing", 0.6)
	boss.sound("explosion", 0.55)
	AudioManager.play_stream_at(SoundSynth.make(SWOOSH, "slash_swoosh"), boss.global_position + Vector3(0, 1.5, 0), dungeon.effects, 1.0, 2.0)
	player.shake(0.25)
	Fx.puff(dungeon.effects, _start + direction * (boss.radius + 0.3) + Vector3(0, 0.3, 0), "dust", 1.2)


## The blade of light runs along the line; whoever it passes on the line is hit.
func _striking(delta: float) -> void:
	var before: float = _run
	_run = minf(length, _run + _speed * delta)
	_blade.global_position = _start + direction * _run + Vector3(0, BLADE_HEIGHT * 0.5, 0)
	_blade.look_at(_blade.global_position + direction, Vector3.UP)
	_blade_material.albedo_color.a = 0.85 * (1.0 - 0.4 * _run / maxf(1.0, length))
	if not _hit:
		var offset: Vector3 = (player.global_position - _start) * Vector3(1, 0, 1)
		var along: float = offset.dot(direction)
		var aside: float = absf(offset.cross(direction).y)
		if along >= before - 0.5 and along <= _run + 0.5 and aside <= _width * 0.5 + player.hit_radius():
			_hit = true
			if player.invulnerable <= 0.0 and not player.is_guarded():
				var halves: int = boss.hit_damage(int(_rules.get("damage", 2))) if is_instance_valid(boss) else 2
				player.take_hit(halves, "enemy:" + (boss.id if is_instance_valid(boss) else "bandit_grimbald"))
	if _run >= length:
		Fx.puff(dungeon.effects, _start + direction * length + Vector3(0, 1.0, 0), "dust", 1.0)
		_blade.visible = false
		_state = State.CRACK
		_time = 0.0
