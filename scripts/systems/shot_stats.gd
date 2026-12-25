class_name ShotStats
extends RefCounted
## Everything that decides how the player shoots and moves, worked out from the start values
## (data/player.json), the collected items and their synergies (RunState.compute_stats).
## Additive values are summed up, *_mult values multiplied, "spread" takes the largest value.
## "chance" of an item: flag -> probability per shot (e.g. {"dodge": 0.15}); several items with
## the same flag stack (1 - (1-a)(1-b)), luck raises every chance a little (roll()).
## Effects on enemies (player.json effects.status_flags: burn, poison, freeze …) are never sure:
## every item with one gives status_chance (10 %) per shot for it, stacking the same way.

const MODE_FIRE: String = "fire"
const MODE_BEAM: String = "beam"
const MODE_BOMB: String = "bomb"
## Sword / axe swing in front of the player (Krieger, melee items). Order: rifle > beam > bomb > melee > fire.
const MODE_MELEE: String = "melee"
## AK-47 (admin only): its own rules in `rifle` (Rifle shoots, CsMovement moves); every other
## shooting and walking value is left alone while it is on.
const MODE_RIFLE: String = "rifle"

## Numbers that items may change with "<name>" (add) or "<name>_mult" (multiply).
const NUMBERS: Array[String] = ["damage", "fire_delay", "reach", "shot_speed", "size", "spread",
		"move_speed", "knockback", "bomb_size", "luck", "guard_time", "body", "dodge_wait", "dodge_range",
		"counter"]

var damage: float = 1.0
## Seconds between two shots.
var fire_delay: float = 0.42
## Metres a fireball flies before it drops.
var reach: float = 2.5
var shot_speed: float = 9.0
var size: float = 1.0
## Fireballs per shot.
var shots: int = 1
## Degrees between two neighbouring fireballs of one shot.
var spread: float = 7.0
var move_speed: float = 5.0
var knockback: float = 2.0
## Bombs (placed and thrown): radius and damage times this.
var bomb_size: float = 1.0
## More room rewards and enemy drops, chance effects come more often.
var luck: float = 0.0
## Extra seconds of safety after a hit.
var guard_time: float = 0.0
## Size of the player (1 = normal): bigger = easier to hit but sees from higher up; items with
## "body_mult" multiply, so they combine.
var body: float = 1.0
## The dodge (Shift, Dodge): seconds until a step is ready again, metres of a step, steps in a row.
var dodge_wait: float = 1.8
var dodge_range: float = 2.0
var dodge_charges: int = 1
## After a hit dodged at the last moment: this much more damage for a while (0.25 = +25 %).
var counter: float = 0.0
## Fireballs circling the player (Glutmond).
var orbitals: int = 0
## Little sparks circling the player that shoot at enemies (their bodies stop enemy shots).
var helpers: int = 0
## Moppel: fat companions circling the player; their bellies catch enemy shots (FatCompanion).
var guardians: int = 0
var mode: String = MODE_FIRE
## The "rifle" rules of the item with mode rifle (data/items.json), empty otherwise.
var rifle: Dictionary = {}
## Flags that are always on (see data/items.json "_info").
var flags: Dictionary[String, bool] = {}
## Flag -> chance 0..1 (per shot, per hit).
var chances: Dictionary[String, float] = {}
## The player's own traps a shot lays where it ends (items/relics "traps": [{kind, chance}],
## kinds = floors.json hazard_types with "owner": "player"; DungeonTraps.shot_ended).
var traps: Array[Dictionary] = []


func has(flag: String) -> bool:
	return flags.has(flag)


## Chance of `flag` with luck, 0..1 (1 if the flag is always on).
func chance(flag: String) -> float:
	if flags.has(flag):
		return 1.0
	if not chances.has(flag):
		return 0.0
	return clampf(chances[flag] + luck * luck_per_point(), 0.0, 1.0)


## Each point of luck adds this much to every chance (player.json effects.luck_chance, 0.04 = +4 %).
static func luck_per_point() -> float:
	return float(Content.player().get("effects", {}).get("luck_chance", 0.04))


## true for an effect on enemies that only comes by chance (player.json effects.status_flags).
static func is_status(flag: String) -> bool:
	return (Content.player().get("effects", {}).get("status_flags", []) as Array).has(flag)


## The chance per shot every item gives an effect on enemies (player.json effects.status_chance).
static func status_chance() -> float:
	return float(Content.player().get("effects", {}).get("status_chance", 0.1))


## "Wirkung: 10 % je Schuss, mehr mit Glück" for an item with an effect on enemies, else "".
static func status_text(item_id: String) -> String:
	var data: Dictionary = Content.item(item_id)
	var found: bool = false
	for flag: Variant in data.get("flags", []):
		found = found or is_status(String(flag))
	for flag: String in (data.get("chance", {}) as Dictionary):
		found = found or is_status(flag)
	if not found:
		return ""
	return Language.translate("Wirkung: %d %% je Schuss, mehr mit Glück") % roundi(status_chance() * 100.0)


