class_name NotePaper
extends PanelContainer
## One note on paper (SecretNotes): who wrote it as a small heading, below the text in dark ink.
## Berta's notes and the pages of Egon's account book have different paper (data/notes.json papers).
## A note that is not found yet is a faded sheet with a question mark.

const COLOR_EDGE := Color(0.45, 0.32, 0.18)
const COLOR_INK := Color(0.2, 0.12, 0.06)
const COLOR_INK_SOFT := Color(0.42, 0.28, 0.14)


## `id` = the note, "" = not found yet.
static func create(id: String, paper_size: Vector2) -> NotePaper:
	var paper := NotePaper.new()
	paper._build(id, paper_size)
	return paper


func _build(id: String, paper_size: Vector2) -> void:
	custom_minimum_size = paper_size
	var note: Dictionary = SecretNotes.data(id)
	var look: Dictionary = (SecretNotes.rules().get("papers", {}) as Dictionary).get(String(note.get("by", "berta")), {})
	var color: Array = look.get("color", [0.84, 0.75, 0.57])
	var style := StyleBoxFlat.new()
	style.bg_color = Color(color[0], color[1], color[2])
	style.border_color = COLOR_EDGE
	style.set_border_width_all(1)
	style.border_width_bottom = 3
	style.set_content_margin_all(10)
	add_theme_stylebox_override("panel", style)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	add_child(column)
	if note.is_empty():
		modulate = Color(1, 1, 1, 0.35)
		var missing := _ink("?", COLOR_INK, 33)
		missing.size_flags_vertical = Control.SIZE_EXPAND_FILL
		column.add_child(missing)
		return
	var heading := _ink(Language.translate(String(look.get("title", ""))), COLOR_INK_SOFT, 11)
	column.add_child(heading)
	var text := _ink(Language.translate(String(note["text"])), COLOR_INK, 11)
	text.name = "Text"
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size = Vector2(paper_size.x - 20, 0)
	text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(text)


## Dark writing on the paper (no outline), centered.
func _ink(text: String, color: Color, font_size: int) -> Label:
	var label := Label.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_constant_override("outline_size", 0)
	label.add_theme_color_override("font_shadow_color", Color.TRANSPARENT)
	return label
