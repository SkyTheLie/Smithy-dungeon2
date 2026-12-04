class_name TitleBackdrop
extends SubViewport
## Moving picture behind the title screen and main menu, drawn at the game's base resolution
## (640x360) so sparks and bats stay sharp pixels; the menu shows it through a TextureRect.
##
## Outside: a cave entrance in the mountains at night. Two torches flicker, the stars twinkle, a
## warm glow breathes deep in the cave and now and then a few bats flutter out of it.
## `enter()`: we walk into the cave (footsteps, the camera bobs and is pulled into the dark), it goes
## black, and we are in the cave hall: Egon grins behind his stall, a campfire crackles, and on the
## left stand six archery targets, one for each menu entry (MainMenu puts its buttons on them).
## `shoot(index)`: an arrow flies from below (the player) to that target and sticks in it: thunk,
## the target wobbles, Egon nods, then `hit`.
## Every movement is a tween, particles or _process, so it runs at the full frame rate.
## Pictures: PixelLab, assets/ui/title_cave/. Egon (egon_sitting.png: his shop picture
## npcs/black_market_dealer.png redrawn by PixelLab sitting, same look and size, 3 times as big)
## sits on the floor with his back against his counter; now and then he flips a coin up from his
## thumb and catches it, flies circle his head like in the moor shop (gimmick "mosquitoes"), and he
## slaps at them.

## Emitted when the arrow of `shoot()` sticks in its target.
signal hit
## Emitted when `enter()` has arrived in the cave hall (or `skip()` jumped there).
signal entered

enum Stage { CAVE, WALKING, INSIDE }

const OUTSIDE: Texture2D = preload("res://assets/ui/title_cave/outside.png")
const INSIDE: Texture2D = preload("res://assets/ui/title_cave/inside.png")
## Egon sitting against his counter, drawn 3 times as big like in his shop.
const EGON: Texture2D = preload("res://assets/ui/title_cave/egon_sitting.png")
const EGON_SCALE: float = 3.0
## The middle of Egon's head, in his own pixels.
const EGON_HEAD := Vector2(28, 19)
## The coin: how high it flies (Egon's pixels), how long, how often it turns, the pause between flips.
## Where the coin starts and lands: just above his raised thumb (Egon's own pixels). It only shows
## while it flies.
const COIN_REST := Vector2(16, 19)
const COIN_HEIGHT: float = 14.0
const COIN_TIME: float = 0.75
const COIN_TURNS: float = 5.0
const COIN_PAUSE_MIN: float = 2.5
const COIN_PAUSE_MAX: float = 5.0
## Dark blue-grey: shows against the brown wood and Egon's black coat.
const FLY_COLOR := Color(0.24, 0.25, 0.3)
const FLY_COUNT: int = 3
const ARROW: Texture2D = preload("res://assets/ui/title_cave/arrow.png")
const TARGETS: Array[Texture2D] = [
	preload("res://assets/ui/title_cave/target_0.png"),
	preload("res://assets/ui/title_cave/target_1.png"),
	preload("res://assets/ui/title_cave/target_2.png"),
	preload("res://assets/ui/title_cave/target_3.png"),
	preload("res://assets/ui/title_cave/target_4.png"),
	preload("res://assets/ui/title_cave/target_5.png"),
]

## Both pictures are 688x384; the view (640x360) is moved around inside them.
const PICTURE := Rect2(0, 0, 688, 384)

## --- outside (picture coordinates) ---
## Middle of the cave mouth: the camera walks in here, the hint "Hier klicken" sits on it.
const CAVE_CENTER := Vector2(345, 278)
const CAVE_GLOW := Vector2(345, 290)
const TORCHES: Array[Vector2] = [Vector2(250, 262), Vector2(437, 264)]
## Stars that twinkle (the rest of the night sky is painted).
const STAR_COUNT: int = 16
const SKY_BOTTOM: float = 70.0
const BAT_COLOR := Color(0.07, 0.05, 0.09)
const BAT_PAUSE_MIN: float = 4.0
const BAT_PAUSE_MAX: float = 9.0

