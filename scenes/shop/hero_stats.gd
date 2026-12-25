class_name HeroStats
extends PanelContainer
## Right of the hero in Egon's shop (tab Ausrüstung): the values the next run starts with, from
## what is worn and the skills (a RunState built like Game.start_new_run: use_gear + use_skills).
## Next to Glück a "(?)": hovering it explains luck with the real chances (data/loot.json,
## floors.json room_drops, chests.json, player.json luck_drop, ShotStats.luck_per_point).
## Only shows; the rules stay in RunState / Dungeon.

const TITLE_COLOR := Color(1, 0.86, 0.55)
const NAME_COLOR := Color(0.8, 0.74, 0.66)
const VALUE_COLOR := Color(1.0, 0.95, 0.85)
const HELP_COLOR := Color(0.55, 0.85, 1.0)
const FONT_SIZE: int = 11

var _grid: GridContainer
## The "(?)" next to Glück (its tooltip is the luck help).
var _luck_help: Label


func _ready() -> void:
	theme_type_variation = &"HudPanel"
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	add_child(column)
	var title := _label(Language.translate("Werte"), 11, TITLE_COLOR)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	_grid = GridContainer.new()
	_grid.name = "Grid"
	_grid.columns = 2
	_grid.add_theme_constant_override("h_separation", 4)
	_grid.add_theme_constant_override("v_separation", 1)
	column.add_child(_grid)
	refresh()


## Builds the rows again from what is worn now.
func refresh() -> void:
	if _grid == null:
		return
	for child: Node in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	var run: RunState = preview_run()
	var s: ShotStats = run.stats
	_row(Language.translate("Herzen"), PauseMenu.format_number(run.max_hearts + run.blue / 2.0))
	_row(Language.translate("Schild-Herzen"), PauseMenu.format_number(run.shield / 2.0))
	_row(Language.translate("Schaden"), PauseMenu.format_number(s.damage))
	_row(Language.translate("Angriffstempo"), "%s/s" % PauseMenu.format_number(1.0 / s.fire_delay))
	_row(Language.translate("Tempo"), PauseMenu.format_number(s.move_speed))
	_row(Language.translate("Reichweite"), "%s m" % PauseMenu.format_number(s.reach))
	_row(Language.translate("Ausweichen"), Language.translate("alle %s s") % PauseMenu.format_number(s.dodge_wait))
	# Glück with its "(?)".
	var name_box := HBoxContainer.new()
	name_box.add_theme_constant_override("separation", 2)
	name_box.add_child(_label(Language.translate("Glück"), FONT_SIZE, NAME_COLOR))
	_luck_help = _label("(?)", FONT_SIZE, HELP_COLOR)
	_luck_help.name = "LuckHelp"
	_luck_help.mouse_filter = Control.MOUSE_FILTER_STOP
	_luck_help.mouse_default_cursor_shape = Control.CURSOR_HELP
	_luck_help.tooltip_text = luck_help(s.luck)
	name_box.add_child(_luck_help)
	_grid.add_child(name_box)
	_grid.add_child(_label(PauseMenu.format_number(s.luck), FONT_SIZE, VALUE_COLOR))


func get_luck_help() -> Label:
	return _luck_help


## The run as it would start now (like Game.start_new_run, without the bag).
static func preview_run() -> RunState:
	var run := RunState.new(0)
	# Only a look: the relics worn must not count as found in the Lexikon.
	run.record_progress = false
	run.use_gear(MetaState.equipment())
	run.use_skills()
	return run


## What luck does, with the real numbers for `luck` points (translated, one line each).
static func luck_help(luck: float) -> String:
	var loot: Dictionary = Content.get_file("loot")
	var luck_bonus: float = float(loot.get("luck_bonus", 0.03)) * luck
	var luck_drop: float = float((Content.player().get("effects", {}) as Dictionary).get("luck_drop", 0.08))
	var coins: float = float((loot.get("coins", {}) as Dictionary).get("chance", 0.0))
	var room_chance: float = float((Content.floors_extra("room_drops") as Dictionary).get("chance", 0.4))
	var budget: Dictionary = loot.get("room_budget", {})
	var drops: int = int(budget.get("drops", 1))
	var key_chance: float = float(loot.get("key_chance", 0.0))
	var lines: Array[String] = []
	lines.append(Language.translate("Glück macht vieles etwas wahrscheinlicher. Mit deinem Glück (%s):") % PauseMenu.format_number(luck))
	lines.append(Language.translate("• Beute von Gegnern: +%s %% auf jede Chance") % _pct(luck_bonus))
	lines.append(Language.translate("• Münzen von Gegnern: %s %% (ohne Glück %s %%)") % [_pct(coins + luck_bonus), _pct(coins)])
	lines.append(Language.translate("• Herz oder Bombe von Gegnern: +%s %%") % _pct(luck * luck_drop * 0.5))
	lines.append(Language.translate("• Belohnung beim Räumen eines Raums: %s %% (ohne Glück %s %%)") % [_pct(room_chance + luck * luck_drop), _pct(room_chance)])
	lines.append(Language.translate("• Dinge je Raum höchstens: %d (ohne Glück %d)") % [maxi(0, drops + int(floorf(luck * float(budget.get("luck_extra", 0.0))))), drops])
	lines.append(Language.translate("• Item-Wirkungen wie Brennen oder Gift: +%s %%") % _pct(luck * ShotStats.luck_per_point()))
	lines.append(Language.translate("Schlüssel:"))
	var key_lucky: float = Dungeon.key_chance_for(luck)
	var one_in: int = roundi(1.0 / key_lucky) if key_lucky > 0.0 else 0
	lines.append(Language.translate("• von jedem normalen Gegner: %s %% (etwa 1 von %d, ohne Glück %s %%)") % [_pct(key_lucky), one_in, _pct(key_chance)])
	lines.append(Language.translate("• im Geheimraum: %s") % _key_list((loot.get("secret_room", {}) as Dictionary).get("keys", []), luck_bonus))
	var mystery: Dictionary = ((Content.get_file("chests").get("kinds", {}) as Dictionary).get("mystery", {}) as Dictionary)
	lines.append(Language.translate("• goldene Mysterium-Truhe: %s") % _key_list(mystery.get("keys", []), luck_bonus))
	lines.append(Language.translate("Glück gibt es von Items, von Ausrüstung (Kapuze, Diebeshand, Glücksschuh) und vom Skill Glückspilz."))
	return "\n".join(lines)


## "Schlüssel 35 %, Eisenschlüssel 5 %" from [[id, chance], …] (+ `bonus`, at most 100 %).
static func _key_list(entries: Array, bonus: float) -> String:
	var parts: Array[String] = []
	for entry: Variant in entries:
		var pair: Array = entry
		if pair.size() < 2:
			continue
		var name: String = Language.translate(String(Content.material(String(pair[0])).get("name", pair[0])))
		parts.append("%s %s %%" % [name, _pct(float(pair[1]) + bonus)])
	return ", ".join(parts)


## 0.035 -> "3,5" style text (format_number), at most 100.
static func _pct(chance: float) -> String:
	return PauseMenu.format_number(clampf(chance, 0.0, 1.0) * 100.0)


func _row(text: String, value: String) -> void:
	_grid.add_child(_label(text, FONT_SIZE, NAME_COLOR))
	var number := _label(value, FONT_SIZE, VALUE_COLOR)
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_grid.add_child(number)


func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
