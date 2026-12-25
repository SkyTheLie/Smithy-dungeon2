class_name Controls
extends RefCounted
## The key bindings of the game, registered once at the start (Game._ready), so they are in one
## place and work in tests too:
##   W A S D / arrow keys  walk          left mouse button  shoot (hold: beam / charge)
##   E  bomb                             Tab  bag (inventory)     M  big map      Esc  pause
##   P  admin menu (only in debug builds: started from the editor): travel, items, gear, cheats
##   Shift  dodge (everybody)                         Q  drink a potion
##   F  talk (to the merchant in the dungeon shop: his trade window)
##   With the AK-47 (rifle mode, CsMovement): Space jump, Ctrl crouch, R reload, Shift walk.
## The first key of every action in REBINDABLE can be changed in the settings (tab "Steuerung",
## like in Smithy); it is saved in user://settings.cfg section "keys" (action -> physical key, or
## minus the mouse button: -2 = right click). Besides keys, the right, middle and side mouse
## buttons can be bound (MOUSE_BINDABLE); the left one stays for shooting. The other keys
## (arrow keys) stay.

const MOVE_FORWARD: StringName = &"move_forward"
const MOVE_BACK: StringName = &"move_back"
const MOVE_LEFT: StringName = &"move_left"
const MOVE_RIGHT: StringName = &"move_right"
const SHOOT: StringName = &"shoot"
const BOMB: StringName = &"bomb"
const MAP: StringName = &"map"
## Tab: the bag window (loot, drag and drop).
const BAG: StringName = &"bag"
const PAUSE: StringName = &"pause"
const TEST_ROOM: StringName = &"test_room"
## Shift: dodge (everybody; with an item that has "blink": jump to the crosshair).
const DASH: StringName = &"dash"
## Q: drinks the potion of the potion place (RunState.drink_potion).
const POTION: StringName = &"potion"
## F: talk to the merchant of the dungeon shop (Dungeon.near_merchant).
const TALK: StringName = &"talk"
## AK-47 only (rifle mode): Space jumps, Ctrl crouches, R reloads.
const JUMP: StringName = &"jump"
const CROUCH: StringName = &"crouch"
const RELOAD: StringName = &"reload"

const SETTINGS_SECTION: String = "keys"
## The keys of every action at the start; the first one can be changed (REBINDABLE).
const DEFAULT_KEYS: Dictionary = {
	MOVE_FORWARD: [KEY_W, KEY_UP],
	MOVE_BACK: [KEY_S, KEY_DOWN],
	MOVE_LEFT: [KEY_A, KEY_LEFT],
	MOVE_RIGHT: [KEY_D, KEY_RIGHT],
	BOMB: [KEY_E],
	MAP: [KEY_M],
	BAG: [KEY_TAB],
	PAUSE: [KEY_ESCAPE],
	TEST_ROOM: [KEY_P],
	DASH: [KEY_SHIFT],
	POTION: [KEY_Q],
	TALK: [KEY_F],
	JUMP: [KEY_SPACE],
	CROUCH: [KEY_CTRL],
	RELOAD: [KEY_R],
}
## Actions whose first key can be changed in the settings, in the order shown there.
const REBINDABLE: Array[StringName] = [MOVE_FORWARD, MOVE_BACK, MOVE_LEFT, MOVE_RIGHT, BOMB, BAG, MAP, DASH, POTION, TALK, JUMP, CROUCH, RELOAD]


## Mouse buttons that can be bound to an action (the left one shoots).
const MOUSE_BINDABLE: Array[MouseButton] = [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_XBUTTON1, MOUSE_BUTTON_XBUTTON2]


static func register() -> void:
	for action: StringName in DEFAULT_KEYS:
		_set_keys(action, _keys_of(action))
	_add_mouse(SHOOT, MOUSE_BUTTON_LEFT)


## The changeable (first) key of `action` now; KEY_NONE when it is on a mouse button.
static func get_key(action: StringName) -> Key:
	var first: int = _first_of(action)
	return first as Key if first > 0 else KEY_NONE


## The mouse button `action` is on, or MOUSE_BUTTON_NONE (it is on a key).
static func get_mouse(action: StringName) -> MouseButton:
	var first: int = _first_of(action)
	return -first as MouseButton if first < 0 else MOUSE_BUTTON_NONE


