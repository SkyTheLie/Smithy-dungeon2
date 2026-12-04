class_name SoulCandles
extends Node3D
## The Totenbeschwörer's soul candles (enemies.json, the boss's "candles"). `count` candles stand
## near the corners of the room, each with a violet flame and a thin violet thread to the boss.
## While one of them burns the boss cannot be hurt (BossBrain.blocks_hit). A shot of the player
## puts a candle out (a hiss, smoke, the thread goes). The boss lights them again:
##   - `relight` seconds after the first one went out (the others still burn),
##   - `open` seconds after the last one went out (the window to hurt him).
## `warn` seconds before he does, he raises his hand (shakes, cry), the out candles flicker green
## and a rising whisper plays from each; then they flare up one by one (a whoosh each).
## When the boss dies, the candles go out for good.

const FLAME_HEIGHT: float = 0.95
const WHOOSH := {"wave": "noise", "freq": 900, "slide": 1.8, "length": 0.35, "noise": 0.9, "rise": 0.05, "fade": 2.0}
const HISS := {"wave": "noise", "freq": 3000, "slide": 0.5, "length": 0.45, "noise": 1.0, "rise": 0.01, "fade": 1.5}
const WHISPER := {"wave": "noise", "freq": 700, "slide": 1.6, "length": 0.9, "noise": 0.8, "vibrato": 0.7, "rise": 0.6, "fade": 1.0}
const FLAME_COLOR := Color(0.75, 0.45, 1.0)

var boss: Enemy
var dungeon: Dungeon
var _rules: Dictionary = {}
var _candles: Array[Candle] = []
## Seconds until the boss lights the out candles again (-1 = none out).
var _relight_left: float = -1.0
var _warned: bool = false


## One candle: wax, a violet flame, a light and the thread to the boss.
class Candle extends ShotTarget:
	var owner_set: SoulCandles
	var lit: bool = true
	var _flame: Sprite3D
	var _glow: MeshInstance3D
	var _light: OmniLight3D
	var _thread: MeshInstance3D
	var _flicker: float = 0.0

	func build() -> void:
		var wax := MeshInstance3D.new()
		var stick := CylinderMesh.new()
		stick.top_radius = 0.09
		stick.bottom_radius = 0.11
		stick.height = 0.7
		wax.mesh = stick
		wax.material_override = RoomBuilder.color_material(Color(0.82, 0.78, 0.7))
		wax.position.y = 0.35
		add_child(wax)
		var plate := MeshInstance3D.new()
		var dish := CylinderMesh.new()
		dish.top_radius = 0.22
		dish.bottom_radius = 0.25
		dish.height = 0.06
		plate.mesh = dish
		plate.material_override = RoomBuilder.color_material(Color(0.3, 0.27, 0.3))
		plate.position.y = 0.03
		add_child(plate)
		_flame = Fx.fireball(0.32)
		_flame.modulate = SoulCandles.FLAME_COLOR
		_flame.position.y = SoulCandles.FLAME_HEIGHT
		add_child(_flame)
		_glow = Fx.halo(Color(0.7, 0.4, 1.0, 0.5), 0.9)
		_glow.position.y = SoulCandles.FLAME_HEIGHT
		add_child(_glow)
		_light = OmniLight3D.new()
		_light.light_color = SoulCandles.FLAME_COLOR
		_light.light_energy = 0.9
		_light.omni_range = 3.0
		_light.position.y = SoulCandles.FLAME_HEIGHT + 0.2
		add_child(_light)
		_thread = MeshInstance3D.new()
		var line := BoxMesh.new()
		line.size = Vector3(0.03, 0.03, 1.0)
		_thread.mesh = line
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.albedo_color = Color(0.75, 0.5, 1.0, 0.45)
		_thread.material_override = material
		_thread.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_thread.top_level = true
		add_child(_thread)

	func flame_point() -> Vector3:
		return global_position + Vector3(0, SoulCandles.FLAME_HEIGHT, 0)

	func center() -> Vector3:
		return flame_point()

	func touches(at: Vector3, ball_radius: float) -> bool:
		return lit and at.distance_to(flame_point()) < 0.4 + ball_radius

	func take_shot(_damage: float, _velocity: Vector3) -> void:
		owner_set.put_out(self)

	func set_lit(on: bool) -> void:
		lit = on
		_flame.visible = on
		_glow.visible = on
		_light.visible = on
		_thread.visible = on

	## Out candles flicker green just before the boss lights them again.
	func flicker(on: bool) -> void:
		_flicker = 1.0 if on else 0.0

	## The thread from the flame to the boss's chest.
	func draw_thread(to: Vector3, time: float) -> void:
		if _flicker > 0.0 and not lit:
			_flame.visible = sin(time * 30.0) > 0.0
			_flame.modulate = Color(0.5, 1.0, 0.6)
		elif not lit:
			_flame.visible = false
		if not lit:
			return
		_flame.modulate = SoulCandles.FLAME_COLOR
		var from: Vector3 = flame_point()
		var length: float = from.distance_to(to)
		if length < 0.1:
			return
		_thread.global_transform = Transform3D(Basis.looking_at(to - from, Vector3.UP) * Basis.from_scale(Vector3(1, 1, length)), from.lerp(to, 0.5))
		(_thread.material_override as StandardMaterial3D).albedo_color.a = 0.3 + 0.15 * sin(time * 6.0 + global_position.x)