## An item's "flags" and "chance": always-on flags, chance flags; effects on enemies become
## status_chance per shot.
func apply_flags(source: Dictionary) -> void:
	var status: Dictionary = {}
	for flag: Variant in source.get("flags", []):
		if is_status(String(flag)):
			status[String(flag)] = status_chance()
		else:
			flags[String(flag)] = true
	var others: Dictionary = {}
	var given: Dictionary = source.get("chance", {})
	for flag: String in given:
		if is_status(flag):
			status[flag] = status_chance()
		else:
			others[flag] = given[flag]
	apply_chances(others)
	apply_chances(status)


## true if `flag` happens this time (always-on flags always).
func roll(flag: String) -> bool:
	var value: float = chance(flag)
	return value >= 1.0 or (value > 0.0 and randf() < value)


## The flags for one shot: the fixed ones plus the chance flags that came up.
func roll_flags() -> Dictionary[String, bool]:
	var result: Dictionary[String, bool] = flags.duplicate()
	for flag: String in chances:
		if not result.has(flag) and roll(flag):
			result[flag] = true
	return result


## Values from data/player.json "stats".
static func from_base(base: Dictionary) -> ShotStats:
	var stats := ShotStats.new()
	for key: String in NUMBERS:
		if base.has(key):
			stats.set(key, float(base[key]))
	stats.shots = int(base.get("shots", 1))
	stats.orbitals = int(base.get("orbitals", 0))
	stats.helpers = int(base.get("helpers", 0))
	stats.guardians = int(base.get("guardians", 0))
	stats.dodge_charges = int(base.get("dodge_charges", 1))
	return stats


## How much stronger the fixed damage of items ("damage": 0.5) counts for a hero who brings `home`
## damage (character, gear, skills): as written at the start (home 1), and growing with it, so an
## item is still worth something in the last dungeon (player.json effects.item_growth per point).
static func item_growth(home: float) -> float:
	return 1.0 + maxf(0.0, home - 1.0) * float((Content.player().get("effects", {}) as Dictionary).get("item_growth", 0.0))


## Adds the "stats" of an item or synergy (additions only; multiplications come in apply_mults).
## `growth` = times this for damage (item_growth).
func apply_adds(changes: Dictionary, growth: float = 1.0) -> void:
	for key: String in changes:
		var value: float = float(changes[key]) * (growth if key == "damage" else 1.0)
		if key == "spread":
			spread = maxf(spread, value)
		elif key == "shots":
			shots += int(value)
		elif key == "orbitals":
			orbitals += int(value)
		elif key == "helpers":
			helpers += int(value)
		elif key == "guardians":
			guardians += int(value)
		elif key == "dodge_charges":
			dodge_charges += int(value)
		elif NUMBERS.has(key):
			set(key, float(get(key)) + value)


func apply_mults(changes: Dictionary) -> void:
	for key: String in changes:
		if key.ends_with("_mult"):
			var stat: String = key.trim_suffix("_mult")
			if NUMBERS.has(stat):
				set(stat, float(get(stat)) * float(changes[key]))


## "chance" of an item or synergy: stacks with what is there.
func apply_chances(changes: Dictionary) -> void:
	for flag: String in changes:
		var before: float = chances.get(flag, 0.0)
		chances[flag] = 1.0 - (1.0 - before) * (1.0 - clampf(float(changes[flag]), 0.0, 1.0))


## Keeps every value in a playable range (data/player.json "limits"): fire rate and shot speed
## have a floor, walking speed has a hard top.
func clamp_to(limits: Dictionary) -> void:
	fire_delay = maxf(fire_delay, float(limits.get("fire_delay_min", 0.07)))
	shot_speed = maxf(shot_speed, float(limits.get("shot_speed_min", 3.0)))
	reach = maxf(reach, float(limits.get("reach_min", 1.0)))
	move_speed = clampf(move_speed, float(limits.get("move_speed_min", 2.5)), float(limits.get("move_speed_max", 9.0)))
	damage = maxf(damage, 0.1)
	size = maxf(size, 0.3)
	bomb_size = maxf(bomb_size, 0.5)
	body = clampf(body, float(limits.get("body_min", 0.5)), float(limits.get("body_max", 1.7)))
	shots = maxi(shots, 1)
	dodge_wait = maxf(dodge_wait, float(limits.get("dodge_wait_min", 0.5)))
	dodge_range = clampf(dodge_range, float(limits.get("dodge_range_min", 1.0)), float(limits.get("dodge_range_max", 5.0)))
	dodge_charges = clampi(dodge_charges, 1, int(limits.get("dodge_charges_max", 3)))


## A copy that shoots in another `new_mode` (crossed weapons, Weapon).
func copy_for(new_mode: String) -> ShotStats:
	var result := ShotStats.new()
	for property: Dictionary in get_property_list():
		if int(property["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE:
			result.set(String(property["name"]), get(String(property["name"])))
	result.mode = new_mode
	return result
