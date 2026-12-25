class_name FatCompanion
extends Node3D
## Moppel, a fat companion (item stat "guardians"; the Weapon keeps them): a round, plump flyer
## with little wings that circles the player slowly at chest height. His big belly is his shield:
## every enemy shot that touches him bursts on it (a soft thud, he squishes and blinks), so he
## takes the hits meant for the player. He never gets hurt. Values: player.json "effects"
## (guardian_radius, guardian_orbit, guardian_speed, guardian_body).
## His picture: companions/moppel.png (PixelLab; own graphics, no enemy picture: he must not look like one).

const HEIGHT: float = 1.0
const PICTURE_HEIGHT: float = 0.95
const PICTURE: Texture2D = preload("res://assets/sprites/companions/moppel.png")
const BUMP := {"wave": "sine", "freq": 150, "slide": 0.6, "length": 0.14, "noise": 0.25, "rise": 0.02, "fade": 3.0}

var body_radius: float = 0.55
var _sprite: Sprite3D
var _time: float = 0.0
var _squish: float = 0.0
## How many shots he caught (tests, maybe a counter later).
var blocked: int = 0


func _ready() -> void:
	top_level = true
	Fx.smooth(self)
	_sprite = Fx.billboard(PICTURE, PICTURE_HEIGHT)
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