## --- inside ---
## Egon's picture (top left): sitting on the floor (y 312) with his back against the counter front.
const EGON_AT := Vector2(347, 183)
const LANTERNS: Array[Vector2] = [Vector2(98, 112), Vector2(377, 84), Vector2(292, 144)]
const CAMPFIRE := Vector2(328, 296)
## Back of the tunnel: the camera comes from there into the hall.
const TUNNEL := Vector2(255, 150)
const ARRIVE_ZOOM: float = 1.5
## Feet of the six targets: Weiter, Neues Spiel, Lexikon, Erfolge, Einstellungen, Beenden; two
## rows like a shooting range. The target pictures are drawn twice as big.
const TARGET_FEET: Array[Vector2] = [
	Vector2(84, 248), Vector2(158, 250), Vector2(232, 252),
	Vector2(112, 344), Vector2(188, 346), Vector2(264, 348),
]
const TARGET_SCALE: float = 2.0
## The part of the 640x360 view that must stay on screen when the window is narrower than 16:9
## (targets, Egon, the cave mouth): MainMenu cuts the picture around it, not just in the middle.
const KEEP_VIEW_LEFT: float = 28.0
const KEEP_VIEW_RIGHT: float = 500.0
## The bullseye, from the top of a target picture (in its own pixels).
const BULLSEYE_Y: float = 13.0
## Where the arrows come from: the player, below the screen.
const BOW := Vector2(344, 430)
## Seconds an arrow flies, how high its arc goes (pixels) and how much bigger it starts (near us).
const FLIGHT_TIME: float = 0.3
const ARC_HEIGHT: float = 22.0
const ARROW_NEAR_SCALE: float = 2.4
## Seconds a stuck arrow stays before it fades.
const STUCK_TIME: float = 1.6
const SPARK_COLOR := Color(1.0, 0.72, 0.32)

## Timing of `enter()` (seconds), how far the camera is pulled into the cave and how many steps.
const WALK_TIME: float = 1.7
const WALK_ZOOM: float = 6.0
const STEPS: int = 4
const DARK_TIME: float = 0.35
const ARRIVE_TIME: float = 1.3

var stage: Stage = Stage.CAVE

var _camera: Camera2D
var _outside: Node2D
var _inside: Node2D
var _torch_glows: Array[Sprite2D] = []
var _cave_glow: Sprite2D
var _stars: Array[Sprite2D] = []
var _bats: Array[Sprite2D] = []
var _bat_texture: Texture2D
var _lantern_glows: Array[Sprite2D] = []
var _fire_glow: Sprite2D
var _egon: Sprite2D
var _coin: Sprite2D
## How far the coin is in its flight (0..1); < 0 = it rests on the thumb.
var _coin_flight: float = -1.0
var _flies: Array[Sprite2D] = []
var _targets: Array[Sprite2D] = []
## Full-screen colour over the picture (black when walking in).
var _veil: ColorRect
var _shake: float = 0.0
## Extra camera move of the walk (footstep bob), added to the camera offset.
var _bob: Vector2 = Vector2.ZERO
var _playing: bool = true
var _tweens: Array[Tween] = []
var _shooting: bool = false


func _init() -> void:
	size = Vector2i(640, 360)
	snap_2d_transforms_to_pixel = true
	snap_2d_vertices_to_pixel = true
	canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	render_target_update_mode = SubViewport.UPDATE_ALWAYS


func _ready() -> void:
	_bat_texture = _make_bat_texture()
	_outside = Node2D.new()
	add_child(_outside)
	_build_outside()
	_inside = Node2D.new()
	_inside.visible = false
	add_child(_inside)
	_build_inside()
	_camera = Camera2D.new()
	add_child(_camera)
	_camera.make_current()
	_set_camera(PICTURE.get_center(), 1.0)
	var layer := CanvasLayer.new()
	add_child(layer)
	_veil = ColorRect.new()
	_veil.size = Vector2(size)
	_veil.color = Color(0.0, 0.0, 0.0, 0.0)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_veil)
	_bat_loop()


func _exit_tree() -> void:
	_playing = false


func _process(delta: float) -> void:
	var t: float = Time.get_ticks_msec() / 1000.0
	# Fire light breathes slowly and flickers a little.
	for i in _torch_glows.size():
		_torch_glows[i].modulate.a = 0.42 + 0.06 * sin(t * (6.0 + i * 1.3)) + randf_range(-0.04, 0.04)
	_cave_glow.modulate.a = 0.22 + 0.06 * sin(t * 1.4)
	for i in _stars.size():
		_stars[i].modulate.a = clampf(0.55 + 0.45 * sin(t * (1.1 + i * 0.37) + i * 2.0), 0.0, 1.0)
	for i in _lantern_glows.size():
		_lantern_glows[i].modulate.a = 0.3 + 0.04 * sin(t * (4.0 + i * 1.9)) + randf_range(-0.02, 0.02)
	_fire_glow.modulate.a = 0.38 + 0.05 * sin(t * 2.3) + 0.04 * sin(t * 9.1) + randf_range(-0.03, 0.03)
	# Bats flap: their wings go up and down.
	for bat in _bats:
		if is_instance_valid(bat):
			bat.scale.y = 1.0 if int(t * 12.0 + bat.position.x) % 2 == 0 else -0.6
	_animate_egon(t)
	_shake = maxf(0.0, _shake - delta * 14.0)
	var jitter: Vector2 = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake if _shake > 0.0 else Vector2.ZERO
	_camera.offset = jitter + _bob


