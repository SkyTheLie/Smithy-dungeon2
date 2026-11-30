class_name DpsMeter
extends Control
## HUD, top middle: the highest damage per second of the current fight (data/player.json
## dps_meter). Every hit (Dungeon.enemy_damaged) adds to a rolling DPS over the last `window`
## seconds; the meter keeps the highest value of the fight and drops to 0 when nothing was hit for
## `reset_after` seconds. The value picks a tier (Kupfer ... Kristall); every tier looks wilder
## (size, glow, wave, shine, shake, sparks, rainbow) and reaching a higher tier plays its sound
## and bursts. Only shows; draws its text itself, character by character.

## How far below the top edge (under the boss bar).
const TOP: float = 34.0
const WIDTH: float = 260.0
const HEIGHT: float = 44.0
const NAME_SIZE: int = 8
## Most sparks alive at once.
const SPARK_POOL: int = 96

## [time, amount] of every hit in the window, oldest first.
var _hits: Array[Vector2] = []
var _time: float = 0.0
var _last_hit: float = -100.0
var _window: float = 3.0
var _reset_after: float = 1.5
var _idle_alpha: float = 0.45
## One Dictionary per tier, ascending (from data, colour already a Color, name translated).
var _tiers: Array[Dictionary] = []
var _tier: int = 0
## Highest rolling DPS of this fight (what the meter stands for).
var _peak: float = 0.0
## The number on screen counts up to _peak.
var _shown: float = 0.0
var _text: String = ""
var _char_x: PackedFloat32Array = PackedFloat32Array()
var _text_width: float = 0.0
var _font: Font
## Effects that fade: tier-up flash, tier-up pop, small bump per hit.
var _flash: float = 0.0
var _pop: float = 0.0
var _bump: float = 0.0
var _shake: Vector2 = Vector2.ZERO
var _spark_carry: float = 0.0
var _spark_pos: PackedVector2Array = PackedVector2Array()
var _spark_vel: PackedVector2Array = PackedVector2Array()
var _spark_life: PackedFloat32Array = PackedFloat32Array()
var _spark_max: PackedFloat32Array = PackedFloat32Array()
var _spark_hue: PackedFloat32Array = PackedFloat32Array()


func _ready() -> void:
	name = "DpsMeter"
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_CENTER_TOP)
	offset_left = -WIDTH / 2.0
	offset_right = WIDTH / 2.0
	offset_top = TOP
	offset_bottom = TOP + HEIGHT
	_font = get_theme_font("font", "Label")
	var rules: Dictionary = Content.player().get("dps_meter", {})
	_window = maxf(0.5, float(rules.get("window", 3.0)))
	_reset_after = maxf(0.1, float(rules.get("reset_after", 1.5)))
	_idle_alpha = float(rules.get("idle_alpha", 0.45))
	for entry: Variant in rules.get("tiers", []):
		var tier: Dictionary = (entry as Dictionary).duplicate()
		var rgb: Array = tier.get("color", [1, 1, 1])
		tier["color"] = Color(float(rgb[0]), float(rgb[1]), float(rgb[2]))
		tier["name"] = Language.translate(String(tier.get("name", "")))
		_tiers.append(tier)
	_spark_pos.resize(SPARK_POOL)
	_spark_vel.resize(SPARK_POOL)
	_spark_life.resize(SPARK_POOL)
	_spark_max.resize(SPARK_POOL)
	_spark_hue.resize(SPARK_POOL)
	_set_text()


## A hit on an enemy (Dungeon.enemy_damaged).
func add_hit(amount: float) -> void:
	if amount <= 0.0:
		return
	_hits.append(Vector2(_time, amount))
	_last_hit = _time
	while not _hits.is_empty() and _hits[0].x < _time - _window:
		_hits.pop_front()
	var total: float = 0.0
	for hit: Vector2 in _hits:
		total += hit.y
	# A fight that just began counts over its own length (at least 1 s), not the whole window.
	var span: float = clampf(_time - _hits[0].x, 1.0, _window)
	_peak = maxf(_peak, total / span)
	var tier: int = tier_of(_peak)
	if tier > _tier:
		_tier_up(tier)
	_tier = tier
	_bump = minf(_bump + 0.04 + 0.015 * _tier, 0.22)


