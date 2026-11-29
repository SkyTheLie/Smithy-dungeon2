class_name DpsMeter
extends Label
## HUD, top middle: damage per second the player deals right now (all damage to enemies in the
## last `window` seconds, data/player.json dps_meter). The number takes the colour of its tier
## (Kupfer, Bronze, Eisen, Silber, Gold, Kristall: tiers), a new higher tier pops once. Dim while
## nothing is hit. Only shows; it listens to Dungeon.enemy_damaged.

const FONT_SIZE: int = 14
## How far below the top edge (under the boss bar).
const TOP: float = 36.0

## [time, amount] of every hit in the window, oldest first.
var _hits: Array[Vector2] = []
var _time: float = 0.0
var _window: float = 3.0
var _idle_alpha: float = 0.45
## [[from DPS, translated name, colour]] ascending.
var _tiers: Array[Array] = []
var _tier: int = 0
var _dps: float = 0.0


func _ready() -> void:
	name = "DpsMeter"
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_theme_font_size_override("font_size", FONT_SIZE)
	add_theme_constant_override("outline_size", 4)
	set_anchors_preset(Control.PRESET_CENTER_TOP)
	offset_left = -80.0
	offset_right = 80.0
	offset_top = TOP
	offset_bottom = TOP + 18.0
	pivot_offset = Vector2(80.0, 9.0)
	var rules: Dictionary = Content.player().get("dps_meter", {})
	_window = maxf(0.5, float(rules.get("window", 3.0)))
	_idle_alpha = float(rules.get("idle_alpha", 0.45))
	for entry: Variant in rules.get("tiers", []):
		var tier: Array = entry
		var rgb: Array = tier[2]
		_tiers.append([float(tier[0]), Language.translate(String(tier[1])), Color(float(rgb[0]), float(rgb[1]), float(rgb[2]))])
	_show()


## A hit on an enemy (Dungeon.enemy_damaged).
func add_hit(amount: float) -> void:
	if amount <= 0.0:
		return
	_hits.append(Vector2(_time, amount))
	_update()


func _process(delta: float) -> void:
	_time += delta
	if not _hits.is_empty() and _hits[0].x < _time - _window:
		_update()


## Drops hits older than the window and works out the DPS and its tier.
func _update() -> void:
	while not _hits.is_empty() and _hits[0].x < _time - _window:
		_hits.pop_front()
	var total: float = 0.0
	for hit: Vector2 in _hits:
		total += hit.y
	# A fight that just began counts over its own length (at least 1 s), not the whole window.
	var span: float = _window
	if not _hits.is_empty():
		span = clampf(_time - _hits[0].x, 1.0, _window)
	_dps = total / span if not _hits.is_empty() else 0.0
	var tier: int = tier_of(_dps)
	if tier > _tier and _dps > 0.0:
		var pop := create_tween()
		pop.tween_property(self, "scale", Vector2(1.35, 1.35), 0.08)
		pop.tween_property(self, "scale", Vector2.ONE, 0.18)
	_tier = tier
	_show()


func _show() -> void:
	if _tiers.is_empty():
		text = Language.translate("%s DPS") % PauseMenu.format_number(_dps)
		return
	var tier: Array = _tiers[_tier]
	text = "%s · %s" % [String(tier[1]), Language.translate("%s DPS") % PauseMenu.format_number(_dps)]
	add_theme_color_override("font_color", tier[2] as Color)
	modulate.a = 1.0 if _dps > 0.0 else _idle_alpha


## Index of the highest tier `dps` reaches.
func tier_of(dps: float) -> int:
	var found: int = 0
	for i in _tiers.size():
		if dps >= float(_tiers[i][0]):
			found = i
	return found


## DPS right now (tests).
func get_dps() -> float:
	return _dps


## Tier index right now (tests).
func get_tier() -> int:
	return _tier
