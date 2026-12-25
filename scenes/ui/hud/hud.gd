class_name Hud
extends CanvasLayer
## Everything drawn over the 3D view: hearts (top left), bombs / keys, the potion taken along
## (picture + key, only with a potion; Q drinks it), the map (Minimap, M), the
## crosshair, collected items, the boss's life bar, the charge bar (Glutsammler), the name of a
## new item or synergy, short messages, the red flash when hit and "[F] Mit dem Händler handeln"
## near the merchant of the dungeon shop (Dungeon.near_merchant), the bullets of the AK-47
## (bottom right, only with it; the charge bar shows the reload). Only shows values; the rules are
## in RunState and Dungeon.

const BANNER_TIME: float = 3.0
const MESSAGE_TIME: float = 2.2
## Colour of the life bar for the boss (as in hud.tscn) and for a leader (mini boss).
const BOSS_BAR_COLOR := Color(1, 0.35, 0.3, 1)
const LEADER_BAR_COLOR := Color(1, 0.8, 0.25, 1)
## Seconds the leader's bar fills up when it comes.
const LEADER_FILL_TIME: float = 0.6
const ITEM_ICON_SIZE := Vector2(16, 16)

var run: RunState
var dungeon: Dungeon
var player: Player

var _boss: Enemy = null
## Seconds the boss bar still fills up after the boss came (BossAltar.WAKE_TIME).
var _boss_fill_left: float = 0.0
var _banner_tween: Tween
var _message_tween: Tween
## The guide's box (show_guide; null until the guide shows a line).
var guide_box: PanelContainer = null
var _guide_label: Label
## The potion taken along (built in code under the counters): picture and key.
var _potion_row: HBoxContainer
var _potion_icon: TextureRect
var _potion_key: Label
## Egon's contract of this run, one line (hidden without one).
var _contract_line: Label
## The dodge (Shift) and whether it is ready.
var _dodge_icon: DodgeIcon
## Values of the run under the counters; at an item pedestal what the item would change.
var _stat_list: StatList
## Damage per second, top middle (coloured by tier).
var _dps_meter: DpsMeter
## Smoke over the screen while the player is blind (BossSmoke).
var _smoke: SmokeScreen
## The item shown in the preview ("" = none) and the time to the next pedestal check.
var _preview_id: String = ""
var _preview_check: float = 0.0
const PREVIEW_CHECK_TIME: float = 0.15
## "[F] Mit dem Händler handeln" / "Kiste öffnen" / "Tür aufschließen" (built in code, bottom middle).
var talk_prompt: Label
## What the talk prompt shows now ("merchant", "chest", "door").
var _talk_kind: String = "merchant"
## "+2 Rattenfell" lines (right of the middle), newest at the bottom.
var _loot_popups: VBoxContainer
## Red pulsing edge while life is low (≤ LOW_LIFE_HALVES).
var _low_life: TextureRect
## AK-47: "30 / 30" bottom right (hidden without it).
var ammo_label: Label
var _low_tween: Tween
const LOW_LIFE_HALVES: int = 2
const POPUP_TIME: float = 1.6
## Everything of the HUD lies on this area: it gets the size and stretch of the 3D view
## (fit_screen, e.g. 4:3 stretched like in CS2).
@onready var screen: Control = $Screen
@onready var _crosshair: Crosshair = $Screen/Crosshair
@onready var _hearts: HeartBar = %Hearts
@onready var _bombs: Label = %Bombs
@onready var _keys: Label = %Keys
@onready var _minimap: Minimap = %Minimap
@onready var _items: HBoxContainer = %Items
@onready var _boss_box: Control = %BossBox
@onready var _boss_name: Label = %BossName
@onready var _boss_bar: ProgressBar = %BossBar
@onready var _charge: ProgressBar = %Charge
@onready var _banner: Control = %Banner
@onready var _banner_title: Label = %BannerTitle
@onready var _banner_text: Label = %BannerText
@onready var _message: Label = %Message
@onready var _hurt: ColorRect = %Hurt
@onready var _fade: ColorRect = %Fade


