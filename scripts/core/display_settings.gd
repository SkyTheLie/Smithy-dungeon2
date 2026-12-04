class_name DisplaySettings
extends RefCounted
## Display settings (tab "Grafik" in the settings, like in Smithy), saved in user://settings.cfg
## section "display" (WindowLayout): window mode (Fenster / Rahmenlos / Vollbild), window size
## (only in window mode), VSync and the field of view of the dungeon camera. apply() sets the window
## at the start (Game._ready) and after every change. Headless (tests) nothing touches the window.

const SECTION: String = "display"
const MODES: Array[String] = ["window", "borderless", "fullscreen"]
const SIZES: Array[Vector2i] = [Vector2i(960, 540), Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080)]
const DEFAULT_SIZE: int = 1
const FOV_MIN: float = 60.0
const FOV_MAX: float = 100.0
const FOV_DEFAULT: float = 80.0
## Aspect ratio of the 3D world in the dungeon, like "4:3 gestreckt" in CS2: the world is drawn
## with this ratio (always 360 pixels high) and then simply stretched over the whole screen.
## "screen" = the ratio of the window (nothing stretched). HUD and menus stay as they are.
const ASPECTS: Array[String] = ["screen", "16:9", "16:10", "4:3", "5:4"]
const ASPECT_DEFAULT: String = "screen"


static func get_mode() -> String:
	var mode: String = String(WindowLayout.get_setting(SECTION, "mode", ""))
	if not MODES.has(mode):
		# Older settings only knew "fullscreen" on / off.
		mode = "fullscreen" if bool(WindowLayout.get_setting(SECTION, "fullscreen", false)) else "window"
	return mode


static func set_mode(mode: String) -> void:
	if MODES.has(mode):
		WindowLayout.set_setting(SECTION, "mode", mode)
		apply()


static func get_size_index() -> int:
	return clampi(int(WindowLayout.get_setting(SECTION, "size", DEFAULT_SIZE)), 0, SIZES.size() - 1)


static func set_size_index(index: int) -> void:
	WindowLayout.set_setting(SECTION, "size", clampi(index, 0, SIZES.size() - 1))
	apply()


static func is_vsync() -> bool:
	return bool(WindowLayout.get_setting(SECTION, "vsync", true))


static func set_vsync(on: bool) -> void:
	WindowLayout.set_setting(SECTION, "vsync", on)
	apply()


## Field of view of the dungeon camera in degrees (the player reads it, Game.fov_changed).
static func get_fov() -> float:
	return clampf(float(WindowLayout.get_setting(SECTION, "fov", FOV_DEFAULT)), FOV_MIN, FOV_MAX)


static func set_fov(degrees: float) -> void:
	WindowLayout.set_setting(SECTION, "fov", clampf(degrees, FOV_MIN, FOV_MAX))
	Game.fov_changed.emit(get_fov())


static func get_aspect() -> String:
	var aspect: String = String(WindowLayout.get_setting(SECTION, "aspect", ASPECT_DEFAULT))
	return aspect if ASPECTS.has(aspect) else ASPECT_DEFAULT


## Sets the aspect ratio (ASPECTS); the dungeon follows at once (Game.aspect_changed).
static func set_aspect(aspect: String) -> void:
	if not ASPECTS.has(aspect):
		return
	WindowLayout.set_setting(SECTION, "aspect", aspect)
	Game.aspect_changed.emit()


## Width / height of an aspect ("4:3" -> 1.333); 0 for "screen" (use the window's own ratio).
static func aspect_ratio(aspect: String) -> float:
	var parts: PackedStringArray = aspect.split(":")
	if parts.size() != 2 or not parts[0].is_valid_int() or not parts[1].is_valid_int() or int(parts[1]) <= 0:
		return 0.0
	return float(int(parts[0])) / float(int(parts[1]))


## Size and horizontal scale of the 3D view inside an `area` (the screen in canvas units): the
## view is `area.y` high and as wide as the aspect wants; the scale stretches it over `area.x`.
## Returns [size: Vector2, scale: Vector2].
static func view_fit(area: Vector2, aspect: String) -> Array[Vector2]:
	var ratio: float = aspect_ratio(aspect)
	if ratio <= 0.0 or area.y <= 0.0:
		return [area, Vector2.ONE]
	var width: float = maxf(1.0, roundf(area.y * ratio))
	return [Vector2(width, area.y), Vector2(area.x / width, 1.0)]


static func apply() -> void:
	# Headless, or a picture tool started with map_tools/bg_godot.sh (window off screen, no focus).
	if DisplayServer.get_name() == "headless" or OS.get_environment("SMITHY_BACKGROUND") == "1":
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if is_vsync() else DisplayServer.VSYNC_DISABLED)
	match get_mode():
		"fullscreen":
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
		"borderless":
			# A window without frame that covers the whole screen.
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
			var screen: int = DisplayServer.window_get_current_screen()
			DisplayServer.window_set_position(DisplayServer.screen_get_position(screen))
			DisplayServer.window_set_size(DisplayServer.screen_get_size(screen))
		_:
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			var window_size: Vector2i = SIZES[get_size_index()]
			var screen: int = DisplayServer.window_get_current_screen()
			var area: Rect2i = DisplayServer.screen_get_usable_rect(screen)
			window_size = window_size.min(area.size)
			DisplayServer.window_set_size(window_size)
			DisplayServer.window_set_position(area.position + (area.size - window_size) / 2)