# --- outside ------------------------------------------------------------------------------------

func _build_outside() -> void:
	_outside.add_child(_sprite(OUTSIDE, Vector2.ZERO))
	_cave_glow = _light(CAVE_GLOW, Vector2i(150, 110), Color(1.0, 0.45, 0.2))
	_outside.add_child(_cave_glow)
	for at in TORCHES:
		var glow := _light(at, Vector2i(110, 110), Color(1.0, 0.65, 0.3))
		_torch_glows.append(glow)
		_outside.add_child(glow)
		_outside.add_child(_make_flame_sparks(at + Vector2(0, -6), 4))
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var dot := _pixel_texture()
	for i in STAR_COUNT:
		var star := Sprite2D.new()
		star.texture = dot
		star.position = Vector2(rng.randf_range(10, 678), rng.randf_range(4, SKY_BOTTOM))
		star.modulate = Color(1, 1, 0.9)
		_stars.append(star)
		_outside.add_child(star)


## Now and then 2 to 4 bats flutter out of the cave, while we are still outside.
func _bat_loop() -> void:
	await get_tree().create_timer(randf_range(1.5, 3.0), false).timeout
	while _playing and is_inside_tree() and stage == Stage.CAVE:
		for i in randi_range(2, 4):
			_fly_bat()
			await get_tree().create_timer(randf_range(0.1, 0.3), false).timeout
			if not is_inside_tree():
				return
		await get_tree().create_timer(randf_range(BAT_PAUSE_MIN, BAT_PAUSE_MAX), false).timeout


func _fly_bat() -> void:
	if not is_inside_tree() or stage != Stage.CAVE:
		return
	var bat := Sprite2D.new()
	bat.texture = _bat_texture
	bat.modulate = BAT_COLOR
	bat.position = CAVE_CENTER + Vector2(randf_range(-20, 20), randf_range(-6, 6))
	_outside.add_child(bat)
	_bats.append(bat)
	var side: float = -1.0 if randf() < 0.5 else 1.0
	var goal := Vector2(CAVE_CENTER.x + side * randf_range(260, 420), randf_range(-30, 60))
	var middle := Vector2(lerpf(bat.position.x, goal.x, 0.4) + randf_range(-40, 40), randf_range(170, 230))
	var time: float = randf_range(1.6, 2.6)
	var tween := bat.create_tween()
	tween.tween_property(bat, "position", middle, time * 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	tween.tween_property(bat, "position", goal, time * 0.55).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE)
	tween.parallel().tween_property(bat, "scale:x", 0.6, time * 0.55)
	tween.tween_callback(func() -> void:
			_bats.erase(bat)
			bat.queue_free())


## A tiny bat seen from the front (wings, body), drawn in white and tinted.
static func _make_bat_texture() -> Texture2D:
	var rows: Array[String] = [
		"#.......#",
		"##..#..##",
		"###.#.###",
		".#######.",
		"..#.#.#..",
	]
	var image := Image.create(9, rows.size(), false, Image.FORMAT_RGBA8)
	for y in rows.size():
		for x in rows[y].length():
			if rows[y][x] == "#":
				image.set_pixel(x, y, Color.WHITE)
	return ImageTexture.create_from_image(image)


static func _pixel_texture() -> Texture2D:
	var image := Image.create(1, 1, false, Image.FORMAT_RGBA8)
	image.set_pixel(0, 0, Color.WHITE)
	return ImageTexture.create_from_image(image)


## A few glowing sparks rising from a flame.
func _make_flame_sparks(at: Vector2, amount: int) -> CPUParticles2D:
	var sparks := CPUParticles2D.new()
	sparks.position = at
	sparks.amount = amount
	sparks.lifetime = 1.1
	sparks.preprocess = 1.1
	sparks.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	sparks.emission_rect_extents = Vector2(3, 1)
	sparks.direction = Vector2.UP
	sparks.spread = 20.0
	sparks.initial_velocity_min = 10.0
	sparks.initial_velocity_max = 22.0
	sparks.gravity = Vector2(0, -6)
	sparks.color = SPARK_COLOR
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 0.4, 0.2, 0)])
	sparks.color_ramp = fade
	return sparks