## What `action` is on, as shown to the player ("E", "Rechtsklick").
static func binding_name(action: StringName) -> String:
	var button: MouseButton = get_mouse(action)
	if button != MOUSE_BUTTON_NONE:
		return mouse_name(button)
	return key_name(get_key(action))


## Changes the first key of `action` and saves it. A key that another action already uses as its
## first key is taken from there (that one gets its default back), so no key does two things.
static func set_key(action: StringName, key: Key) -> void:
	if key == KEY_NONE:
		return
	_set_first(action, int(key))


## Puts `action` on a mouse button (MOUSE_BINDABLE only) instead of its first key; like set_key,
## another action on that button gets its default back.
static func set_mouse(action: StringName, button: MouseButton) -> void:
	if not MOUSE_BINDABLE.has(button):
		return
	_set_first(action, -int(button))


static func _set_first(action: StringName, code: int) -> void:
	if not REBINDABLE.has(action):
		return
	for other: StringName in REBINDABLE:
		if other != action and _first_of(other) == code:
			WindowLayout.set_setting(SETTINGS_SECTION, String(other), null)
			_set_keys(other, _keys_of(other))
	WindowLayout.set_setting(SETTINGS_SECTION, String(action), code)
	_set_keys(action, _keys_of(action))


## The first binding of `action`: a key (> 0) or minus a mouse button (< 0).
static func _first_of(action: StringName) -> int:
	var saved: int = int(WindowLayout.get_setting(SETTINGS_SECTION, String(action), 0))
	if saved < 0 and REBINDABLE.has(action) and MOUSE_BINDABLE.has(-saved as MouseButton):
		return saved
	return int(_keys_of(action)[0])


## "Standard wiederherstellen": every key as at the start.
static func reset_keys() -> void:
	for action: StringName in REBINDABLE:
		WindowLayout.set_setting(SETTINGS_SECTION, String(action), null)
		_set_keys(action, _keys_of(action))


## The keys of `action`: the saved first key (if any), then the other default keys.
static func _keys_of(action: StringName) -> Array[Key]:
	var keys: Array[Key] = []
	for key: Variant in DEFAULT_KEYS.get(action, []):
		keys.append(key as Key)
	var saved: int = int(WindowLayout.get_setting(SETTINGS_SECTION, String(action), 0))
	if saved > 0 and REBINDABLE.has(action) and not keys.is_empty():
		keys[0] = saved as Key
	return keys


## Replaces the keyboard keys of `action` with `keys`. A rebindable action on a mouse button gets
## that button instead of its first key (the other keys stay).
static func _set_keys(action: StringName, keys: Array[Key]) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var rebindable: bool = REBINDABLE.has(action)
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventKey or (rebindable and event is InputEventMouseButton):
			InputMap.action_erase_event(action, event)
	var button: MouseButton = get_mouse(action) if rebindable else MOUSE_BUTTON_NONE
	for i in keys.size():
		if i == 0 and button != MOUSE_BUTTON_NONE:
			var click := InputEventMouseButton.new()
			click.button_index = button
			InputMap.action_add_event(action, click)
			continue
		var event := InputEventKey.new()
		event.physical_keycode = keys[i]
		InputMap.action_add_event(action, event)


static func _add_mouse(action: StringName, button: MouseButton) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == button:
			return
	var event := InputEventMouseButton.new()
	event.button_index = button
	InputMap.action_add_event(action, event)


## The name of a key as shown on the button ("W", "Tab", "Shift").
static func key_name(key: Key) -> String:
	return OS.get_keycode_string(key)


## The name of a mouse button as shown on the button (translated).
static func mouse_name(button: MouseButton) -> String:
	match button:
		MOUSE_BUTTON_RIGHT: return Language.translate("Rechtsklick")
		MOUSE_BUTTON_MIDDLE: return Language.translate("Mausrad-Klick")
		MOUSE_BUTTON_XBUTTON1: return Language.translate("Maustaste 4")
		MOUSE_BUTTON_XBUTTON2: return Language.translate("Maustaste 5")
	return Language.translate("Maustaste")
