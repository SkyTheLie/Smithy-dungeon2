class_name FatCompanion
extends Node3D
## Moppel, a fat companion (item stat "guardians"; the Weapon keeps them): a round, plump flyer
## with little wings that circles the player slowly at chest height. His big belly is his shield:
## every enemy shot that touches him bursts on it (a soft thud, he squishes and blinks), so he
## takes the hits meant for the player. He never gets hurt. Values: player.json "effects"
## (guardian_radius, guardian_orbit, guardian_speed, guardian_body).
## The picture is drawn once in code (own graphics, no enemy picture: he must not look like one).

const HEIGHT: float = 1.0
const PICTURE_HEIGHT: float = 0.95
const BUMP := {"wave": "sine", "freq": 150, "slide": 0.6, "length": 0.14, "noise": 0.25, "rise": 0.02, "fade": 3.0}

static var _texture: Texture2D

var body_radius: float = 0.55
var _sprite: Sprite3D
var _time: float = 0.0
var _squish: float = 0.0
## How many shots he caught (tests, maybe a counter later).
var blocked: int = 0


func _ready() -> void:
	top_level = true
	_sprite = Fx.billboard(picture(), PICTURE_HEIGHT)
	add_child(_sprite)
	_time = randf() * TAU


## Called by the Weapon every frame: flies towards `want` (his place on the circle).
func fly_to(want: Vector3, delta: float) -> void:
	_time += delta
	_squish = maxf(0.0, _squish - delta * 4.0)
	global_position = global_position.lerp(want + Vector3(0, sin(_time * 2.2) * 0.06, 0), clampf(6.0 * delta, 0.0, 1.0))
	# Squish on a hit: wider and flatter for a moment; a slow breathing otherwise.
	var breathe: float = 1.0 + sin(_time * 3.0) * 0.03
	_sprite.scale = Vector3(breathe + _squish * 0.35, breathe - _squish * 0.25, 1.0)
	_sprite.modulate = Color(1.0, 0.75, 0.75) if _squish > 0.6 else Color.WHITE


## Enemy shots touching his body burst on it. Returns how many he caught this frame.
func catch_shots(effects: Node3D) -> int:
	var caught: int = 0
	for node: Node in get_tree().get_nodes_in_group(EnemyShot.GROUP):
		var shot := node as EnemyShot
		if shot == null or shot.is_queued_for_deletion():
			continue
		if shot.global_position.distance_to(global_position) < body_radius + shot.radius():
			shot.pop()
			caught += 1
	if caught > 0:
		blocked += caught
		_squish = 1.0
		AudioManager.play_stream_at(SoundSynth.make(BUMP, "guardian_bump"), global_position, effects, randf_range(0.85, 1.1), 0.0)
		AudioManager.play_sound_at("blocked", global_position, effects, 0.55)
	return caught


## His picture: a round pink body, a light belly, two eyes, rosy cheeks and little wings.
static func picture() -> Texture2D:
	if _texture:
		return _texture
	var width: int = 34
	var height: int = 28
	var image := Image.create(width, height, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	var outline := Color(0.42, 0.2, 0.22)
	var skin := Color(0.96, 0.7, 0.66)
	var shade := Color(0.85, 0.55, 0.55)
	var belly := Color(1.0, 0.88, 0.8)
	var wing := Color(0.86, 0.94, 1.0)
	var wing_edge := Color(0.5, 0.62, 0.8)
	# Wings behind the body.
	_ellipse(image, Vector2(5, 10), Vector2(4.5, 5.5), wing_edge)
	_ellipse(image, Vector2(5, 10), Vector2(3.5, 4.5), wing)
	_ellipse(image, Vector2(29, 10), Vector2(4.5, 5.5), wing_edge)
	_ellipse(image, Vector2(29, 10), Vector2(3.5, 4.5), wing)
	# The fat round body: outline, skin, a darker lower edge, the light belly.
	_ellipse(image, Vector2(17, 15.5), Vector2(13.5, 12), outline)
	_ellipse(image, Vector2(17, 15.5), Vector2(12.5, 11), shade)
	_ellipse(image, Vector2(17, 14.5), Vector2(12, 10), skin)
	_ellipse(image, Vector2(17, 19), Vector2(8, 5.5), belly)
	# Eyes with a white glint, rosy cheeks, a small smile.
	for x: int in [12, 21]:
		image.fill_rect(Rect2i(x, 10, 2, 3), Color(0.12, 0.08, 0.1))
		image.set_pixel(x, 10, Color.WHITE)
	for x: int in [9, 24]:
		image.fill_rect(Rect2i(x, 14, 2, 1), Color(1.0, 0.5, 0.55))
	image.fill_rect(Rect2i(15, 15, 4, 1), outline)
	image.set_pixel(14, 14, outline)
	image.set_pixel(19, 14, outline)
	_texture = ImageTexture.create_from_image(image)
	return _texture


static func _ellipse(image: Image, centre: Vector2, radius: Vector2, colour: Color) -> void:
	for y in image.get_height():
		for x in image.get_width():
			var offset: Vector2 = (Vector2(x + 0.5, y + 0.5) - centre) / radius
			if offset.length_squared() <= 1.0:
				image.set_pixel(x, y, colour)