# --- walking in ---------------------------------------------------------------------------------

## We walk into the cave, it goes dark, the hall appears, then `entered`.
func enter() -> void:
	if stage != Stage.CAVE:
		return
	stage = Stage.WALKING
	var walk := _tween()
	walk.tween_method(_walk_into_cave, 0.0, 1.0, WALK_TIME).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	walk.parallel().tween_property(_veil, "color:a", 1.0, DARK_TIME).set_delay(WALK_TIME - DARK_TIME)
	for i in STEPS:
		walk.parallel().tween_callback(_step_sound).set_delay(WALK_TIME * (0.08 + 0.85 * i / float(STEPS)))
	await walk.finished
	if stage != Stage.WALKING:
		return
	_go_inside()
	var arrive := _tween()
	arrive.tween_property(_veil, "color:a", 0.0, DARK_TIME).set_ease(Tween.EASE_OUT)
	arrive.parallel().tween_method(_arrive_in_hall, 0.0, 1.0, ARRIVE_TIME).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	await arrive.finished
	if stage == Stage.WALKING:
		stage = Stage.INSIDE
		entered.emit()


func _step_sound() -> void:
	AudioManager.play_sound("title_step", randf_range(0.9, 1.05))


## Cuts `enter()` short (or starts right in the hall, e.g. back from a run).
func skip() -> void:
	for tween in _tweens:
		if tween.is_valid():
			tween.kill()
	_tweens.clear()
	_go_inside()
	_veil.color.a = 0.0
	_bob = Vector2.ZERO
	_arrive_in_hall(1.0)
	var was_inside: bool = stage == Stage.INSIDE
	stage = Stage.INSIDE
	if not was_inside:
		entered.emit()


## 0 = in front of the cave, 1 = deep in its mouth. The zoom grows evenly in "times as big", and
## every step bobs the view a little (down, up).
func _walk_into_cave(amount: float) -> void:
	var zoom: float = pow(WALK_ZOOM, amount)
	_set_camera(PICTURE.get_center().lerp(CAVE_CENTER, minf(1.0, amount * 1.5)), zoom)
	_bob = Vector2(0, absf(sin(amount * PI * STEPS)) * 3.0 / zoom)


## 0 = just through the tunnel (closer, at its back), 1 = the whole hall.
func _arrive_in_hall(amount: float) -> void:
	_set_camera(TUNNEL.lerp(PICTURE.get_center(), amount), lerpf(ARRIVE_ZOOM, 1.0, amount))


func _go_inside() -> void:
	_outside.visible = false
	_inside.visible = true
	for bat in _bats:
		if is_instance_valid(bat):
			bat.queue_free()
	_bats.clear()


## Camera on `center` at `zoom`, kept inside the picture so nothing outside it shows.
func _set_camera(center: Vector2, zoom: float) -> void:
	var half: Vector2 = Vector2(size) / zoom / 2.0
	center.x = clampf(center.x, PICTURE.position.x + half.x, PICTURE.end.x - half.x)
	center.y = clampf(center.y, PICTURE.position.y + half.y, PICTURE.end.y - half.y)
	_camera.zoom = Vector2(zoom, zoom)
	_camera.position = center


## A point of the picture on the 640x360 view (where the camera shows it now).
func to_view(point: Vector2) -> Vector2:
	return (point - _camera.position) * _camera.zoom + Vector2(size) / 2.0


func _tween() -> Tween:
	var tween := create_tween()
	_tweens.append(tween)
	return tween


# --- inside -------------------------------------------------------------------------------------

