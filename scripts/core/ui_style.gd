class_name UiStyle
extends RefCounted
## The look of the windows (UI kit in assets/ui/kit/, built by
## assets/_reference/ui_kit/make_ui_kit.py; the theme assets/ui/theme.tres uses the same pictures).
## Code-built windows and grids take their frames from here instead of drawing flat boxes:
##   panel()  window frame (dark walnut, bronze-gold edge, studs in the corners)
##   inset()  a recessed area inside a window (lists, grids, details)
##   slot(), slot_hover(), slot_safe()  one cell of a grid (inventory, stash, Egon's table)
##   plate()  a dark red title plaque with a gold edge
##   divider()  a thin gold line with small diamonds at the ends
## Every style box is made once and kept (grids draw many cells in _draw, nothing is loaded there).
## Colours for text: GOLD (titles), TEXT, DIM (hints).

const DIR: String = "res://assets/ui/kit/"
const GOLD := Color(1.0, 0.86, 0.5)
const GOLD_BRIGHT := Color(1.0, 0.94, 0.7)
const TEXT := Color(0.95, 0.89, 0.78)
const DIM := Color(0.7, 0.64, 0.58)
const OUTLINE := Color(0.1, 0.055, 0.04)

static var _boxes: Dictionary = {}


static func panel() -> StyleBoxTexture:
	return _box("panel", 12, Vector4(8, 7, 8, 8), true)


static func panel_light() -> StyleBoxTexture:
	return _box("panel_light", 12, Vector4(6, 5, 6, 5), true)


## A gold-edged button face (a chosen tab or group).
static func button_on() -> StyleBoxTexture:
	return _box("button_on", 5, Vector4(6, 4, 6, 3), false)


static func inset() -> StyleBoxTexture:
	return _box("inset", 5, Vector4(4, 4, 4, 4), false)


static func slot() -> StyleBoxTexture:
	return _box("slot", 4, Vector4.ZERO, false)


static func slot_hover() -> StyleBoxTexture:
	return _box("slot_hover", 4, Vector4.ZERO, false)


## The slot with 3 px room inside (for buttons with a picture, so it does not touch the edge).
static func slot_padded(hover: bool = false) -> StyleBoxTexture:
	return _box("slot_hover" if hover else "slot", 4, Vector4(3, 3, 3, 3), false, "_padded")


static func slot_safe() -> StyleBoxTexture:
	return _box("slot_safe", 4, Vector4.ZERO, false)


static func plate() -> StyleBoxTexture:
	return _box("plate", 6, Vector4(7, 2, 7, 3), false)


static func divider() -> StyleBoxTexture:
	return _box("divider", 8, Vector4(0, 2, 0, 2), false)


## A thin gold line with diamonds at the ends, as a Control (for a VBox under a title).
static func divider_line(width: float = 0.0) -> Panel:
	var line := Panel.new()
	line.add_theme_stylebox_override("panel", divider())
	line.custom_minimum_size = Vector2(width, 5)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line


## A window title: gold, with a dark outline (like the scene titles).
static func title(text: String, size: int = 18) -> Label:
	var label := Label.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", GOLD)
	label.add_theme_color_override("font_outline_color", OUTLINE)
	label.add_theme_constant_override("outline_size", 4)
	return label


## A slot holding a piece of rarity colour `color`: dark inside, a 1 px edge in the colour, a
## soft glow of it inside (shop slots, hero equipment).
static func framed(color: Color) -> StyleBoxFlat:
	var key: String = "framed_" + color.to_html()
	if _boxes.has(key):
		return _boxes[key]
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.07, 0.05, 0.04).lerp(color, 0.12)
	box.border_color = color
	box.set_border_width_all(1)
	box.set_corner_radius_all(2)
	box.shadow_color = Color(color, 0.25)
	box.shadow_size = 2
	_boxes[key] = box
	return box


## Draws the grid cell picture `box` into `rect` of `canvas` (in _draw).
static func draw_cell(canvas: CanvasItem, box: StyleBox, rect: Rect2) -> void:
	box.draw(canvas.get_canvas_item(), rect)


## A piece on a grid in its rarity colour `color`: a soft fill (stronger when `hover`), a dark
## outline, a 1 px edge in the colour and lighter corners (in _draw).
static func draw_piece(canvas: CanvasItem, rect: Rect2, color: Color, hover: bool, alpha: float = 1.0) -> void:
	canvas.draw_rect(rect, Color(color.darkened(0.55), (0.55 if hover else 0.4) * alpha))
	canvas.draw_rect(Rect2(rect.position, Vector2(rect.size.x, rect.size.y * 0.45)), Color(color, (0.16 if hover else 0.08) * alpha))
	canvas.draw_rect(rect.grow(1.0), Color(OUTLINE, 0.9 * alpha), false, 1.0)
	canvas.draw_rect(rect.grow(-0.5), Color(color, alpha), false, 1.0)
	var light: Color = Color(color.lightened(0.55), alpha)
	for corner: Vector2 in [rect.position, Vector2(rect.end.x - 2, rect.position.y), Vector2(rect.position.x, rect.end.y - 2), rect.end - Vector2(2, 2)]:
		canvas.draw_rect(Rect2(corner, Vector2(2, 2)), light)


static func _box(name: String, margin: int, content: Vector4, tile: bool, variant: String = "") -> StyleBoxTexture:
	if _boxes.has(name + variant):
		return _boxes[name + variant]
	var box := StyleBoxTexture.new()
	box.texture = load(DIR + name + ".png") as Texture2D
	box.set_texture_margin_all(margin)
	box.content_margin_left = content.x
	box.content_margin_top = content.y
	box.content_margin_right = content.z
	box.content_margin_bottom = content.w
	if tile:
		box.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
		box.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	_boxes[name + variant] = box
	return box
