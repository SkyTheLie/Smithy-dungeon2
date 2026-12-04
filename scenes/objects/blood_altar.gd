class_name BloodAltar
extends Node3D
## The Blutaltar in the sacrifice room (floors.json "sacrifice"): a stone altar with a bowl and a
## knife (PixelLab). The player talks to it with F (Controls.TALK): the bag opens in altar mode,
## where he cuts himself (a whole heart) or gives loot. Only the pictures, the light and the little
## shows live here; the rules (favour, secret threshold, rewards) are in DungeonExtraRooms.
## What the player gave stays visible until the threshold is reached:
##   - the bowl fills only with blood (FILLS: empty, a pool with a bloody knife, half, full, running
##     over near the threshold);
##   - the offering basket before the altar fills only with loot (BASKETS: empty to heaped; always
##     the same heap, not the pieces given);
## When the altar takes the offering (clear) both are empty again (red puffs), so the player
## starts anew. Built in code, no scene.

const FILLS: Array[Texture2D] = [
	preload("res://assets/sprites/objects/blood_altar_0.png"),
	preload("res://assets/sprites/objects/blood_altar_1.png"),
	preload("res://assets/sprites/objects/blood_altar_2.png"),
	preload("res://assets/sprites/objects/blood_altar_3.png"),
	preload("res://assets/sprites/objects/blood_altar_4.png"),
]
## The offering basket (PixelLab): empty, then the heap rising to full.
const BASKETS: Array[Texture2D] = [
	preload("res://assets/sprites/objects/offering_basket_0.png"),
	preload("res://assets/sprites/objects/offering_basket_1.png"),
	preload("res://assets/sprites/objects/offering_basket_2.png"),
	preload("res://assets/sprites/objects/offering_basket_3.png"),
	preload("res://assets/sprites/objects/offering_basket_4.png"),
]
## Where the basket stands (before the altar, a little to the side) and its height in metres.
const BASKET_AT := Vector3(0.75, 0, 0.85)
const BASKET_HEIGHT: float = 0.6
## From this part of the threshold on the bowl runs over (the last picture).
const OVERFLOW_AT: float = 0.85
## Height of the picture in metres; the stone block the player cannot walk through.
const HEIGHT: float = 1.25
const BLOCK := Vector3(1.3, 0.9, 0.7)
## Light in the bowl: energy with no favour and at the threshold; how far it shines.
const GLOW_MIN: float = 0.35
const GLOW_MAX: float = 2.4
const GLOW_RANGE: float = 4.5
const GLOW_COLOR := Color(0.9, 0.12, 0.08)
## Altar and basket are not shaded by the room light (too dark there), only tinted a little.
const TINT := Color(0.92, 0.9, 0.92)
## Size of the red burst (metres) per reward tier.
const BURST_SIZE: Dictionary = {"small": 0.9, "medium": 1.4, "large": 2.2}

var _sprite: Sprite3D
var _basket: Sprite3D
var _light: OmniLight3D
var _glow: float = GLOW_MIN
var _time: float = 0.0
var _pulse: float = 0.0
## Which FILLS / BASKETS picture shows now (tests).
var fill_stage: int = 0
var basket_stage: int = 0


func _ready() -> void:
	_sprite = Fx.billboard(FILLS[0], HEIGHT)
	_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	# Own colours, not darkened by the room (the sacrifice room is dark): a slight tint only.
	_sprite.modulate = TINT
	_sprite.position.y = HEIGHT / 2.0
	add_child(_sprite)
	_basket = Fx.billboard(BASKETS[0], BASKET_HEIGHT)
	_basket.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_basket.modulate = TINT
	_basket.position = BASKET_AT + Vector3(0, BASKET_HEIGHT / 2.0, 0)
	add_child(_basket)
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
	set_fill(0.0, 0.0, 0.0)


## Each 0..1 as a part of the secret threshold: `blood` fills the bowl, `loot` the basket, `whole`
## (both) makes the light grow. No number is shown.
func set_fill(blood: float, loot: float, whole: float) -> void:
	_glow = lerpf(GLOW_MIN, GLOW_MAX, clampf(whole, 0.0, 1.0))
	fill_stage = _stage(blood, FILLS.size())
	basket_stage = _stage(loot, BASKETS.size())
	if _sprite:
		_sprite.texture = FILLS[fill_stage]
		_basket.texture = BASKETS[basket_stage]


## Picture of `count` for a part 0..1: 0 = nothing, the last one from OVERFLOW_AT on, the others
## in between.
static func _stage(part: float, count: int) -> int:
	if part <= 0.0:
		return 0
	if part >= OVERFLOW_AT:
		return count - 1
	return mini(1 + int(part / OVERFLOW_AT * (count - 2)), count - 2)


## The altar took the offering: bowl and basket are empty again (red puffs over both).
func clear(effects: Node3D) -> void:
	if basket_stage > 0:
		Fx.colored_ball("blood", Color(1.0, 0.55, 0.5), Color(0.7, 0.05, 0.05))
		Fx.puff(effects, _basket.global_position, "blood", 0.8)
	set_fill(0.0, 0.0, 0.0)


## Blood or loot was taken: the light flares up for a moment.
func flare() -> void:
	_pulse = 1.0


## The threshold was reached: a red burst over the bowl, bigger for a bigger reward tier
## ("small", "medium", "large").
func burst(effects: Node3D, tier: String = "small") -> void:
	var size: float = float(BURST_SIZE.get(tier, 1.2))
	_pulse = size * 1.6
	Fx.colored_ball("blood", Color(1.0, 0.55, 0.5), Color(0.7, 0.05, 0.05))
	Fx.puff(effects, global_position + Vector3(0, HEIGHT, 0), "blood", size)


func _process(delta: float) -> void:
	_time += delta
	_pulse = maxf(0.0, _pulse - delta * 1.5)
	_light.light_energy = _glow * (0.9 + 0.1 * sin(_time * 2.2)) + _pulse
