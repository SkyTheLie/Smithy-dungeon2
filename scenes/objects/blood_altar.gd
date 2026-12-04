class_name BloodAltar
extends Node3D
## The Blutaltar in the sacrifice room (floors.json "sacrifice"): a stone altar with a bowl of
## blood and a knife (objects/blood_altar.png, PixelLab). The player talks to it with F
## (Controls.TALK): the bag opens in altar mode, where he cuts himself (a whole heart) or gives
## loot. Only the picture, the light and the little shows live here; the rules (favour, secret
## threshold, rewards) are in DungeonExtraRooms.
## The red light in the bowl grows the closer the favour is to the secret threshold (a hint, no
## number). Built in code, no scene.

const PICTURE: Texture2D = preload("res://assets/sprites/objects/blood_altar.png")
## Height of the picture in metres; the stone block the player cannot walk through.
const HEIGHT: float = 1.25
const BLOCK := Vector3(1.3, 0.9, 0.7)
## Light in the bowl: energy with no favour and at the threshold; how far it shines.
const GLOW_MIN: float = 0.35
const GLOW_MAX: float = 2.4
const GLOW_RANGE: float = 4.5
const GLOW_COLOR := Color(0.9, 0.12, 0.08)

var _light: OmniLight3D
var _glow: float = GLOW_MIN
var _time: float = 0.0
var _pulse: float = 0.0


func _ready() -> void:
	var sprite := Fx.billboard(PICTURE, HEIGHT)
	sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sprite.shaded = true
	sprite.position.y = HEIGHT / 2.0
	add_child(sprite)
	# The block: solid like a wall (no mesh shown, the picture is the altar).
	var body := StaticBody3D.new()
	body.collision_layer = RoomBuilder.LAYER_WORLD
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = BLOCK
	shape.shape = box
	shape.position.y = BLOCK.y / 2.0
	body.add_child(shape)
	add_child(body)
	_light = OmniLight3D.new()
	_light.light_color = GLOW_COLOR
	_light.omni_range = GLOW_RANGE
	_light.position = Vector3(-0.2, HEIGHT * 0.95, 0.3)
	add_child(_light)
	set_glow(0.0)


## `part` 0..1: how close the favour is to the secret threshold.
func set_glow(part: float) -> void:
	_glow = lerpf(GLOW_MIN, GLOW_MAX, clampf(part, 0.0, 1.0))


## Blood or loot was taken: the light flares up for a moment.
func flare() -> void:
	_pulse = 1.0


## The threshold was reached: a red burst over the bowl.
func burst(effects: Node3D) -> void:
	_pulse = 2.0
	Fx.colored_ball("blood", Color(1.0, 0.55, 0.5), Color(0.7, 0.05, 0.05))
	Fx.puff(effects, global_position + Vector3(0, HEIGHT, 0), "blood", 1.2)


func _process(delta: float) -> void:
	_time += delta
	_pulse = maxf(0.0, _pulse - delta * 1.5)
	_light.light_energy = _glow * (0.9 + 0.1 * sin(_time * 2.2)) + _pulse
