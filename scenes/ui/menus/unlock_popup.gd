class_name UnlockPopup
extends Control
## A window for something new: an item (or hero) that was unlocked, or an achievement that was
## reached. An item shows as a dark silhouette (it still has to be found in the dungeon) with its
## name and text; an achievement shows its trophy in colour. Several wait in a line: "Weiter"
## shows the next one.
## It only opens where the player has time to read: in Egon's shop and while the bag (Tab) is open
## in the dungeon. Anywhere else the game only plays a melody and the entry waits in `pending`
## (also across the end of a run, so the shop shows what was left).
## Entries: "item:<id>" (items.json or characters.json) and "achievement:<id>".

signal finished

## What waits to be shown (static: it outlives the run scene).
static var pending: Array[String] = []

const PANEL_SIZE := Vector2(250, 170)
const ICON_SIZE := Vector2(56, 56)
## Colour of an item's silhouette and of the light plate behind it.
const SILHOUETTE := Color(0.06, 0.05, 0.08)
const PLATE := Color(0.62, 0.55, 0.42)

var _queue: Array[String] = []
var _title: Label
var _plate: ColorRect
var _icon: TextureRect
var _name: Label
var _desc: Label
var _hint: Label
var _count: Label
var _next: Button
## The line under the title (in the tier colour of an achievement).
var _line: Panel


## Something new: waits in `pending` and plays the melody (the window comes when there is time).
static func note(entry: String) -> void:
	if not pending.has(entry):
		pending.append(entry)
	AudioManager.play_sound("achievement")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var panel := PanelContainer.new()
	panel.name = "Panel"
	panel.custom_minimum_size = PANEL_SIZE
	panel.add_theme_stylebox_override("panel", UiStyle.panel())
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 4)
	panel.add_child(box)
	_title = _label(13, Color(1.0, 0.82, 0.35))
	_title.add_theme_color_override("font_outline_color", UiStyle.OUTLINE)
	_title.add_theme_constant_override("outline_size", 3)
	box.add_child(_title)
	_line = UiStyle.divider_line(PANEL_SIZE.x - 40)
	_line.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(_line)
	var holder := CenterContainer.new()
	box.add_child(holder)
	_plate = ColorRect.new()
	_plate.custom_minimum_size = ICON_SIZE + Vector2(10, 10)
	holder.add_child(_plate)
	_icon = TextureRect.new()
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_icon.custom_minimum_size = ICON_SIZE
	_icon.position = Vector2(5, 5)
	_icon.size = ICON_SIZE
	_plate.add_child(_icon)
	_name = _label(12, Color(1, 1, 1))
	box.add_child(_name)
	_desc = _label(9, Color(0.85, 0.82, 0.78))
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc.custom_minimum_size = Vector2(PANEL_SIZE.x - 20, 0)
	box.add_child(_desc)
	_hint = _label(8, Color(0.6, 0.85, 0.6))
	box.add_child(_hint)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	_count = _label(8, Color(0.7, 0.65, 0.6))
	row.add_child(_count)
	_next = Button.new()
	_next.name = "Next"
	_next.focus_mode = Control.FOCUS_NONE
	_next.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_next.add_theme_font_size_override("font_size", 10)
	_next.pressed.connect(_advance)
	row.add_child(_next)


## Shows everything that waits in `pending` (nothing happens if nothing waits).
func show_pending() -> void:
	if pending.is_empty():
		return
	for entry: String in pending:
		if not _queue.has(entry):
			_queue.append(entry)
	pending.clear()
	if not visible:
		visible = true
		_show_first()


## The window must go (the bag closed): what was not read yet waits again in `pending`.
func put_back() -> void:
	if not visible:
		return
	var rest: Array[String] = _queue.duplicate()
	rest.append_array(pending)
	pending = rest
	_queue.clear()
	visible = false


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_advance()


func _advance() -> void:
	if not _queue.is_empty():
		_queue.pop_front()
	if _queue.is_empty():
		visible = false
		finished.emit()
		return
	_show_first()


func _show_first() -> void:
	var entry: String = _queue[0]
	var achievement: bool = entry.begins_with("achievement:")
	var id: String = entry.substr(entry.find(":") + 1)
	var data: Dictionary = Content.achievement(id) if achievement else (Content.item(id) if not Content.item(id).is_empty() else Content.character(id))
	_title.text = Language.translate("Erfolg erreicht!") if achievement else Language.translate("Neu freigeschaltet!")
	_icon.texture = load(String(data.get("icon", ""))) as Texture2D if ResourceLoader.exists(String(data.get("icon", ""))) else null
	# An item still has to be found: only its silhouette, on a light plate so it shows.
	_icon.modulate = Color.WHITE if achievement else SILHOUETTE
	_plate.color = Color(0, 0, 0, 0) if achievement else PLATE
	_name.text = Language.translate(String(data.get("name", id)))
	_desc.text = Language.translate(String(data.get("desc", "")))
	_hint.text = "" if achievement else Language.translate("Kann ab jetzt im Dungeon auftauchen")
	_title.add_theme_color_override("font_color", UiStyle.GOLD)
	_line.modulate = Color.WHITE
	if achievement:
		# Its tier (Kupfer … Platin) colours the title and the line; below: what it unlocks.
		var tier: int = int(data.get("tier", 1))
		_title.add_theme_color_override("font_color", Content.achievement_color(tier).lightened(0.15))
		_line.modulate = Content.achievement_color(tier).lightened(0.3)
		_title.text = "%s · %s" % [Language.translate("Erfolg erreicht!"), Language.translate(String(Content.achievement_tier(tier).get("name", "")))]
		var names: Array[String] = []
		for reward: String in Content.achievement_rewards(id):
			var reward_data: Dictionary = Content.item(reward) if not Content.item(reward).is_empty() else Content.character(reward)
			names.append(Language.translate(String(reward_data.get("name", reward))))
		if not names.is_empty():
			_hint.text = Language.translate("Schaltet frei: %s") % ", ".join(names)
	_count.text = "%d / %d" % [1, _queue.size()] if _queue.size() > 1 else ""
	_next.text = Language.translate("Nächstes") if _queue.size() > 1 else Language.translate("Schließen")
	AudioManager.play_sound("unlock")


func _label(size: int, color: Color) -> Label:
	var label := Label.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label