func _build_inside() -> void:
	_inside.add_child(_sprite(INSIDE, Vector2.ZERO))
	for at in LANTERNS:
		var glow := _light(at, Vector2i(70, 70), Color(1.0, 0.75, 0.4))
		_lantern_glows.append(glow)
		_inside.add_child(glow)
	_fire_glow = _light(CAMPFIRE + Vector2(0, -8), Vector2i(180, 130), Color(1.0, 0.55, 0.25))
	_inside.add_child(_fire_glow)
	_inside.add_child(_make_flame_sparks(CAMPFIRE + Vector2(0, -10), 8))
	_egon = _sprite(EGON, EGON_AT)
	_egon.scale = Vector2.ONE * EGON_SCALE
	_inside.add_child(_egon)
	# Centred on its middle so it turns about it; it rests on the thumb.
	_coin = Sprite2D.new()
	_coin.texture = _make_coin_texture()
	_coin.position = COIN_REST
	_coin.visible = false
	_egon.add_child(_coin)
	var dot := _pixel_texture()
	for i in FLY_COUNT:
		var fly := Sprite2D.new()
		fly.texture = dot
		# One of Egon's pixels big.
		fly.scale = Vector2.ONE * EGON_SCALE
		fly.modulate = FLY_COLOR
		_flies.append(fly)
		_inside.add_child(fly)
	_coin_loop()
	_slap_loop()
	# Egon breathes: up a pixel, down again.
	var breathe := _egon.create_tween().set_loops()
	breathe.tween_property(_egon, "position:y", EGON_AT.y - 1.0, 0.9).set_trans(Tween.TRANS_SINE)
	breathe.tween_property(_egon, "position:y", EGON_AT.y, 0.9).set_trans(Tween.TRANS_SINE)
	for i in TARGET_FEET.size():
		var texture: Texture2D = TARGETS[i % TARGETS.size()]
		var target := Sprite2D.new()
		target.texture = texture
		target.centered = false
		# Drawn with its feet on TARGET_FEET, so it wobbles about its feet.
		target.offset = Vector2(-floorf(texture.get_width() / 2.0), -texture.get_height())
		target.position = TARGET_FEET[i]
		target.scale = Vector2.ONE * TARGET_SCALE
		_targets.append(target)
		_inside.add_child(target)


## Every frame: the coin turns while it flies, the flies circle Egon's head.
func _animate_egon(t: float) -> void:
	if _coin_flight >= 0.0:
		_coin.scale.x = maxf(0.25, absf(cos(_coin_flight * COIN_TURNS * PI)))
	else:
		_coin.scale.x = 1.0
	var head: Vector2 = _egon.position + EGON_HEAD * EGON_SCALE
	for i in _flies.size():
		var angle: float = t * (3.0 + i) + i * 2.1
		# Wider than in the shop: his black hood would hide them.
		_flies[i].position = (head + Vector2(cos(angle) * (26 + i * 6), sin(angle * 1.3) * 12)).round()


## Now and then Egon flips his coin up and catches it again (a little clink).
func _coin_loop() -> void:
	while _playing and is_inside_tree():
		await get_tree().create_timer(randf_range(COIN_PAUSE_MIN, COIN_PAUSE_MAX), false).timeout
		if not is_inside_tree() or not _inside.visible:
			continue
		var flip := _coin.create_tween()
		flip.tween_method(_flip_coin, 0.0, 1.0, COIN_TIME)
		await flip.finished
		_flip_coin(-1.0)
		AudioManager.play_sound("coin", 1.6)


## The coin at `amount` of its flight (0..1, -1 = resting on the thumb): up and down on a curve
## like a thrown thing (fast at the thumb, slow at the top).
func _flip_coin(amount: float) -> void:
	_coin_flight = amount
	_coin.visible = amount >= 0.0
	var lift: float = 0.0 if amount < 0.0 else sin(amount * PI) * COIN_HEIGHT
	_coin.position = (COIN_REST - Vector2(0, lift)).round()


## Now and then Egon slaps at the flies (like in the moor shop).
func _slap_loop() -> void:
	while _playing and is_inside_tree():
		await get_tree().create_timer(randf_range(4.0, 7.0), false).timeout
		if not is_inside_tree() or not _inside.visible:
			continue
		AudioManager.play_stream(SoundSynth.make(MerchantShop.SLAP, "cry"), 1.0, -6.0)
		var slap := _egon.create_tween()
		slap.tween_property(_egon, "position:x", EGON_AT.x - 3.0, 0.05)
		slap.tween_property(_egon, "position:x", EGON_AT.x, 0.1)


## A tiny gold coin (4x4 of Egon's pixels): dark rim, bright face.
static func _make_coin_texture() -> Texture2D:
	var rows: Array[String] = [".##.", "#oo#", "#oo#", ".##."]
	var image := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	for y in rows.size():
		for x in rows[y].length():
			match rows[y][x]:
				"#":
					image.set_pixel(x, y, Color(0.72, 0.48, 0.1))
				"o":
					image.set_pixel(x, y, Color(1.0, 0.86, 0.32))
	return ImageTexture.create_from_image(image)