func _process(delta: float) -> void:
	_time += delta
	if _peak > 0.0 and _time - _last_hit >= _reset_after:
		_reset()
	# The number counts up quickly to the peak.
	if _shown != _peak:
		_shown = move_toward(_shown, _peak, maxf(absf(_peak - _shown) * 8.0, 20.0) * delta)
		_set_text()
	_flash = maxf(0.0, _flash - delta * 2.5)
	_pop = maxf(0.0, _pop - delta * 3.0)
	_bump = maxf(0.0, _bump - delta * 1.2)
	var fx: Dictionary = _fx()
	var shake: float = float(fx.get("shake", 0.0)) if _peak > 0.0 else 0.0
	shake += _pop * 3.0
	_shake = Vector2(randf_range(-shake, shake), randf_range(-shake, shake))
	if _peak > 0.0:
		_spark_carry += float(fx.get("sparks", 0.0)) * delta
		while _spark_carry >= 1.0:
			_spark_carry -= 1.0
			_spawn_spark(false)
	_move_sparks(delta)
	queue_redraw()


func _draw() -> void:
	if _tiers.is_empty() or _font == null:
		return
	var fx: Dictionary = _fx()
	var active: bool = _peak > 0.0
	var alpha: float = 1.0 if active else _idle_alpha
	var base: Color = fx.get("color", Color.WHITE)
	var size_px: int = int(fx.get("size", 14)) if active else int(_tiers[0].get("size", 14))
	var wave: float = float(fx.get("wave", 0.0)) if active else 0.0
	var glow: int = int(fx.get("glow", 0)) if active else 0
	var shine: float = float(fx.get("shine", 0.0)) if active else 0.0
	var rainbow: bool = bool(fx.get("rainbow", false)) and active
	var scale_now: float = 1.0 + _pop * 0.5 + _bump
	var centre := Vector2(size.x / 2.0, 16.0)
	draw_set_transform(centre + _shake, 0.0, Vector2(scale_now, scale_now))
	var scale_text: float = float(size_px) / float(maxi(1, _base_size()))
	var left: float = -_text_width * scale_text / 2.0
	var baseline: float = float(size_px) * 0.35
	var band: float = fmod(_time * 90.0, _text_width * scale_text + 60.0) - 30.0 + left
	for i in _text.length():
		var ch: int = _text.unicode_at(i)
		var x: float = left + _char_x[i] * scale_text
		var y: float = baseline + sin(_time * 7.0 + float(i) * 0.7) * wave
		var pos := Vector2(x, y)
		var colour: Color = base
		if rainbow:
			colour = Color.from_hsv(fmod(_time * 0.35 + float(i) * 0.07, 1.0), 0.45, 1.0)
		var shine_part: float = clampf(1.0 - absf(x - band) / 14.0, 0.0, 1.0) * shine
		colour = colour.lerp(Color.WHITE, clampf(shine_part + _flash * 0.8, 0.0, 1.0))
		colour.a = alpha
		# Soft glow: wide, faint outlines in the tier colour, the widest first.
		for g in range(glow, 0, -1):
			var halo: Color = (base if not rainbow else colour).lightened(0.2)
			halo.a = alpha * (0.10 + 0.05 * _flash)
			draw_char_outline(_font, pos, String.chr(ch), size_px, 3 + g * 3, halo)
		var dark: Color = base.darkened(0.75)
		dark.a = alpha
		draw_char_outline(_font, pos, String.chr(ch), size_px, 4, dark)
		draw_char(_font, pos, String.chr(ch), size_px, colour)
	# Tier name small below the number.
	var tier_name: String = String(fx.get("name", ""))
	var name_w: float = _font.get_string_size(tier_name, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_SIZE).x
	var name_pos := Vector2(-name_w / 2.0, baseline + float(size_px) * 0.55 + 6.0)
	var name_colour: Color = base.lerp(Color.WHITE, _flash * 0.6)
	name_colour.a = alpha * 0.9
	var name_dark: Color = base.darkened(0.75)
	name_dark.a = alpha
	draw_string_outline(_font, name_pos, tier_name, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_SIZE, 3, name_dark)
	draw_string(_font, name_pos, tier_name, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_SIZE, name_colour)
	draw_set_transform(centre, 0.0, Vector2.ONE)
	# Sparks: small squares that fly up and fade.
	for s in SPARK_POOL:
		if _spark_life[s] <= 0.0:
			continue
		var life: float = _spark_life[s] / _spark_max[s]
		var spark: Color = base.lightened(0.4) if _spark_hue[s] < 0.0 else Color.from_hsv(_spark_hue[s], 0.5, 1.0)
		spark.a = life
		var px: float = 1.0 + roundf(life * 1.5)
		draw_rect(Rect2(_spark_pos[s] - Vector2(px, px) / 2.0, Vector2(px, px)), spark)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## A new, higher tier: its sound, a flash, a pop and a burst of sparks.
