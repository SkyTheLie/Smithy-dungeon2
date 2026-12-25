class_name DodgeIcon
extends HBoxContainer
## HUD, under the counters: the dodge (Shift). The picture is dark while the step comes back and
## fills up from below; a short flash when it is ready again. More steps in a row show as "×2".
## Hidden with the AK-47 (Shift walks slowly there). Only shows; the rules are in Dodge / Player.

const ICON: Texture2D = preload("res://assets/sprites/skills/storm_gust.png")
const SIDE: float = 16.0
const DARK := Color(0.32, 0.32, 0.4, 0.75)
const FLASH_TIME: float = 0.25

var player: Player

var _picture: Control
var _key: Label
var _ready_before: int = 0
var _flash: float = 0.0


func _ready() -> void:
	name = "DodgeRow"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 3)
	_picture = Control.new()
	_picture.custom_minimum_size = Vector2(SIDE, SIDE)
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picture.draw.connect(_draw_picture)
	add_child(_picture)
	_key = Label.new()
	_key.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_key.add_theme_font_size_override("font_size", 12)
	_key.add_theme_constant_override("outline_size", 4)
	add_child(_key)
	refresh()


## The key and how many steps in a row (changes with settings, items).
func refresh() -> void:
	if player == null or _key == null or player.run == null:
		return
	visible = not player.is_rifle_mode()
	var charges: int = player.run.stats.dodge_charges
	_key.text = "[%s]%s" % [Controls.binding_name(Controls.DASH), " ×%d" % charges if charges > 1 else ""]


func _process(delta: float) -> void:
	if player == null or not visible:
		return
	var ready: int = player.dodge.ready
	if ready > _ready_before:
		_flash = FLASH_TIME
	_ready_before = ready
	_flash = maxf(0.0, _flash - delta)
	_key.modulate.a = 1.0 if ready > 0 else 0.5
	_picture.queue_redraw()


func _draw_picture() -> void:
	if player == null:
		return
	var whole := Rect2(Vector2.ZERO, Vector2(SIDE, SIDE))
	var texture_size: Vector2 = ICON.get_size()
	var bright := Color.WHITE.lerp(Color(2.0, 2.0, 2.0), _flash / FLASH_TIME)
	if player.dodge.can_dodge():
		_picture.draw_texture_rect(ICON, whole, false, bright)
		return
	_picture.draw_texture_rect(ICON, whole, false, DARK)
	var part: float = player.dodge.progress()
	var top: float = roundf(SIDE * (1.0 - part))
	_picture.draw_texture_rect_region(ICON, Rect2(0.0, top, SIDE, SIDE - top), Rect2(0.0, texture_size.y * top / SIDE, texture_size.x, texture_size.y * (SIDE - top) / SIDE), Color(0.75, 0.8, 0.95))