## Shows or hides a target (e.g. "Weiter" when there is no game to go on with).
func set_target_visible(index: int, shown: bool) -> void:
	if index >= 0 and index < _targets.size():
		_targets[index].visible = shown


## The mouse is over a target's button: it lights up a little.
func highlight_target(index: int, on: bool) -> void:
	if index >= 0 and index < _targets.size():
		_targets[index].modulate = Color(1.35, 1.25, 1.1) if on else Color.WHITE


## Top-left and size of a target picture in picture coordinates.
func target_rect(index: int) -> Rect2:
	var texture: Texture2D = _targets[index].texture
	return Rect2(TARGET_FEET[index] + _targets[index].offset * TARGET_SCALE, texture.get_size() * TARGET_SCALE)


## An arrow flies from the player into target `index` and sticks; returns shortly after the hit
## (`hit`). The arrow fades away on its own a little later.
func shoot(index: int) -> void:
	if _shooting or index < 0 or index >= _targets.size():
		return
	_shooting = true
	if stage != Stage.INSIDE:
		skip()
	var target: Sprite2D = _targets[index]
	var aim: Vector2 = target_rect(index).position + Vector2(target.texture.get_width() / 2.0, BULLSEYE_Y) * TARGET_SCALE \
			+ Vector2(randf_range(-2.0, 2.0), randf_range(-2.0, 2.0))
	var arrow := Sprite2D.new()
	arrow.texture = ARROW
	arrow.centered = false
	# The tip (right end) is the arrow's point.
	arrow.offset = Vector2(-ARROW.get_width() + 2.0, -floorf(ARROW.get_height() / 2.0))
	_inside.add_child(arrow)
	AudioManager.play_sound("swing", 1.35)
	var flight := _tween()
	flight.tween_method(_fly_arrow.bind(arrow, BOW, aim), 0.0, 1.0, FLIGHT_TIME).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE)
	await flight.finished
	if not is_instance_valid(arrow):
		_shooting = false
		return
	_stick(target, arrow)
	await get_tree().create_timer(0.25).timeout
	_shooting = false


## Where the arrow is at `amount` of its flight: on a low arc, getting smaller (further away), its
## tip pointing along the way.
func _fly_arrow(amount: float, arrow: Sprite2D, from: Vector2, to: Vector2) -> void:
	var lift: float = sin(amount * PI) * ARC_HEIGHT
	arrow.position = from.lerp(to, amount) - Vector2(0, lift)
	var direction: Vector2 = (to - from) - Vector2(0, cos(amount * PI) * PI * ARC_HEIGHT)
	arrow.rotation = direction.angle()
	arrow.scale = Vector2.ONE * lerpf(ARROW_NEAR_SCALE, 1.0, amount)


## The arrow sticks: thunk, the target (with the arrow in it) wobbles, Egon nods.
func _stick(target: Sprite2D, arrow: Sprite2D) -> void:
	AudioManager.play_sound("prop_wood", randf_range(1.1, 1.25))
	arrow.reparent(target)
	_shake = 1.5
	var wobble := _tween()
	wobble.tween_property(target, "rotation_degrees", -7.0, 0.06).set_ease(Tween.EASE_OUT)
	wobble.tween_property(target, "rotation_degrees", 4.0, 0.1).set_trans(Tween.TRANS_SINE)
	wobble.tween_property(target, "rotation_degrees", -2.0, 0.1).set_trans(Tween.TRANS_SINE)
	wobble.tween_property(target, "rotation_degrees", 0.0, 0.1).set_trans(Tween.TRANS_SINE)
	var nod := _egon.create_tween()
	nod.tween_property(_egon, "position:x", EGON_AT.x + 2.0, 0.08)
	nod.tween_property(_egon, "position:x", EGON_AT.x, 0.12)
	var fade := arrow.create_tween()
	fade.tween_interval(STUCK_TIME)
	fade.tween_property(arrow, "modulate:a", 0.0, 0.4)
	fade.tween_callback(arrow.queue_free)
	hit.emit()


# --- helpers ------------------------------------------------------------------------------------

func _sprite(texture: Texture2D, at: Vector2) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.centered = false
	sprite.position = at
	return sprite


## Warm light added on top of the picture (flickers in _process).
func _light(at: Vector2, area: Vector2i, color: Color) -> Sprite2D:
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([color, Color(color, 0.0)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(0.5, 0.0)
	texture.width = area.x
	texture.height = area.y
	var light := Sprite2D.new()
	light.texture = texture
	light.position = at
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	light.material = add
	return light