func setup(run_state: RunState, the_dungeon: Dungeon, the_player: Player) -> void:
	run = run_state
	dungeon = the_dungeon
	player = the_player
	_hearts.setup(run)
	_minimap.setup(dungeon, player)
	run.changed.connect(_update_counters)
	run.item_added.connect(_on_item_added)
	run.items_cleared.connect(_on_items_cleared)
	run.unlocked.connect(_on_unlocked)
	run.achievement_reached.connect(_on_achievement_reached)
	run.synergy_found.connect(_on_synergy_found)
	dungeon.boss_appeared.connect(_on_boss_appeared)
	# The boss hall scene: only the picture, no HUD.
	dungeon.cutscene_changed.connect(func(active: bool) -> void: visible = not active)
	dungeon.boss_defeated.connect(_boss_box.hide)
	dungeon.leader_appeared.connect(_on_leader_appeared)
	dungeon.leader_defeated.connect(func() -> void:
		if _boss == null or not is_instance_valid(_boss) or _boss.is_leader:
			_boss_box.hide())
	dungeon.message.connect(show_message)
	player.hurt.connect(_on_hurt)
	player.potion_tried.connect(_on_potion_tried)
	_dodge_icon = DodgeIcon.new()
	_dodge_icon.player = player
	_bombs.get_parent().get_parent().add_child(_dodge_icon)
	_build_potion_row()
	_build_contract_line()
	_build_depth_line()
	_stat_list = StatList.new()
	_bombs.get_parent().get_parent().add_child(_stat_list)
	_dps_meter = DpsMeter.new()
	screen.add_child(_dps_meter)
	dungeon.enemy_damaged.connect(func(_enemy: Enemy, amount: float, _killed: bool) -> void: _dps_meter.add_hit(amount))
	_build_talk_prompt()
	_build_loot_popups()
	_build_low_life()
	_smoke = SmokeScreen.new()
	screen.add_child(_smoke)
	screen.move_child(_smoke, _hurt.get_index() + 1)
	_build_ammo()
	run.loot_picked.connect(_on_loot_picked)
	dungeon.enemy_damaged.connect(func(_enemy: Enemy, _amount: float, killed: bool) -> void: _crosshair.show_hit(killed))
	player.weapon.charge_changed.connect(_on_charge_changed)
	_boss_box.hide()
	_charge.hide()
	_banner.modulate.a = 0.0
	_message.modulate.a = 0.0
	_update_counters()
	for id: String in run.items:
		_add_item_icon(id)
	var number: int = run.floor_index + 1
	var area: String = Language.translate(String(dungeon.floor_data.get("name", "")))
	if bool(dungeon.floor_data.get("night", false)):
		area = "%s · %s" % [area, Language.translate("Nacht")]
	show_banner(Language.translate("Ebene %d") % number, area)
	_fade.color.a = 1.0
	create_tween().tween_property(_fade, "color:a", 0.0, 0.6)


## Size and stretch of the HUD, like the 3D view (RunScene.fit_view, DisplaySettings.view_fit).
func fit_screen(area_size: Vector2, stretch: Vector2) -> void:
	screen.set_anchors_preset(Control.PRESET_TOP_LEFT)
	screen.position = Vector2.ZERO
	screen.scale = stretch
	screen.size = area_size


## The DPS meter (tests).
func get_dps_meter() -> DpsMeter:
	return _dps_meter


## The values list (tests).
func get_stat_list() -> StatList:
	return _stat_list


func toggle_map() -> void:
	_minimap.toggle()


func is_map_open() -> bool:
	return _minimap.expanded


func _process(delta: float) -> void:
	_refresh_talk_prompt()
	if _smoke and player:
		_smoke.amount = player.blindness()
	# Which item pedestal is near (not every frame: it walks the pedestals).
	_preview_check -= delta
	if _preview_check <= 0.0:
		_preview_check = PREVIEW_CHECK_TIME
		var pedestal: Pedestal = dungeon.near_item_pedestal()
		var id: String = pedestal.item_id if pedestal else ""
		if id != _preview_id:
			_preview_id = id
			_stat_list.refresh(run, _preview_id)
	if _boss_fill_left > 0.0:
		_boss_fill_left -= delta
	elif _boss and is_instance_valid(_boss) and _boss.alive:
		_boss_bar.value = _boss.hp / _boss.max_hp * 100.0