func _tier_up(tier: int) -> void:
	var fx: Dictionary = _tiers[tier]
	for entry: Variant in fx.get("sounds", []):
		var sound: Array = entry
		AudioManager.play_sound(String(sound[0]), float(sound[1]) if sound.size() > 1 else 1.0)
	_flash = 1.0
	_pop = 0.5 + 0.08 * tier
	for i in int(fx.get("burst", 0)):
		_spawn_spark(true)


## No hit for reset_after seconds: the fight is over, back to 0.
func _reset() -> void:
	_hits.clear()
	_peak = 0.0
	_shown = 0.0
	_tier = 0
	_bump = 0.0
	_set_text()


func _set_text() -> void:
	var value: String = str(roundi(_shown)) if _shown >= 10.0 or _shown == 0.0 else PauseMenu.format_number(_shown)
	var new_text: String = Language.translate("%s DPS") % value
	if new_text == _text:
		return
	_text = new_text
	# Measure each character once, here (not in _draw).
	_char_x.resize(_text.length())
	var x: float = 0.0
	for i in _text.length():
		_char_x[i] = x
		if _font != null:
			x += _font.get_string_size(_text.substr(i, 1), HORIZONTAL_ALIGNMENT_LEFT, -1, _base_size()).x
	_text_width = x


func _spawn_spark(burst: bool) -> void:
	for s in SPARK_POOL:
		if _spark_life[s] > 0.0:
			continue
		var fx: Dictionary = _fx()
		var scale_text: float = float(fx.get("size", 14)) / float(maxi(1, _base_size()))
		var half: float = _text_width * scale_text / 2.0
		_spark_pos[s] = Vector2(randf_range(-half, half), randf_range(-6.0, 6.0))
		if burst:
			var angle: float = randf() * TAU
			_spark_vel[s] = Vector2(cos(angle), sin(angle)) * randf_range(40.0, 110.0)
		else:
			_spark_vel[s] = Vector2(randf_range(-10.0, 10.0), randf_range(-35.0, -15.0))
		_spark_max[s] = randf_range(0.5, 1.1)
		_spark_life[s] = _spark_max[s]
		_spark_hue[s] = randf() if bool(fx.get("rainbow", false)) else -1.0
		return


func _move_sparks(delta: float) -> void:
	for s in SPARK_POOL:
		if _spark_life[s] <= 0.0:
			continue
		_spark_life[s] -= delta
		_spark_pos[s] += _spark_vel[s] * delta
		_spark_vel[s] *= 1.0 - minf(1.0, delta * 2.5)


## Size the characters are measured at (the first tier's size).
func _base_size() -> int:
	return int(_tiers[0].get("size", 14)) if not _tiers.is_empty() else 14


## The tier right now (its look).
func _fx() -> Dictionary:
	return _tiers[_tier] if not _tiers.is_empty() else {}


## Index of the highest tier `dps` reaches.
func tier_of(dps: float) -> int:
	var found: int = 0
	for i in _tiers.size():
		if dps >= float(_tiers[i].get("from", 0.0)):
			found = i
	return found


## Highest DPS of this fight (tests).
func get_dps() -> float:
	return _peak


## Tier index right now (tests).
func get_tier() -> int:
	return _tier


## What the meter shows (tests).
func get_text() -> String:
	return "%s · %s" % [String(_fx().get("name", "")), _text]


## Colour of the tier right now (tests).
func get_colour() -> Color:
	return _fx().get("color", Color.WHITE)


## How see-through the meter is right now: idle_alpha without a fight (tests).
func get_alpha() -> float:
	return 1.0 if _peak > 0.0 else _idle_alpha