func setup(the_boss: Enemy, rules: Dictionary) -> void:
	boss = the_boss
	dungeon = boss.dungeon
	_rules = rules


func _ready() -> void:
	var rect: Rect2 = dungeon.room_rect(float(_rules.get("margin", 1.6)))
	var count: int = maxi(1, int(_rules.get("count", 4)))
	var corners: Array[Vector2] = [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
	for i in count:
		var spot: Vector2 = corners[i % corners.size()]
		if i >= corners.size():
			# More than four: in the middle of the long sides.
			spot = Vector2(rect.get_center().x, rect.position.y if i % 2 == 0 else rect.end.y)
		var candle := Candle.new()
		candle.owner_set = self
		candle.build()
		add_child(candle)
		candle.global_position = Vector3(spot.x, 0.0, spot.y)
		_candles.append(candle)
		AudioManager.play_stream_at(SoundSynth.make(WHOOSH, "candle_whoosh"), candle.flame_point(), dungeon.effects, randf_range(0.9, 1.1), -4.0)


## true while at least one candle burns (the boss cannot be hurt).
func any_lit() -> bool:
	for candle: Candle in _candles:
		if candle.lit:
			return true
	return false


func lit_count() -> int:
	var count: int = 0
	for candle: Candle in _candles:
		if candle.lit:
			count += 1
	return count


## A shot put `candle` out.
func put_out(candle: Candle) -> void:
	if not candle.lit:
		return
	candle.set_lit(false)
	AudioManager.play_stream_at(SoundSynth.make(HISS, "candle_hiss"), candle.flame_point(), dungeon.effects, randf_range(0.9, 1.1), 0.0)
	Fx.puff(dungeon.effects, candle.flame_point(), "dust", 0.7)
	if not any_lit():
		# The last one: a fresh window to hurt him.
		_relight_left = float(_rules.get("open", 6.0))
		_warned = false
		AudioManager.play_sound_at("unlock", boss.aim_point(), dungeon.effects, 0.6)
		if dungeon:
			dungeon.message.emit("Alle Kerzen aus! Jetzt ist er verwundbar!")
	elif _relight_left < 0.0:
		_relight_left = float(_rules.get("relight", 9.0))
		_warned = false


func _physics_process(delta: float) -> void:
	if boss == null or not is_instance_valid(boss) or not boss.alive:
		_go_out()
		return
	var time: float = boss.age()
	for candle: Candle in _candles:
		candle.draw_thread(boss.aim_point(), time)
	if _relight_left < 0.0:
		return
	_relight_left -= delta
	var warn: float = float(_rules.get("warn", 1.2))
	if not _warned and _relight_left <= warn:
		_warned = true
		boss.wobble(warn)
		boss.cry("attack")
		for candle: Candle in _candles:
			if not candle.lit:
				candle.flicker(true)
				AudioManager.play_stream_at(SoundSynth.make(WHISPER, "candle_whisper"), candle.flame_point(), dungeon.effects, randf_range(0.9, 1.1), -3.0)
	if _relight_left <= 0.0:
		_relight_left = -1.0
		_relight()


## The boss lights every out candle again (a whoosh each, a puff of violet sparks).
func _relight() -> void:
	for candle: Candle in _candles:
		candle.flicker(false)
		if candle.lit:
			continue
		candle.set_lit(true)
		AudioManager.play_stream_at(SoundSynth.make(WHOOSH, "candle_whoosh"), candle.flame_point(), dungeon.effects, randf_range(0.9, 1.1), 0.0)
		Fx.puff(dungeon.effects, candle.flame_point(), "enemy", 0.8)


## The boss is gone: all candles go out, then they are taken away.
func _go_out() -> void:
	for candle: Candle in _candles:
		if candle.lit:
			Fx.puff(dungeon.effects, candle.flame_point(), "dust", 0.6)
	queue_free()


## Seconds until he lights them again (-1 = none out), for tests.
func relight_left() -> float:
	return _relight_left
