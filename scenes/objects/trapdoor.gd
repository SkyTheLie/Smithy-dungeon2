class_name Trapdoor
extends Node3D
## Opens in the boss room after the boss falls: a dark hole in the floor. Stepping in leads one
## floor deeper; after the last boss it is a golden light instead and ends the run as a victory.

signal entered

const ENTER_DISTANCE: float = 0.9

var final: bool = false
var player: Node3D
## Several holes to choose from (endless dungeon): text above the hole [[text, color], …], and
## who stands on it when it opens does not fall in before stepping off once.
var sign_lines: Array[Array] = []

const SIGN_WIDTH: float = 3.0

var _used: bool = false
var _stepped_off: bool = false
var _ready_time: float = 1.0


func _ready() -> void:
	var color := Color(1, 0.85, 0.35) if final else Color(0.02, 0.02, 0.03)
	var hole := RoomBuilder.box(self, Vector3(1.6, 0.04, 1.6), Vector3(0, 0.02, 0), RoomBuilder.color_material(color, 1.5 if final else 0.0), 0)
	hole.name = "Hole"
	var rim := RoomBuilder.color_material(Color(0.3, 0.22, 0.15))
	for side: Vector3 in [Vector3(0, 0, 0.9), Vector3(0, 0, -0.9)]:
		RoomBuilder.box(self, Vector3(2.0, 0.08, 0.2), side + Vector3(0, 0.04, 0), rim, 0)
	for side: Vector3 in [Vector3(0.9, 0, 0), Vector3(-0.9, 0, 0)]:
		RoomBuilder.box(self, Vector3(0.2, 0.08, 1.6), side + Vector3(0, 0.04, 0), rim, 0)
	_add_sign()
	if final:
		var light := OmniLight3D.new()
		light.light_color = color
		light.light_energy = 2.0
		light.omni_range = 5.0
		light.position.y = 1.0
		add_child(light)


func _add_sign() -> void:
	var top: float = 0.55
	var theme: Theme = ThemeDB.get_project_theme()
	var font: Font = theme.default_font if theme and theme.default_font else ThemeDB.fallback_font
	# From the bottom line up.
	for i in range(sign_lines.size() - 1, -1, -1):
		var label := Label3D.new()
		label.name = "Line%d" % i
		label.text = String(sign_lines[i][0])
		label.modulate = sign_lines[i][1]
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		label.pixel_size = 0.0085
		label.font_size = 32
		label.outline_size = 10
		label.width = SIGN_WIDTH / label.pixel_size
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		add_child(label)
		label.offset.y = top / label.pixel_size
		top += font.get_multiline_string_size(label.text, HORIZONTAL_ALIGNMENT_CENTER, label.width, label.font_size).y * label.pixel_size + 0.06


func _physics_process(delta: float) -> void:
	_ready_time -= delta
	if _used or player == null or _ready_time > 0.0:
		return
	var offset: Vector3 = player.global_position - global_position
	offset.y = 0.0
	if not sign_lines.is_empty() and not _stepped_off:
		_stepped_off = offset.length() >= ENTER_DISTANCE
	elif offset.length() < ENTER_DISTANCE:
		_used = true
		entered.emit()