func _update_counters() -> void:
	_bombs.text = "%02d" % run.bombs
	_keys.text = "%02d" % run.keys
	_refresh_potion()
	if _dodge_icon:
		_dodge_icon.refresh()
	if _stat_list:
		_stat_list.refresh(run, _preview_id)
	_refresh_low_life()


func _build_potion_row() -> void:
	_potion_row = HBoxContainer.new()
	_potion_row.name = "PotionRow"
	_potion_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_potion_row.add_theme_constant_override("separation", 3)
	_potion_icon = TextureRect.new()
	_potion_icon.custom_minimum_size = ITEM_ICON_SIZE
	_potion_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_potion_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_potion_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_potion_row.add_child(_potion_icon)
	_potion_key = Label.new()
	_potion_key.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_potion_key.add_theme_font_size_override("font_size", 12)
	_potion_key.add_theme_constant_override("outline_size", 4)
	_potion_row.add_child(_potion_key)
	_bombs.get_parent().get_parent().add_child(_potion_row)
	_refresh_potion()


## Egon's contract: name and how far it is, gold; green when done, red when failed.
func _build_contract_line() -> void:
	_contract_line = Label.new()
	_contract_line.name = "ContractLine"
	_contract_line.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_contract_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_contract_line.add_theme_font_size_override("font_size", 11)
	_contract_line.add_theme_constant_override("outline_size", 4)
	_bombs.get_parent().get_parent().add_child(_contract_line)
	if run.contract:
		run.contract.changed.connect(_refresh_contract)
		run.contract.decided.connect(_on_contract_decided)
	_refresh_contract()


## The endless dungeon: what is dangerous on this floor, red.
func _build_depth_line() -> void:
	var dangers: PackedStringArray = EndlessDepth.danger_texts(run.depth)
	if dangers.is_empty():
		return
	var line := Label.new()
	line.name = "DepthLine"
	line.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.text = "\n".join(dangers)
	line.add_theme_font_size_override("font_size", 11)
	line.add_theme_constant_override("outline_size", 4)
	line.add_theme_color_override("font_color", Color(1.0, 0.45, 0.4))
	_bombs.get_parent().get_parent().add_child(line)


func _refresh_contract() -> void:
	_contract_line.visible = run.contract != null
	if run.contract == null:
		return
	_contract_line.text = run.contract.line()
	var color := Color(1.0, 0.86, 0.45)
	if run.contract.state == ContractTracker.State.WON:
		color = Color(0.5, 1.0, 0.45)
	elif run.contract.state == ContractTracker.State.FAILED:
		color = Color(1.0, 0.45, 0.4)
	_contract_line.add_theme_color_override("font_color", color)


func _on_contract_decided(won: bool) -> void:
	if won:
		show_message("Auftrag erfüllt!")
	else:
		show_message("Auftrag verpatzt!")
	AudioManager.play_sound("quest_done" if won else "denied")


func _build_loot_popups() -> void:
	_loot_popups = VBoxContainer.new()
	_loot_popups.name = "LootPopups"
	_loot_popups.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_loot_popups.alignment = BoxContainer.ALIGNMENT_END
	_loot_popups.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	_loot_popups.offset_left = -170
	_loot_popups.offset_right = -10
	_loot_popups.offset_top = -10
	_loot_popups.offset_bottom = 90
	screen.add_child(_loot_popups)


## "+2 Rattenfell" in the rarity colour of the loot: pops in, stays, fades.
func _on_loot_picked(id: String, count: int) -> void:
	var data: Dictionary = Content.material(id)
	var line := Label.new()
	line.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	line.text = "+%d %s" % [count, Language.translate(String(data.get("name", id)))]
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	line.add_theme_font_size_override("font_size", 12)
	line.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3) if id == Bag.GOLD else Rarity.color(int(data.get("rarity", 1))))
	line.add_theme_color_override("font_outline_color", Color.BLACK)
	line.add_theme_constant_override("outline_size", 4)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_loot_popups.add_child(line)
	while _loot_popups.get_child_count() > 5:
		_loot_popups.get_child(0).free()
	line.pivot_offset = Vector2(160, 8)
	line.scale = Vector2(1.4, 1.4)
	var tween := line.create_tween()
	tween.tween_property(line, "scale", Vector2.ONE, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(POPUP_TIME)
	tween.tween_property(line, "modulate:a", 0.0, 0.4)
	tween.tween_callback(line.queue_free)


## A red glow around the edges (radial gradient), shown and pulsing while life is low.
func _build_low_life() -> void:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.62, 1.0])
	gradient.colors = PackedColorArray([Color(0.8, 0.0, 0.0, 0.0), Color(0.8, 0.0, 0.0, 0.0), Color(0.85, 0.05, 0.05, 0.5)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 1.0)
	texture.width = 64
	texture.height = 36
	_low_life = TextureRect.new()
	_low_life.name = "LowLife"
	_low_life.texture = texture
	_low_life.stretch_mode = TextureRect.STRETCH_SCALE
	_low_life.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_low_life.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_low_life.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_low_life.modulate.a = 0.0
	_low_life.hide()
	screen.add_child(_low_life)
	# Behind everything else of the HUD (it is a child of `screen`, not of the HUD itself).
	screen.move_child(_low_life, 0)


func _build_ammo() -> void:
	ammo_label = Label.new()
	ammo_label.name = "Ammo"
	# Only numbers: nothing to translate.
	ammo_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	ammo_label.add_theme_font_size_override("font_size", 20)
	ammo_label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	ammo_label.add_theme_constant_override("outline_size", 4)
	ammo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ammo_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	ammo_label.offset_left = -110.0
	ammo_label.offset_top = -30.0
	ammo_label.offset_right = -10.0
	ammo_label.offset_bottom = -6.0
	ammo_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ammo_label.hide()
	screen.add_child(ammo_label)
	player.weapon.rifle.ammo_changed.connect(_on_ammo_changed)


## `ammo` < 0: the AK-47 is gone. Red when the magazine is almost empty.
func _on_ammo_changed(ammo: int, magazine: int) -> void:
	ammo_label.visible = ammo >= 0
	ammo_label.text = "%d / %d" % [ammo, magazine]
	ammo_label.add_theme_color_override("font_color", Color(1.0, 0.35, 0.3) if ammo * 5 <= magazine else Color(1.0, 0.95, 0.85))


## Low life (red + blue halves ≤ LOW_LIFE_HALVES, more than one heart in all): the edge pulses
## like a heartbeat and the hearts beat with it.
func _refresh_low_life() -> void:
	if _low_life == null:
		return
	var low: bool = run.health + run.blue <= LOW_LIFE_HALVES and run.health > 0 and run.max_hearts > 1
	if low == _low_life.visible:
		return
	_low_life.visible = low
	if _low_tween:
		_low_tween.kill()
	_hearts.scale = Vector2.ONE
	if not low:
		return
	_hearts.pivot_offset = Vector2(8, 8)
	_low_tween = create_tween().set_loops()
	_low_tween.tween_property(_low_life, "modulate:a", 1.0, 0.18)
	_low_tween.parallel().tween_property(_hearts, "scale", Vector2.ONE * 1.12, 0.18)
	_low_tween.tween_property(_low_life, "modulate:a", 0.35, 0.5)
	_low_tween.parallel().tween_property(_hearts, "scale", Vector2.ONE, 0.5)


## true while the low-life warning shows (tests).
func is_low_life_shown() -> bool:
	return _low_life != null and _low_life.visible


## The hint at the bottom: [F] trade with the merchant, open a chest, unlock a door or offer at the Blutaltar
## (DungeonChests.interact_kind); the text only changes when what is near changes.
func _refresh_talk_prompt() -> void:
	var kind: String = "merchant" if dungeon.near_merchant() else dungeon.chests.interact_kind()
	if kind.is_empty() and dungeon.extra_rooms.near_altar():
		kind = "altar"
	talk_prompt.visible = not kind.is_empty()
	if kind == _talk_kind or kind.is_empty():
		return
	_talk_kind = kind
	var text: String = Language.translate("Mit dem Händler handeln")
	if kind == "chest":
		text = Language.translate("Kiste öffnen")
	elif kind == "door":
		text = Language.translate("Tür aufschließen")
	elif kind == "altar":
		text = Language.translate("Am Blutaltar opfern")
	talk_prompt.text = "[%s] %s" % [Controls.binding_name(Controls.TALK), text]


func _build_talk_prompt() -> void:
	talk_prompt = Label.new()
	talk_prompt.name = "TalkPrompt"
	talk_prompt.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	talk_prompt.text = "[%s] %s" % [Controls.binding_name(Controls.TALK), Language.translate("Mit dem Händler handeln")]
	talk_prompt.add_theme_font_size_override("font_size", 12)
	talk_prompt.add_theme_color_override("font_color", Color(1.0, 0.88, 0.45))
	talk_prompt.add_theme_color_override("font_outline_color", Color.BLACK)
	talk_prompt.add_theme_constant_override("outline_size", 4)
	talk_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	talk_prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	talk_prompt.offset_top = -78
	talk_prompt.offset_bottom = -62
	talk_prompt.offset_left = -160
	talk_prompt.offset_right = 160
	talk_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	talk_prompt.hide()
	screen.add_child(talk_prompt)


## Shows the first potion taken along (none: the row is hidden).
func _refresh_potion() -> void:
	if _potion_row == null:
		return
	_potion_row.visible = not run.potions.is_empty()
	if run.potions.is_empty():
		return
	var path: String = String(Content.potion(String(run.potions[0]["id"])).get("icon", ""))
	_potion_icon.texture = load(path) as Texture2D if ResourceLoader.exists(path) else null
	var count: String = " ×%d" % run.potions.size() if run.potions.size() > 1 else ""
	_potion_key.text = "[%s]%s" % [Controls.binding_name(Controls.POTION), count]


func _on_potion_tried(drunk: bool) -> void:
	if drunk:
		_hurt.color = Color(0.3, 1.0, 0.4, 0.35)
		create_tween().tween_property(_hurt, "color:a", 0.0, 0.5)
	elif run.potions.is_empty():
		show_message("Kein Trank dabei")
	else:
		show_message("Du bist schon gesund")


## Big text in the upper middle (new item, synergy, floor name), fades out by itself.
func show_banner(title: String, text: String) -> void:
	_banner_title.text = title
	_banner_text.text = text
	if _banner_tween:
		_banner_tween.kill()
	_banner.modulate.a = 1.0
	_banner_tween = create_tween()
	_banner_tween.tween_interval(BANNER_TIME)
	_banner_tween.tween_property(_banner, "modulate:a", 0.0, 0.6)


## The guide of the first run (DungeonGuide): one line in a box at the top middle, until the
## next step ("" hides it). `text` is already translated.
func show_guide(text: String) -> void:
	if guide_box == null:
		guide_box = PanelContainer.new()
		guide_box.name = "GuideBox"
		guide_box.theme_type_variation = &"HudPanel"
		guide_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		guide_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
		guide_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
		guide_box.offset_top = 38
		_guide_label = Label.new()
		_guide_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		_guide_label.add_theme_font_size_override("font_size", 12)
		_guide_label.add_theme_color_override("font_color", Color(0.6, 1.0, 0.65))
		_guide_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_guide_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_guide_label.custom_minimum_size = Vector2(260, 0)
		guide_box.add_child(_guide_label)
		screen.add_child(guide_box)
	guide_box.visible = not text.is_empty()
	if text.is_empty():
		return
	_guide_label.text = text
	guide_box.reset_size()
	guide_box.offset_left = -guide_box.get_combined_minimum_size().x / 2.0
	guide_box.offset_right = guide_box.get_combined_minimum_size().x / 2.0
	# A little hop, so the new step catches the eye.
	guide_box.pivot_offset = guide_box.get_combined_minimum_size() / 2.0
	guide_box.scale = Vector2(1.15, 1.15)
	create_tween().tween_property(guide_box, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Short line at the bottom ("Du brauchst einen Schlüssel"). `text` is the German key.
func show_message(text: String) -> void:
	_message.text = Language.translate(text)
	if _message_tween:
		_message_tween.kill()
	_message.modulate.a = 1.0
	_message_tween = create_tween()
	_message_tween.tween_interval(MESSAGE_TIME)
	_message_tween.tween_property(_message, "modulate:a", 0.0, 0.5)


## Black over everything (floor change); returns when it is dark.
func fade_out(time: float) -> void:
	var tween := create_tween()
	tween.tween_property(_fade, "color:a", 1.0, time)
	await tween.finished


func _on_item_added(id: String) -> void:
	var data: Dictionary = Content.item(id)
	show_banner(Language.translate(String(data.get("name", id))), (Language.translate(String(data.get("desc", ""))) + "\n" + ShotStats.status_text(id)).strip_edges())
	_add_item_icon(id)


## An item or a character (data/characters.json) was unlocked: only a melody now; its window
## (UnlockPopup) waits until the bag (Tab) is open or the shop comes.
func _on_unlocked(id: String) -> void:
	UnlockPopup.note("item:" + id)


func _on_achievement_reached(id: String) -> void:
	show_achievement(id)


## An achievement was reached (data/achievements.json): melody now, the window later (UnlockPopup).
func show_achievement(id: String) -> void:
	UnlockPopup.note("achievement:" + id)


func _on_items_cleared() -> void:
	for icon: Node in _items.get_children():
		icon.queue_free()


func _on_synergy_found(id: String) -> void:
	var data: Dictionary = Content.synergies().get(id, {})
	AudioManager.play_sound("synergy")
	# Comes right after the item banner; waits so both can be read.
	await get_tree().create_timer(1.6, false).timeout
	show_banner(Language.translate("Synergie: %s!") % Language.translate(String(data.get("name", id))), Language.translate(String(data.get("desc", ""))))


func _add_item_icon(id: String) -> void:
	var texture := load(String(Content.item(id).get("icon", ""))) as Texture2D
	if texture == null:
		return
	var icon := TextureRect.new()
	icon.texture = texture
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = ITEM_ICON_SIZE
	icon.tooltip_text = Language.translate(String(Content.item(id).get("name", id)))
	_items.add_child(icon)


func _on_boss_appeared(boss: Enemy) -> void:
	_boss = boss
	_boss_name.text = Language.translate(String(boss.data.get("name", "")))
	_boss_bar.modulate = BOSS_BAR_COLOR
	# The bar fills up while the boss wakes (it gets its life).
	_boss_bar.value = 0.0
	_boss_fill_left = BossAltar.WAKE_TIME
	create_tween().tween_property(_boss_bar, "value", 100.0, BossAltar.WAKE_TIME)
	_show_phase_marks(true)
	_boss_box.show()


## Thin marks on the boss bar where its phases begin (enemies.json boss_phases "at"); not for
## leaders.
func _show_phase_marks(shown: bool) -> void:
	for mark: Node in _boss_bar.get_children():
		if mark.has_meta("phase_mark"):
			mark.queue_free()
	if not shown:
		return
	for at: Variant in BossBrain.phase_rules().get("at", []):
		var mark := ColorRect.new()
		mark.set_meta("phase_mark", true)
		mark.color = Color(1, 1, 1, 0.8)
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mark.anchor_left = float(at)
		mark.anchor_right = float(at)
		mark.anchor_top = 0.0
		mark.anchor_bottom = 1.0
		mark.offset_left = 0.0
		mark.offset_right = 1.0
		_boss_bar.add_child(mark)


## The leader (mini boss) of the floor: the same bar as the boss, golden, filling up quickly.
func _on_leader_appeared(leader: Enemy) -> void:
	_boss = leader
	_boss_name.text = Language.translate("Anführer: %s") % Language.translate(String(leader.data.get("name", "")))
	_boss_bar.modulate = LEADER_BAR_COLOR
	_show_phase_marks(false)
	_boss_bar.value = 0.0
	_boss_fill_left = LEADER_FILL_TIME
	create_tween().tween_property(_boss_bar, "value", 100.0, LEADER_FILL_TIME)
	_boss_box.show()


func _on_hurt() -> void:
	_hurt.color = Color(0.85, 0.05, 0.05, 0.45)
	create_tween().tween_property(_hurt, "color:a", 0.0, 0.4)


func _on_charge_changed(amount: float) -> void:
	_charge.visible = amount > 0.0
	_charge.value = amount * 100.0
