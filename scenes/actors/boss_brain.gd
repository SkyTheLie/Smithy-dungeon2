class_name BossBrain
extends RefCounted
## What a boss does (Enemy with ai "boss"). Its "attacks" in data/enemies.json come in turn, with
## a pause between them (shorter below half life). Every boss has its own mix:
##   dash      wind-up, then a rush at the player
##   charge    rushes in a straight line until it hits a wall, then stands dazed (double damage)
##   summon    calls helpers ("summon")            rat_wave  a row of helpers along a wall
##   wall_toss shakes, then throws "toss" helpers ("summon", an "ai": "wall" enemy) in arcs onto the
##             walls (red marks below first, a splat); they stick there and shoot. At the helper
##             limit it sprays instead.
##   ring      shots all around ("ring")           spray     a fan at the player ("spray")
##   spiral    a turning stream of shots for a while
##   burrow    sinks into the floor, comes up under the player (red mark first), shock ring
##   leap      jumps onto the player's spot, shock ring on landing
##   teleport  vanishes and appears behind the player, then slashes (short dash)
##   phase     turns invisible and cannot be hurt, reappears near the player
##   mirror    a mirror shield: fireballs that hit it fly back at the player
##   web       sticky shots: a hit slows the player
##   axes      thrown axes that fly out and come back
##   boulder   a big slow rock that bursts into shots
##   skulls    shots that follow the player
##   march     a moving wall of shots with one gap
##   aimed_shot  draws its bow: a thin line follows the player (blinking faster just before),
##             then a fast arrow flies where the line points. Stands still and cannot dodge
##             while drawing (the moment to hit it). A player held by a snare gets one at once.
##   snares    throws 3 snares around the player (red marks first, gaps between them); stepping
##             in one holds the player (Player.hold), and the boss draws its bow at once
##   volley    3 arrows in a fan (5 when angry)
##   laser     a beam at the player (warning line first; 3 beams when angry)
##   laser_sweep  a beam that starts beside the player and sweeps across (behind the boss is safe)
##   cross     shots in a + pattern, a moment later in an x pattern
##   chain     (Minotaurus, "chain" in enemies.json) rattles its chain, a line shows the throw and
##             locks (blinks) just before; then the hook flies very fast. Caught = chained to the
##             boss (Player.tether_to, "length" metres) until the player shoots the chain off at
##             their ankle (looking down, "hp") or it rusts apart ("max_hold"). BossChain.
##             "surprise" [min, max] (in "chain"): besides its attacks it throws the chain at a
##             random moment, min..max seconds after the fight starts and after each chain is
##             gone; with "aim": 0 without any warning.
##   slash     (Grimbald, "slash" in enemies.json) raises the sword (scrape), a line on the floor
##             through the player to the wall locks and blinks, then a vertical stroke: a blade
##             of light runs along the whole line (any distance). Step aside. BossSlash.
##   smoke     (Varrik, "smoke" in enemies.json) a bomb with a hissing fuse over his hand, a red
##             disc where it will land; it pops into a smoke cloud: a player inside is blind
##             (HUD smoke) and stays so a moment after leaving. More bombs when angry. BossSmoke.
##   worm_dive digs under the floor towards the player (dust mound, rumble), a red mark where the
##             player stood, then it jumps out in a high arc onto that spot (shock on landing)
##   acid_spit comes up, sways, then spits "spit" blobs of acid in arcs at the player and around
##             (marks where they land); each leaves an acid puddle ("acid" in floors.json
##             hazard_types) for "acid_life" seconds; flying players are safe
##   sky_meteors flies up out of reach (cannot be hurt, its shadow shows where it is) and drops
##             "meteors" meteors: a red circle first, then the impact (hurts close by, embers lie
##             there a moment); from half life more of them, in the rage in a ring round the player
##   dive      screeches and aims (mark where the player stands), then dives down onto that spot
##             and lies dazed on the floor for a moment (double damage, the moment to hit it)
##   gust      a wing beat (shakes first, wind sound) that pushes the player far away
##   return_orb  (bosses with "orb_guard") a big orb grows in front of it (hum, it shakes), then
##             flies slowly at the player. Batted with a fireball it flies off at the angle of
##             the hit (ReturnOrb); only that orb hurts the boss while its guard holds. One orb
##             at a time (if one is still out, it sprays instead).
## Dragon (hoard_dragon, DragonHoard):
##   fire_breath  the glow climbs from its belly to its mouth (charge_glow) while a thin line shows
##             where it aims, then a wide stream of fire (from phase 2 it sweeps a little)
##   dragon_flight  beats its wings and rises out of reach (its shadow follows the player), then a
##             red circle where the player stands, it crashes down there (shock, fire ring) and
##             lies dazed for a moment (double damage)
##   lava_fissure  stomps: a glowing crack races over the floor at the player, then fire shoots
##             up along it (FireFissure); in the rage three in a fan
##   fire_rain  a wing beat, burning rocks fall around the player (red circles first)
## Greif (griffin, GriffinNest):
##   claw_slash  a cut of its claws: an upright sickle of light races along a line on the floor
##             through the player to the wall (BossSlash, look "crescent"; values "claw"). On the
##             floor one cut, up in the air "count_air" cuts quickly one after the other.
##   talon_dive  up into the air (wings), a red circle where the player stands, then it swoops
##             down onto it, very fast, claws first ("talon" damage, a lot); a moment on the
##             floor, then back up if it flies.
## Kristallkoloss: mirrors   crystal mirrors grow out of the floor in front of it (chime); the
##             player's shots bounce off them back at the player (CrystalMirror, "mirrors").
## Frostgolem: ice_wall  winds up (crackle), an ice ball rolls along the floor at the player,
##             behind it ice pillars grow into a wall (IceWall, "ice_wall"; fire melts them).
## Frostmähne: "trail" {kind, step, life}: wherever it goes it leaves Raureif behind (a hazard
##             that slows the player; floors.json hazard_types).
## Wildhüter: "lead" aims its arrows where the player walks to; "shot_swerve" makes them turn
##             once at the player when passing close beside them.
## Totenbeschwörer: "candles" (SoulCandles): soul candles in the corners; while one burns he cannot
##             be hurt; shot out, he lights them again. "ghosts": a helper ("summon") that dies
##             comes back after "delay" seconds as a ghost ("id").
## Vampir:     blood_bond  a red band (BloodBond) sucks life while he and the player see each
##             other (nothing between them and the player looks at him).
##             bat_swarm   he bursts into bats (BatSwarm) and forms again where they gather.
## Rattenkönig: sewer_dive dives into one of the grates of his room and comes out of another
##             (RatSewers, "sewers"; the squeak from the exit warns). cheese  throws a cheese
##             (BossCheese, "cheese"), the rats run to it; shooting it away leads them off.
## Riesenkeiler: rage_charge  rages (cannot be hurt), rushes 3 times, faster each time, the last
##             one into a wall: dazed (BoarRage, "rage"; the rushes leave furrows).
## Sumpfhydra: "heads" (HydraBody): the body cannot be hurt, only its heads (each its own life and
##             job, HydraHead); a fallen head grows back with less life unless all are down.
## Irrlichtkönigin: lights_out  the room goes dark, false queens stand round the player with her;
##             all shoot together, only her shots hurt (WispDarkness, "lights_out").
## Glutdrache: ember_ring  a ring of fireballs circles him, swelling and shrinking; find the gap
##             (EmberRing, "ember_ring").
## Torwächter: "closing_walls" (ClosingWalls): from its shield phase the walls move in, until the
##             player bats its orb back at it.
## Moormutter: bubbles  bubbles swell out of the floor (blubbering) and burst into poison clouds
##             (BogBubble, "bubbles").
## "airborne" {from_phase, height}: from that phase on it stays up in the air between attacks
## (hits only when aimed up; it comes down for its dives).
## "orb_guard" {from_phase, …}: from that phase normal hits bounce off a shield (only its own orb
## gets through, then it is dazed: guard down, double damage). Values: enemies.json.
## "phase_sets" {"2": [...], "3": [...]}: the whole attack list for that phase (instead of one
## new attack).
## Trait "underground": between attacks it stays under the floor (cannot be hurt, a dust mound
## shows where it is), so it can only be hit while it is out (jumping, spitting).
## Traits ("traits"): regen (heals when not hit for a while), lifesteal (heals when it hits you),
## evade (jumps aside when a shot of the player flies at it; not while drawing its bow).
## "keep_distance": metres it keeps away from the player between attacks (circling them, an
## archer); "stationary": true = does not walk at all.
## Phases (enemies.json "boss_phases", for every boss): from half life phase 2 (a new attack
## joins, shorter pauses), from a quarter phase 3 (rage: even shorter pauses, faster shots). Each
## change starts with a pause in which it roars, shakes and changes colour and cannot be hurt.

const PAUSE: float = 2.0
const MARK_TIME: float = 0.9
const STUN_TIME: float = 1.6
## Seconds between the attack cry and the attack.
const CUE_LEAD: float = 0.5
## evade: how far it sees shots coming, how long a jump aside lasts, the pause after it.
const EVADE_REACH: float = 3.5
const EVADE_TIME: float = 0.25
const EVADE_WAIT: float = 1.4
const ARROW_SPEED: float = 3.2
## Thrown snares lie this long; this far around the player.
const SNARE_LIFE: float = 8.0
const SNARE_RING: float = 1.5
const DRAW_TIME: float = 1.0
const DRAW_QUICK: float = 0.55
const RELEASE: float = 0.35

var boss: Enemy

var _attacks: Array = []
var _index: int = 0
var _attack: String = ""
var _left: float = 0.0
var _wait: float = 1.2
var _dir: Vector3 = Vector3.ZERO
var _target: Vector3 = Vector3.ZERO
var _step: float = 0.0
var _turn: float = 0.0
var _done_once: bool = false
## The attack cry for the coming attack was played.
var _cued: bool = false
var _evade_left: float = 0.0
var _evade_wait: float = 0.0
var _evade_dir: Vector3 = Vector3.ZERO
## The next aimed_shot is a quick one (the player is held by a snare).
var _quick: bool = false
var _was_held: bool = false
## The player just got caught: the quick shot is still to come.
var _punish: bool = false
## 1, 2 or 3 (boss_phases); seconds left of the roar between two phases.
var phase: int = 1
var _transition_left: float = 0.0
## worm_dive: where the jump starts; dust mound timer.
var _from: Vector3 = Vector3.ZERO
var _dust_wait: float = 0.0
## orb_guard: the orb that is out (one at a time); the hint was shown.
var _orb: ReturnOrb = null
## "chain" "surprise": seconds until the next surprise chain (-1 = roll anew).
var _chain_wait: float = -1.0
## Tests turn the surprise chains off (to throw by hand).
## "trail": where the last patch was laid, and the patches still lying (taken away when gone).
var _trail_last: Vector3 = Vector3.INF
var _trail: Array = []
var chain_surprise: bool = true
## The boss's own things in the room, made once the fight starts (_set_up): soul candles, grates,
## heads, closing walls; and the rage of the Riesenkeiler.
var candles: SoulCandles = null
var sewers: RatSewers = null
var hydra: HydraBody = null
var walls: ClosingWalls = null
var rage: BoarRage = null
var _set_up_done: bool = false
## Hints already shown (blocked hits: candles, heads, rage).
var _told: Array[String] = []
## "airborne": how high it hovers right now (glides to _rest_height between attacks).
var _air: float = 0.0
var _hinted: bool = false
const DIVE_JUMP: float = 0.6
const DIVE_HEIGHT: float = 2.4
## sky_meteors: how high it flies, rise/sink time, seconds between meteors.
const SKY_HEIGHT: float = 4.5
const SKY_RISE: float = 0.5
const METEOR_GAP: float = 0.35
const METEOR_FALL: float = 1.0
## dragon_flight: how high, rise time, how long it hovers, the red circle, the crash, dazed.
const FLIGHT_HEIGHT: float = 7.0
const FLIGHT_RISE: float = 0.7
const FLIGHT_HOVER: float = 2.0
const FLIGHT_MARK: float = 1.0
const FLIGHT_FALL: float = 0.35
const FLIGHT_DAZED: float = 1.3
## spray with "spray_volleys": seconds between two fans.
const VOLLEY_GAP: float = 0.35
const BREATH_CHARGE: float = 1.1
## "airborne": metres per second it climbs or sinks to its resting height.
const AIR_CLIMB: float = 3.0
const GHOST_WAIL := {"wave": "sine", "freq": 520, "slide": 0.6, "length": 0.7, "noise": 0.3, "vibrato": 0.8, "rise": 0.4, "fade": 1.2}
const WIND := {"wave": "noise", "freq": 380, "slide": 0.8, "length": 0.6, "noise": 1.0, "vibrato": 0.2}


func _init(the_boss: Enemy) -> void:
	boss = the_boss
	_attacks = boss.data.get("attacks", ["dash"])


## The attack going on ("" = between attacks).
func attack_now() -> String:
	return _attack


func angry() -> bool:
	return phase >= 2


## enemies.json "boss_phases".
static func phase_rules() -> Dictionary:
	return Content.get_file("enemies").get("boss_phases", {})


## The phase that belongs to the boss's life right now (1–3).
func _phase_for_life() -> int:
	var at: Array = BossBrain.phase_rules().get("at", [0.5, 0.25])
	var share: float = boss.hp / maxf(1.0, boss.max_hp)
	var result: int = 1
	for i in at.size():
		if share < float(at[i]):
			result = i + 2
	return result


## true while it roars between two phases (cannot be hurt then).
func in_transition() -> bool:
	return _transition_left > 0.0


func _pause_factor() -> float:
	var list: Array = BossBrain.phase_rules().get("pause", [1.0, 0.55, 0.55])
	return float(list[clampi(phase - 1, 0, list.size() - 1)])


## Factor on the speed of its shots in this phase.
func shot_factor() -> float:
	var list: Array = BossBrain.phase_rules().get("shot_speed", [1.0])
	return float(list[clampi(phase - 1, 0, list.size() - 1)])


## A new phase: stop the attack, roar, shake, new colour; phase 2/3 may bring a new attack.
func _enter_phase(new_phase: int) -> void:
	if not _attack.is_empty():
		_finish()
	phase = new_phase
	var rules: Dictionary = BossBrain.phase_rules()
	_transition_left = float(rules.get("transition", 0.7))
	var tints: Array = rules.get("tint", [])
	if phase - 1 < tints.size():
		var tint: Array = tints[phase - 1]
		boss.set_phase_tint(Color(float(tint[0]), float(tint[1]), float(tint[2])))
	var own: Array = boss.data.get("phase_attacks", [])
	var extra: String = ""
	var sets: Dictionary = boss.data.get("phase_sets", {})
	if sets.has(str(phase)):
		_attacks = (sets[str(phase)] as Array).duplicate()
		_index = 0
	elif phase - 2 < own.size():
		extra = String(own[phase - 2])
	elif phase == 2:
		for candidate: Variant in rules.get("extra_attacks", []):
			if not _attacks.has(String(candidate)):
				extra = String(candidate)
				break
	if not extra.is_empty():
		_attacks = _attacks.duplicate()
		_attacks.insert(_index % maxi(1, _attacks.size()), extra)
	var music: Array = rules.get("music", [])
	if phase - 1 < music.size():
		AudioManager.set_music_intensity(float(music[phase - 1]))
	boss.hidden_phase = false
	boss.set_jump(_air)
	if airborne() and _air <= 0.0:
		# Takes off: wing beats (it rises while it roars).
		AudioManager.play_stream_at(SoundSynth.make(WIND, "cry"), boss.global_position, boss.dungeon.effects, 1.1, 0.0)
	boss.roar(_transition_left)
	boss.phase_entered.emit(phase)
	if guarded() and not _hinted:
		_hinted = true
		boss.dungeon.message.emit("Ein Schild! Schlag die Kugel zurück!")


## enemies.json "orb_guard" of this boss ({} = none).
func orb_rules() -> Dictionary:
	return boss.data.get("orb_guard", {})


## true while the shield of "orb_guard" holds: from its phase on, not while dazed.
func guarded() -> bool:
	var rules: Dictionary = orb_rules()
	return not rules.is_empty() and phase >= int(rules.get("from_phase", 2)) and boss.stun_left <= 0.0


## A shot bounced off the shield: the first time, the hint again (in case it was missed).
func note_blocked() -> void:
	if not _hinted:
		_hinted = true
		boss.dungeon.message.emit("Ein Schild! Schlag die Kugel zurück!")


## Its own orb hit it: the attack stops, it stands dazed for `stun` seconds (guard down).
func orb_struck(stun: float) -> void:
	if not _attack.is_empty():
		_finish()
	boss.stun_left = stun
	_wait = maxf(_wait, stun + 0.4)
	boss.shake(0.4)
	boss.sound("boss_land", 0.8)
	boss.set_guard_look(false)
	if walls and is_instance_valid(walls):
		walls.push_back()


## Its own things, once, when the fight starts: soul candles, grates, heads.
func _set_up() -> void:
	_set_up_done = true
	if boss.dungeon == null:
		return
	if boss.data.has("candles"):
		candles = SoulCandles.new()
		candles.setup(boss, boss.data["candles"])
		boss.dungeon.effects.add_child(candles)
	if boss.data.has("sewers"):
		sewers = RatSewers.new()
		sewers.setup(boss, boss.data["sewers"])
		boss.dungeon.effects.add_child(sewers)
	if boss.data.has("heads"):
		hydra = HydraBody.new(boss, boss.data["heads"])
		hydra.spawn_heads()


## "closing_walls": from its phase on the walls move in (once).
func _start_walls() -> void:
	var rules: Dictionary = boss.data.get("closing_walls", {})
	if rules.is_empty() or walls != null or phase < int(rules.get("from_phase", 2)) or boss.dungeon == null:
		return
	walls = ClosingWalls.new()
	walls.setup(boss, rules)
	boss.dungeon.effects.add_child(walls)


## true if a hit of the player does nothing right now: a soul candle burns, it rages, it is the
## hydra's body. The first time a hint says why.
func blocks_hit() -> bool:
	var why: String = _shield_reason()
	if why.is_empty():
		return false
	if not _told.has(why):
		_told.append(why)
		# (The rage says it itself when it starts.)
		match why:
			"candles":
				boss.dungeon.message.emit("Seelenkerzen schützen ihn! Schieß sie aus!")
			"heads":
				boss.dungeon.message.emit("Der Körper ist zu zäh. Schlag ihr die Köpfe ab!")
	return true


## Why hits do nothing right now ("" = they do): candles, rage, heads.
func _shield_reason() -> String:
	if candles and is_instance_valid(candles) and candles.any_lit():
		return "candles"
	if boss.raging:
		return "rage"
	if hydra:
		return "heads"
	return ""


## Like blocks_hit, without the hint (burning and poison do nothing then either).
func shielded() -> bool:
	return not _shield_reason().is_empty()


## A helper of this boss died (Dungeon): "ghosts" makes it come back as a ghost.
func helper_died(other: Enemy) -> void:
	var rules: Dictionary = boss.data.get("ghosts", {})
	if rules.is_empty() or other.id != String(boss.data.get("summon", "")) or boss.dungeon == null:
		return
	var at: Vector3 = other.global_position
	var delay: float = float(rules.get("delay", 1.5))
	# The warning: a pale glow where it fell, a whisper.
	boss.mark(at, 0.7, delay)
	Fx.puff(boss.dungeon.effects, at + Vector3(0, 0.6, 0), "ghost_puff", 0.9)
	AudioManager.play_stream_at(SoundSynth.make(GHOST_WAIL, "ghost_wail"), at + Vector3(0, 1.0, 0), boss.dungeon.effects, randf_range(0.9, 1.1), -2.0)
	# Static (bound to the script, not to this brain): the boss may be gone when it fires.
	boss.get_tree().create_timer(delay, false).timeout.connect(BossBrain._raise_ghost.bind(boss.get_instance_id(), String(rules.get("id", "lich_ghost")), at))


## The ghost of a helper rises at `at` (if its boss `boss_id` still fights).
static func _raise_ghost(boss_id: int, ghost: String, at: Vector3) -> void:
	if not is_instance_id_valid(boss_id):
		return
	var lich := instance_from_id(boss_id) as Enemy
	if lich == null or not lich.alive or lich.dungeon == null:
		return
	lich.dungeon.summon(ghost, at)
	Fx.puff(lich.dungeon.effects, at + Vector3(0, 0.8, 0), "ghost_puff", 1.4)


## A patch of `kind` (floors.json hazard_types) at `at` for `life` seconds; taken away again when
## it has faded (like the "trail").
func lay_patch(kind: String, at: Vector3, life: float) -> void:
	if boss.dungeon == null:
		return
	var patch: Hazard = boss.dungeon.traps.add_hazard(kind, at, life)
	if patch:
		_trail.append(patch)


## Movement of this frame.
func update(delta: float, toward: Vector3, distance: float) -> Vector3:
	if not _set_up_done:
		_set_up()
	if hydra and hydra.tick(delta):
		return Vector3.ZERO
	_start_walls()
	if _transition_left > 0.0:
		_hover(delta)
		_transition_left -= delta
		if _transition_left <= 0.0:
			_wait = minf(_wait, 0.6)
		return Vector3.ZERO
	var due: int = _phase_for_life()
	if due > phase:
		_enter_phase(due)
		return Vector3.ZERO
	if not orb_rules().is_empty():
		boss.set_guard_look(guarded())
		# Hit by its own orb: dazed, does nothing.
		if boss.stun_left > 0.0 and _attack.is_empty():
			return Vector3.ZERO
	_traits(delta)
	_surprise_chain(delta)
	_lay_trail()
	_evade_wait = maxf(0.0, _evade_wait - delta)
	if _evade_left > 0.0:
		_evade_left -= delta
		return _evade_dir * boss.speed() * 6.0
	if _try_evade():
		return Vector3.ZERO
	# Caught in a snare: the boss draws its bow at once (quickly).
	var held: bool = boss.player.is_held()
	if held and not _was_held:
		_punish = true
	_was_held = held
	if not held:
		_punish = false
	elif _punish and _attacks.has("aimed_shot") and _attack in ["", "volley", "snares"]:
		_punish = false
		_attack = "aimed_shot"
		_quick = true
		_cued = false
		_start(toward)
	if _attack.is_empty():
		_underground(delta)
		_hover(delta)
		_wait -= delta
		# The attack cry (data "cries" "attack") comes a moment before the attack.
		if not _cued and _wait <= CUE_LEAD:
			_cued = true
			boss.cry("attack")
			boss.show_attack(String(_attacks[_index % _attacks.size()]), maxf(0.0, _wait))
		if _wait <= 0.0:
			_cued = false
			_attack = String(_attacks[_index % _attacks.size()])
			_index += 1
			_start(toward)
		return _walk_between(toward, distance)
	_left -= delta
	var move: Vector3 = _run(delta, toward, distance)
	if _left <= 0.0:
		_finish()
	return move


## Between attacks: walk at the player, a bit sideways so it is not a straight line; an archer
## ("keep_distance") circles the player at that distance; "stationary" stays where it is.
func _walk_between(toward: Vector3, distance: float) -> Vector3:
	if boss.pinned or bool(boss.data.get("stationary", false)):
		return Vector3.ZERO
	var keep: float = float(boss.data.get("keep_distance", 0.0))
	if keep > 0.0:
		var around: Vector3 = toward.cross(Vector3.UP) * (1.0 if sin(boss.age() * 0.5) > 0.0 else -1.0)
		var closer: Vector3 = toward * clampf((distance - keep) / 2.0, -1.0, 1.0)
		return (around * 0.8 + closer).normalized() * boss.speed()
	var side: Vector3 = toward.cross(Vector3.UP) * sin(boss.age() * 1.3) * 0.5
	return (toward + side).normalized() * boss.speed()


## In the dark of lights_out she moves like the false queens ("decoy" in enemies.json).
func _walk_between_like_decoy(toward: Vector3, distance: float) -> Vector3:
	var keep: float = float((boss.data.get("lights_out", {}) as Dictionary).get("ring", 4.5))
	var way: float = 1.0 if boss.get_instance_id() % 2 == 0 else -1.0
	var around: Vector3 = toward.cross(Vector3.UP) * way
	var closer: Vector3 = toward * clampf((distance - keep) / 2.0, -1.0, 1.0)
	return (around * 0.8 + closer).normalized() * boss.speed()


## Trait "evade": a shot of the player flies at it -> a quick jump aside (not while drawing the
## bow, and only every EVADE_WAIT seconds). true if it jumps now.
func _try_evade() -> bool:
	if not (boss.data.get("traits", []) as Array).has("evade") or _evade_wait > 0.0 or _attack == "aimed_shot":
		return false
	var shot: Node3D = boss.incoming_shot(EVADE_REACH)
	if shot == null:
		return false
	var flight: Vector3 = ((boss.global_position - shot.global_position) * Vector3(1, 0, 1)).normalized()
	_evade_dir = flight.cross(Vector3.UP).normalized()
	# The side with more room.
	var rect: Rect2 = boss.room_rect(1.0)
	var ahead: Vector3 = boss.global_position + _evade_dir * 1.5
	if not rect.has_point(Vector2(ahead.x, ahead.z)):
		_evade_dir = -_evade_dir
	_evade_left = EVADE_TIME
	_evade_wait = EVADE_WAIT * (0.7 if angry() else 1.0)
	boss.sound("dash")
	return true


## sky_meteors: up, meteors one after another (in the rage in a ring round the player), down.
func _sky_meteors(delta: float) -> Vector3:
	var meteors: int = int(boss.data.get("meteors", 4)) + (2 if angry() else 0)
	var total: float = SKY_RISE * 2.0 + meteors * METEOR_GAP + METEOR_FALL
	var spent: float = total - _left
	var height_now: float = SKY_HEIGHT
	if spent < SKY_RISE:
		height_now = SKY_HEIGHT * spent / SKY_RISE
	elif _left < SKY_RISE:
		height_now = SKY_HEIGHT * _left / SKY_RISE
	boss.set_jump(height_now)
	# Its shadow follows it on the floor.
	_dust_wait -= delta
	if _dust_wait <= 0.0:
		_dust_wait = 0.25
		boss.mark(boss.global_position, 0.9, 0.25)
	if spent >= SKY_RISE and int(_turn) < meteors and spent >= SKY_RISE + _turn * METEOR_GAP:
		var spot: Vector3 = boss.player.global_position
		if phase >= 3:
			spot += Vector3.FORWARD.rotated(Vector3.UP, TAU * _turn / meteors) * 2.0
		elif _turn > 0.0:
			spot += Vector3.FORWARD.rotated(Vector3.UP, boss.rng.randf() * TAU) * boss.rng.randf_range(0.5, 2.5)
		BossThrows.drop_meteor(boss, spot, METEOR_FALL)
		_turn += 1.0
	if _left < SKY_RISE * 0.5:
		boss.hidden_phase = false
	# Hovers after the player, high above.
	var toward: Vector3 = (boss.player.global_position - boss.global_position) * Vector3(1, 0, 1)
	return toward.normalized() * boss.speed() * 0.6 if toward.length() > 1.0 else Vector3.ZERO


## dragon_flight: up (out of reach, its shadow follows the player), a red circle where the player
## stands, the crash onto it (shock, fire ring), dazed on the floor.
func _dragon_flight(delta: float) -> Vector3:
	var spent: float = FLIGHT_RISE + FLIGHT_HOVER + FLIGHT_MARK + FLIGHT_FALL + FLIGHT_DAZED - _left
	var to_player: Vector3 = (boss.player.global_position - boss.global_position) * Vector3(1, 0, 1)
	if spent < FLIGHT_RISE:
		boss.set_jump(FLIGHT_HEIGHT * spent / FLIGHT_RISE)
		return Vector3.ZERO
	if spent < FLIGHT_RISE + FLIGHT_HOVER:
		boss.set_jump(FLIGHT_HEIGHT + sin(spent * 3.0) * 0.3)
		# Data "flight_meteors": burning rocks it drops from up there (red circle first).
		var rocks: int = int(boss.data.get("flight_meteors", 0)) + (1 if angry() else 0)
		var hover: float = spent - FLIGHT_RISE
		if rocks > 0 and int(_turn) < rocks and hover >= (_turn + 0.5) * FLIGHT_HOVER / rocks:
			var spot: Vector3 = boss.player.global_position
			if int(_turn) % 2 == 1:
				spot += Vector3.FORWARD.rotated(Vector3.UP, boss.rng.randf() * TAU) * boss.rng.randf_range(0.8, 2.5)
			BossThrows.drop_meteor(boss, spot, METEOR_FALL)
			_turn += 1.0
		_dust_wait -= delta
		if _dust_wait <= 0.0:
			_dust_wait = 0.25
			boss.mark(boss.global_position, 2.0, 0.25)
		return to_player.normalized() * minf(to_player.length() / maxf(delta, 0.001), boss.speed() * 2.5) if to_player.length() > 0.5 else Vector3.ZERO
	if _step == 0.0:
		_step = 1.0
		_target = boss.player.global_position
		_from = boss.global_position
		boss.mark(_target, 2.4, FLIGHT_MARK)
		boss.cry("attack")
		return Vector3.ZERO
	if spent < FLIGHT_RISE + FLIGHT_HOVER + FLIGHT_MARK:
		boss.set_jump(FLIGHT_HEIGHT + 0.5)
		return Vector3.ZERO
	if spent < FLIGHT_RISE + FLIGHT_HOVER + FLIGHT_MARK + FLIGHT_FALL:
		var t: float = (spent - FLIGHT_RISE - FLIGHT_HOVER - FLIGHT_MARK) / FLIGHT_FALL
		boss.move_to(_from.lerp(_target, t))
		boss.set_jump((FLIGHT_HEIGHT + 0.5) * (1.0 - t * t))
		return Vector3.ZERO
	if _step == 1.0:
		_step = 2.0
		boss.set_jump(0.0)
		boss.shake(0.7)
		Fx.explosion(boss.dungeon.effects, boss.global_position, 2.6)
		Fx.puff(boss.dungeon.effects, boss.global_position + Vector3(0, 0.3, 0), "dust", 3.0)
		boss.hurt_player_near(2.2)
		_ring(10 if angry() else 8, 0.0, 0.9)
		boss.stun_left = FLIGHT_DAZED
	return Vector3.ZERO


## talon_dive: up (following the player), the red circle locks where the player stands (a sharp
## beep), it shivers up there, then swoops down onto it in a blink, claws first; a moment on the
## floor (hittable), then back up if it flies. Values: "talon".
func _talon_dive() -> Vector3:
	var talon: Dictionary = boss.data.get("talon", {})
	var rise: float = float(talon.get("rise", 0.45))
	var mark: float = float(talon.get("mark", 0.55))
	var fall: float = float(talon.get("fall", 0.2))
	var recover: float = float(talon.get("recover", 0.7))
	var height: float = float(talon.get("height", 4.5))
	var spent: float = rise + mark + fall + recover - _left
	var to_player: Vector3 = (boss.player.global_position - boss.global_position) * Vector3(1, 0, 1)
	if spent < rise:
		boss.set_jump(lerpf(_turn, height, spent / rise))
		return to_player.normalized() * boss.speed() * 1.5 if to_player.length() > 1.0 else Vector3.ZERO
	if _step == 0.0:
		_step = 1.0
		_target = boss.player.global_position
		_from = boss.global_position
		boss.mark(_target, float(talon.get("radius", 1.4)), mark + fall)
		AudioManager.play_stream_at(SoundSynth.make(BossSlash.LOCK, "slash_lock"), boss.global_position + Vector3(0, height, 0), boss.dungeon.effects, 1.2, -2.0)
	if spent < rise + mark:
		boss.set_jump(height + sin(spent * 40.0) * 0.08)
		return Vector3.ZERO
	if spent < rise + mark + fall:
		if _step == 1.0:
			_step = 1.5
			AudioManager.play_stream_at(SoundSynth.make(BossSlash.SWOOSH, "slash_swoosh"), boss.global_position + Vector3(0, height, 0), boss.dungeon.effects, 1.3, 2.0)
		var t: float = (spent - rise - mark) / fall
		boss.move_to(_from.lerp(_target, t))
		boss.set_jump(height * (1.0 - t * t))
		return Vector3.ZERO
	if _step < 2.0:
		_step = 2.0
		_air = 0.0
		boss.set_jump(0.0)
		boss.shake(0.35)
		boss.sound("boss_land", 1.1)
		Fx.puff(boss.dungeon.effects, boss.global_position + Vector3(0, 0.3, 0), "dust", 1.6)
		var offset: Vector3 = (boss.player.global_position - boss.global_position) * Vector3(1, 0, 1)
		if offset.length() < float(talon.get("radius", 1.4)) + boss.player.hit_radius():
			boss.player.take_hit(boss.hit_damage(int(talon.get("damage", 4))), "enemy:" + boss.id)
	# On the floor a moment, then (flying) back up.
	var back: float = clampf((spent - rise - mark - fall) / maxf(0.01, recover), 0.0, 1.0)
	if airborne() and back > 0.5:
		_air = _rest_height() * (back - 0.5) * 2.0
		boss.set_jump(_air)
	return Vector3.ZERO


## worm_dive: under the floor towards the player, the mark, a short rumble, then the jump.
func _worm_dive(delta: float, toward: Vector3) -> Vector3:
	if _left > DIVE_JUMP + MARK_TIME:
		_dust(delta)
		return toward * boss.speed() * 1.6
	if not _done_once:
		_done_once = true
		_target = boss.player.global_position
		_from = boss.global_position
		boss.mark(_target, 1.7, MARK_TIME)
		boss.cry("attack")
		boss.sound("boss_burrow", 0.8)
		return Vector3.ZERO
	if _left > DIVE_JUMP:
		_dust(delta)
		return Vector3.ZERO
	# In the air: visible and hittable, a high arc onto the marked spot.
	var t: float = clampf(1.0 - _left / DIVE_JUMP, 0.0, 1.0)
	if boss.hidden_phase:
		boss.hidden_phase = false
		Fx.puff(boss.dungeon.effects, _from + Vector3(0, 0.3, 0), "dust", 1.8)
		boss.sound("boss_burrow", 1.4)
	boss.move_to(_from.lerp(_target, t))
	boss.set_jump(sin(PI * t) * DIVE_HEIGHT)
	if t >= 0.97 and _step == 0.0:
		_step = 1.0
		boss.set_jump(0.0)
		boss.shake(0.5)
		Fx.puff(boss.dungeon.effects, _target + Vector3(0, 0.3, 0), "dust", 2.2)
		boss.hurt_player_near(1.6)
	return Vector3.ZERO


## Trait "underground": hidden under the floor between attacks, a dust mound shows where.
func _underground(delta: float) -> void:
	if not (boss.data.get("traits", []) as Array).has("underground"):
		return
	boss.hidden_phase = true
	_dust(delta)


func _dust(delta: float) -> void:
	_dust_wait -= delta
	if _dust_wait <= 0.0:
		_dust_wait = 0.18
		Fx.puff(boss.dungeon.effects, boss.global_position + Vector3(boss.rng.randf_range(-0.4, 0.4), 0.15, boss.rng.randf_range(-0.4, 0.4)), "dust", 0.7)


## "chain" "surprise" [min, max]: a chain at a random moment, whatever it is doing (one at a
## time; the wait starts anew once the chain is gone).
func _surprise_chain(delta: float) -> void:
	var rules: Dictionary = boss.data.get("chain", {})
	var window: Array = rules.get("surprise", [])
	if window.size() < 2 or not chain_surprise or boss.hidden_phase:
		return
	if BossChain.of_boss(boss) != null:
		_chain_wait = -1.0
		return
	if _chain_wait < 0.0:
		_chain_wait = boss.rng.randf_range(float(window[0]), float(window[1]))
	_chain_wait -= delta
	if _chain_wait > 0.0:
		return
	_chain_wait = -1.0
	var chain := BossChain.new()
	chain.setup(boss, rules, angry())
	boss.dungeon.effects.add_child(chain)


## Flat direction at the player; with data "lead" (0..1) aimed ahead along the way they walk, so
## that they would walk into a shot of `speed_factor` × "shot_speed".
func _lead_aim(speed_factor: float) -> Vector3:
	var target: Vector3 = boss.player.global_position
	var lead: float = float(boss.data.get("lead", 0.0))
	if lead > 0.0:
		var speed: float = float(boss.data.get("shot_speed", 4.0)) * speed_factor * shot_factor()
		var walk: Vector3 = boss.player.velocity * Vector3(1, 0, 1)
		var time: float = boss.global_position.distance_to(target) / maxf(0.5, speed)
		target += walk * time * lead
	var aim: Vector3 = (target - boss.global_position) * Vector3(1, 0, 1)
	return aim.normalized() if aim.length() > 0.05 else Vector3.FORWARD


## Mirrors of this boss that stand (or grow) right now.
func _mirror_count() -> int:
	var count: int = 0
	for node: Node in boss.get_tree().get_nodes_in_group(CrystalMirror.GROUP):
		if (node as CrystalMirror).boss == boss:
			count += 1
	return count


## Data "trail": every "step" metres it walks, a patch of "kind" (lasts "life" seconds) where
## it stands; faded patches are taken away again.
func _lay_trail() -> void:
	if boss.dungeon == null:
		return
	for i in range(_trail.size() - 1, -1, -1):
		var old: Variant = _trail[i]
		if not is_instance_valid(old) or (old as Hazard).gone():
			_trail.remove_at(i)
			if is_instance_valid(old):
				var room: DungeonRoom = (old as Node).get_parent() as DungeonRoom
				if room:
					room.hazards.erase(old)
				(old as Node).queue_free()
	var rules: Dictionary = boss.data.get("trail", {})
	if rules.is_empty() or boss.hidden_phase:
		return
	var at: Vector3 = boss.global_position * Vector3(1, 0, 1)
	if _trail_last != Vector3.INF and at.distance_to(_trail_last) < float(rules.get("step", 0.8)):
		return
	_trail_last = at
	var patch: Hazard = boss.dungeon.traps.add_hazard(String(rules.get("kind", "")), at, float(rules.get("life", 5.0)))
	if patch:
		_trail.append(patch)


## Data "airborne": true once it flies (from its phase on).
func airborne() -> bool:
	var rules: Dictionary = boss.data.get("airborne", {})
	return not rules.is_empty() and phase >= int(rules.get("from_phase", 2))


## Where it hovers between attacks: "airborne" height up in the air, else on the floor.
func _rest_height() -> float:
	return float((boss.data.get("airborne", {}) as Dictionary).get("height", 4.0)) if airborne() else 0.0


## Glides to its resting height; up there it bobs a little with its wing beats.
func _hover(delta: float) -> void:
	var rest: float = _rest_height()
	if rest <= 0.0 and _air <= 0.0:
		return
	_air = move_toward(_air, rest, AIR_CLIMB * delta)
	boss.set_jump(_air + (sin(boss.age() * 3.0) * 0.25 if _air > 1.0 else 0.0))


## Data "spray_volleys": how many fans one spray fires (at least 1).
func _volleys() -> int:
	return maxi(1, int(boss.data.get("spray_volleys", 1)))


func _finish() -> void:
	if rage and _attack == "rage_charge":
		rage.stop()
	boss.end_attack()
	boss.hidden_phase = false
	boss.set_jump(_air)
	boss.reflecting = false
	boss.stun_left = 0.0 if _attack != "charge" else boss.stun_left
	_quick = false
	_attack = ""
	# Data "attack_pause": factor on the pause of this boss (the dragon attacks more often).
	_wait = PAUSE * _pause_factor() * maxf(0.1, float(boss.data.get("attack_pause", 1.0)))


func _start(toward: Vector3) -> void:
	boss.show_attack(_attack)
	_dir = toward
	_step = 0.0
	_done_once = false
	match _attack:
		"dash":
			_left = 1.2
		"charge":
			_left = 3.0
		"summon":
			_left = 0.6
			for i in (3 if angry() else 2):
				boss.summon_near(Vector3(boss.rng.randf_range(-1.5, 1.5), 0, boss.rng.randf_range(-1.5, 1.5)))
		"wall_toss":
			_left = 1.7
			boss.wobble(0.5)
			boss.cry("attack")
		"rat_wave":
			_left = 0.8
			var rect: Rect2 = boss.room_rect(1.0)
			var far_side: float = rect.position.y if boss.player.global_position.z > boss.global_position.z else rect.end.y
			for i in (7 if angry() else 5):
				var x: float = lerpf(rect.position.x, rect.end.x, (i + 0.5) / (7.0 if angry() else 5.0))
				boss.summon_at(Vector3(x, 0, far_side))
		"ring":
			_left = 0.5
			_ring(int(boss.data.get("ring", 8)) + (4 if angry() else 0), 0.0, 1.0)
		"spray":
			# Data "spray_volleys": more fans one after the other (each a bit turned).
			_left = 0.5 + (_volleys() - 1) * VOLLEY_GAP
			_turn = 1.0
			boss.shoot_spray(int(boss.data.get("spray", 3)) + (2 if angry() else 0), 12.0, {})
		"spiral":
			_left = 2.2
		"burrow":
			_left = 2.4
			boss.hidden_phase = true
			boss.sound("boss_burrow")
		"leap":
			_left = 1.3
			_target = boss.player.global_position
			boss.mark(_target, 1.6, 1.0)
		"sky_meteors":
			var meteors: int = int(boss.data.get("meteors", 4)) + (2 if angry() else 0)
			_left = SKY_RISE * 2.0 + meteors * METEOR_GAP + METEOR_FALL
			_turn = 0.0
			boss.hidden_phase = true
			boss.cry("attack")
			boss.sound("boss_teleport", 0.7)
		"dive":
			_left = 0.8 + 0.45 + 1.4
			_target = boss.player.global_position
			boss.mark(_target, 1.3, 0.8)
			boss.cry("attack")
			boss.wobble(0.8)
		"gust":
			_left = 1.1
			boss.wobble(0.55)
			AudioManager.play_stream_at(SoundSynth.make(WIND, "cry"), boss.global_position, boss.dungeon.effects, 0.8, -2.0)
		"worm_dive":
			_left = 2.6
			boss.hidden_phase = true
			boss.sound("boss_burrow")
		"acid_spit":
			_left = 2.0
			if boss.hidden_phase:
				Fx.puff(boss.dungeon.effects, boss.global_position + Vector3(0, 0.4, 0), "dust", 1.6)
			boss.hidden_phase = false
			boss.wobble(0.6)
			boss.sound("boss_burrow", 1.3)
		"teleport":
			_left = 1.4
			boss.hidden_phase = true
			boss.sound("boss_teleport")
		"phase":
			_left = 1.8
			boss.hidden_phase = true
			boss.sound("boss_teleport")
		"mirror":
			_left = 2.8 if angry() else 2.2
			boss.reflecting = true
			boss.sound("boss_mirror")
		"web":
			_left = 0.6
			boss.shoot_spray(5, 14.0, {"slows": true, "speed": 0.8})
		"axes":
			_left = 1.6
			for angle: float in ([-25.0, 0.0, 25.0] if not angry() else [-40.0, -20.0, 0.0, 20.0, 40.0]):
				boss.shoot(_dir.rotated(Vector3.UP, deg_to_rad(angle)), {"returns": true, "speed": 1.3})
		"boulder":
			_left = 0.8
			boss.shoot(_dir, {"burst": 8 if angry() else 6, "speed": 0.6, "size": 2.2, "life": 1.4})
		"skulls":
			_left = 0.8
			for i in (5 if angry() else 3):
				boss.shoot(_dir.rotated(Vector3.UP, deg_to_rad(-40.0 + 40.0 * i)), {"homing": 1.6, "speed": 0.7, "life": 4.0})
		"march":
			_left = 0.6
			_march()
		"aimed_shot":
			var draw: float = DRAW_QUICK if _quick else DRAW_TIME * (0.75 if angry() else 1.0)
			_left = draw + RELEASE
			boss.wobble(draw)
			boss.sound("swing")
			# The aim line follows the player while the bow is drawn.
			boss.fire_beam(toward, {"aim": draw, "fire": 0.0, "track": true, "color": Color(1.0, 0.9, 0.4)})
		"snares":
			_left = 1.0
			var turn: float = boss.rng.randf() * TAU
			var middle: Vector3 = boss.player.global_position
			for i in 3:
				boss.throw_snare(middle + Vector3.FORWARD.rotated(Vector3.UP, turn + TAU * i / 3.0) * SNARE_RING, SNARE_LIFE)
		"volley":
			_left = 0.7
			# Data "lead": the fan is aimed where the player will be (not where they are).
			var forward: Vector3 = _lead_aim(ARROW_SPEED * 0.75)
			var arrows: int = 5 if angry() else 3
			for i in arrows:
				boss.shoot(forward.rotated(Vector3.UP, deg_to_rad((i - (arrows - 1) / 2.0) * 16.0)), {"arrow": true, "speed": ARROW_SPEED * 0.75})
		"ice_wall":
			var wall := IceWall.new()
			wall.setup(boss, boss.data.get("ice_wall", {}))
			boss.dungeon.effects.add_child(wall)
			_left = wall.throw_time() + 0.6
			boss.cry("attack")
		"mirrors":
			var rules: Dictionary = boss.data.get("mirrors", {})
			# Not more than "max" at a time: a cross of shots instead.
			if _mirror_count() >= int(rules.get("max", 4)):
				_attack = "cross"
				_start(toward)
				return
			var count: int = int(rules.get("count_angry" if angry() else "count", 2))
			var gap: float = float(rules.get("gap", 2.2))
			var side: Vector3 = toward.cross(Vector3.UP).normalized()
			for i in count:
				var at: Vector3 = boss.global_position + toward * float(rules.get("distance", 2.6)) + side * (i - (count - 1) / 2.0) * gap
				var rect: Rect2 = boss.room_rect(0.8)
				at = Vector3(clampf(at.x, rect.position.x, rect.end.x), 0.0, clampf(at.z, rect.position.y, rect.end.y))
				var mirror := CrystalMirror.new()
				mirror.setup(boss, rules, boss.player.global_position)
				boss.dungeon.effects.add_child(mirror)
				mirror.global_position = at
			_left = float(rules.get("grow", 0.5)) + 0.4
			boss.wobble(0.5)
			boss.cry("attack")
		"laser":
			_left = 1.6
			var aim: float = 0.7 if angry() else 0.9
			for angle: float in ([-30.0, 0.0, 30.0] if angry() else [0.0]):
				boss.fire_beam(toward.rotated(Vector3.UP, deg_to_rad(angle)), {"aim": aim, "fire": 0.6, "width": 0.6, "damage": 2})
		"laser_sweep":
			_left = 3.0
			var way: float = 1.0 if boss.rng.randf() < 0.5 else -1.0
			# Starts beside the player and sweeps across them; behind the boss stays safe.
			boss.fire_beam(toward.rotated(Vector3.UP, -way * 1.2), {"aim": 0.8, "fire": 2.0, "width": 0.5, "damage": 1, "sweep": way * (1.4 if angry() else 1.1)})
		"cross":
			_left = 1.1
			boss.shoot_pattern("cross", {"speed": 0.9})
		"slash":
			var rules: Dictionary = boss.data.get("slash", {})
			var strokes: int = maxi(1, int(rules.get("fan_angry" if angry() else "fan", 1)))
			var step: float = deg_to_rad(float(rules.get("fan_angle", 25.0)))
			var strike: float = 0.0
			for i in strokes:
				var slash := BossSlash.new()
				slash.setup(boss, rules, angry(), (float(i) - float(strokes - 1) * 0.5) * step)
				boss.dungeon.effects.add_child(slash)
				strike = slash.strike_time()
			_left = strike + 0.5
		"smoke":
			var rules: Dictionary = boss.data.get("smoke", {})
			var bombs: int = maxi(1, int(rules.get("bombs_angry" if angry() else "bombs", 1)))
			var spread: float = float(rules.get("spread", 3.0))
			var throw: float = 0.0
			for i in bombs:
				var smoke := BossSmoke.new()
				smoke.setup(boss, rules, (float(i) - float(bombs - 1) * 0.5) * spread)
				boss.dungeon.effects.add_child(smoke)
				throw = smoke.throw_time()
			_left = throw + 0.4
		"chain":
			# One chain at a time: while one is still out it sprays instead.
			if BossChain.of_boss(boss) != null:
				_attack = "spray"
				_start(toward)
				return
			var chain := BossChain.new()
			chain.setup(boss, boss.data.get("chain", {}), angry())
			boss.dungeon.effects.add_child(chain)
			_left = chain.throw_time() + 0.35
		"claw_slash":
			var claw: Dictionary = boss.data.get("claw", {})
			var cuts: int = maxi(1, int(claw.get("count_air" if airborne() else "count", 1)))
			var gap: float = float(claw.get("gap", 0.3))
			var strike: float = 0.0
			for i in cuts:
				var cut := BossSlash.new()
				cut.setup(boss, claw, angry(), 0.0, i * gap)
				boss.dungeon.effects.add_child(cut)
				strike = cut.strike_time()
			_left = strike + 0.4
			boss.cry("attack")
		"talon_dive":
			var talon: Dictionary = boss.data.get("talon", {})
			_left = float(talon.get("rise", 0.45)) + float(talon.get("mark", 0.55)) + float(talon.get("fall", 0.2)) + float(talon.get("recover", 0.7))
			_turn = _air
			boss.cry("attack")
			AudioManager.play_stream_at(SoundSynth.make(WIND, "cry"), boss.global_position, boss.dungeon.effects, 1.2, -2.0)
		"fire_breath":
			var fire: float = float(boss.data.get("breath_time", 1.4))
			_left = BREATH_CHARGE + fire
			boss.charge_glow(BREATH_CHARGE)
			boss.wobble(BREATH_CHARGE)
			boss.cry("attack")
			var way: float = 1.0 if boss.rng.randf() < 0.5 else -1.0
			var sweep: float = way * 0.45 if angry() else 0.0
			boss.fire_beam(toward.rotated(Vector3.UP, -sweep * fire * 0.5), {"aim": BREATH_CHARGE, "fire": fire, "width": float(boss.data.get("breath_width", 1.1)), "damage": 2, "sweep": sweep, "color": Color(1.0, 0.45, 0.1), "flames": true})
		"dragon_flight":
			_left = FLIGHT_RISE + FLIGHT_HOVER + FLIGHT_MARK + FLIGHT_FALL + FLIGHT_DAZED
			_from = boss.global_position
			_step = 0.0
			_turn = 0.0
			boss.cry("attack")
			AudioManager.play_stream_at(SoundSynth.make(WIND, "cry"), boss.global_position, boss.dungeon.effects, 0.6, 2.0)
		"lava_fissure":
			_left = 1.4
			boss.wobble(0.5)
			boss.cry("attack")
		"fire_rain":
			_left = 2.2
			_turn = 0.0
			boss.wobble(0.6)
			AudioManager.play_stream_at(SoundSynth.make(WIND, "cry"), boss.global_position, boss.dungeon.effects, 0.7, 0.0)
		"blood_bond":
			var bond := BloodBond.new()
			bond.setup(boss, boss.data.get("blood_bond", {}))
			boss.dungeon.effects.add_child(bond)
			_left = bond.total_time() + 0.2
		"bat_swarm":
			var swarm := BatSwarm.new()
			swarm.setup(boss, boss.data.get("bats", {}))
			boss.dungeon.effects.add_child(swarm)
			_left = swarm.total_time() + 0.1
		"sewer_dive":
			if sewers == null:
				_attack = "burrow"
				_start(toward)
				return
			sewers.start_dive()
			_left = sewers.dive_time() + 0.5
		"cheese":
			var rules: Dictionary = boss.data.get("cheese", {})
			var aside: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, boss.rng.randf() * TAU) * float(rules.get("near", 2.0))
			var cheese := BossCheese.new()
			cheese.setup(boss, rules, boss.player.global_position + aside)
			boss.dungeon.effects.add_child(cheese)
			_left = cheese.throw_time() + 0.4
			boss.wobble(0.3)
			boss.cry("attack")
			# Hungry rats come running from the walls.
			for i in int(rules.get("rats", 2)):
				var rect: Rect2 = boss.room_rect(1.0)
				var x: float = rect.position.x if i % 2 == 0 else rect.end.x
				boss.summon_at(Vector3(x, 0, boss.rng.randf_range(rect.position.y, rect.end.y)))
		"rage_charge":
			rage = BoarRage.new(boss, self, boss.data.get("rage", {}))
			rage.start()
			_left = 30.0
		"lights_out":
			var dark := WispDarkness.new()
			dark.setup(boss, boss.data.get("lights_out", {}))
			boss.dungeon.effects.add_child(dark)
			_left = dark.total_time()
		"ember_ring":
			var ring := EmberRing.new()
			ring.setup(boss, boss.data.get("ember_ring", {}))
			boss.dungeon.effects.add_child(ring)
			_left = ring.total_time()
		"bubbles":
			var rules: Dictionary = boss.data.get("bubbles", {})
			var count: int = int(rules.get("count_angry" if angry() else "count", 4))
			var spread: Array = rules.get("spread", [1.0, 3.0])
			var rect: Rect2 = boss.room_rect(0.8)
			boss.wobble(0.5)
			boss.cry("attack")
			for i in count:
				var at: Vector3 = boss.player.global_position
				if i > 0:
					at += Vector3.FORWARD.rotated(Vector3.UP, boss.rng.randf() * TAU) * boss.rng.randf_range(float(spread[0]), float(spread[-1]))
				at = Vector3(clampf(at.x, rect.position.x, rect.end.x), 0.0, clampf(at.z, rect.position.y, rect.end.y))
				var bubble := BogBubble.new()
				bubble.setup(boss, rules)
				boss.dungeon.effects.add_child(bubble)
				bubble.global_position = at
			_left = float(rules.get("grow", 1.3)) + 0.4
		"return_orb":
			if _orb != null and is_instance_valid(_orb):
				_attack = "spray"
				_start(toward)
				return
			var rules: Dictionary = orb_rules()
			var charge: float = float(rules.get("charge", 1.1))
			_left = charge + 0.3
			_orb = ReturnOrb.new()
			_orb.setup(boss, rules, phase)
			boss.dungeon.effects.add_child(_orb)
			_orb.global_position = boss.global_position + Vector3(0, ReturnOrb.HEIGHT, 0)
			boss.wobble(charge)
			boss.swell(charge)
			boss.cry("attack")


func _run(delta: float, toward: Vector3, distance: float) -> Vector3:
	match _attack:
		"sewer_dive":
			var move: Vector3 = sewers.dive(delta)
			if sewers.done():
				_left = minf(_left, 0.3)
			return move
		"rage_charge":
			var rush: Vector3 = rage.update(delta, toward)
			if rage.done():
				_left = 0.0
			return rush
		"lights_out":
			# She circles the player like her false copies (nobody can tell them apart).
			return _walk_between_like_decoy(toward, distance)
		"ember_ring":
			return toward * boss.speed() * 0.35 if distance > 1.5 else Vector3.ZERO
		"spray":
			var volleys: int = _volleys()
			if int(_turn) < volleys and _left <= 0.5 + (volleys - 1 - _turn) * VOLLEY_GAP:
				var count: int = int(boss.data.get("spray", 3)) + (2 if angry() else 0)
				# Every second fan sits in the gaps of the first.
				var turned: Vector3 = (boss.player.global_position - boss.global_position) * Vector3(1, 0, 1)
				var offset: float = 6.0 if int(_turn) % 2 == 1 else 0.0
				for i in count:
					boss.shoot(turned.normalized().rotated(Vector3.UP, deg_to_rad((i - (count - 1) / 2.0) * 12.0 + offset)), {})
				_turn += 1.0
			return Vector3.ZERO
		"fire_breath":
			# Sparks out of the mouth while it breathes fire.
			if _left < float(boss.data.get("breath_time", 1.4)):
				_dust_wait -= delta
				if _dust_wait <= 0.0:
					_dust_wait = 0.06
					var mouth: Vector3 = boss.mouth_point()
					Fx.puff(boss.dungeon.effects, mouth + toward * 0.6, "fire", 0.9)
			return Vector3.ZERO
		"dragon_flight":
			return _dragon_flight(delta)
		"talon_dive":
			return _talon_dive()
		"lava_fissure":
			if _left <= 0.9 and not _done_once:
				_done_once = true
				boss.shake(0.4)
				var angles: Array[float] = [0.0]
				if phase >= 3:
					angles = [-25.0, 0.0, 25.0]
				for angle: float in angles:
					var aim: Vector3 = toward.rotated(Vector3.UP, deg_to_rad(angle))
					var fissure := FireFissure.new()
					fissure.player = boss.player
					fissure.damage = boss.hit_damage(int(boss.data.get("damage", 2)))
					fissure.cause = "enemy:" + boss.id
					var start: Vector3 = boss.global_position + aim * (boss.radius + 0.4)
					fissure.setup(start, start + aim, 18.0)
					fissure.clip(boss.room_rect(0.3))
					if fissure.points().size() >= 2:
						boss.dungeon.effects.add_child(fissure)
					else:
						fissure.free()
			return Vector3.ZERO
		"wall_toss":
			if _left <= 1.2 and not _done_once:
				_done_once = true
				var count: int = int(boss.data.get("toss", 2)) + (1 if angry() else 0)
				if BossThrows.toss_to_walls(boss, count, 0.9) == 0:
					boss.shoot_spray(int(boss.data.get("spray", 3)), 12.0, {})
			return Vector3.ZERO
		"fire_rain":
			var rocks: int = int(boss.data.get("meteors", 5)) + (3 if angry() else 0)
			if _left <= 1.6 and int(_turn) < rocks and _left <= 1.6 - _turn * (1.4 / rocks):
				var spot: Vector3 = boss.player.global_position
				if _turn > 0.0:
					spot += Vector3.FORWARD.rotated(Vector3.UP, boss.rng.randf() * TAU) * boss.rng.randf_range(0.8, 3.5)
				BossThrows.drop_meteor(boss, spot, METEOR_FALL)
				_turn += 1.0
			return Vector3.ZERO
		"worm_dive":
			return _worm_dive(delta, toward)
		"sky_meteors":
			return _sky_meteors(delta)
		"dive":
			if _left > 1.85:
				boss.flash(0.05)
				return Vector3.ZERO
			if _left > 1.4:
				var to_target: Vector3 = (_target - boss.global_position) * Vector3(1, 0, 1)
				if to_target.length() > 0.3:
					return to_target.normalized() * minf(to_target.length() / delta, boss.speed() * 8.0)
				return Vector3.ZERO
			if _step == 0.0:
				_step = 1.0
				boss.shake(0.4)
				boss.hurt_player_near(1.3)
				boss.stun_left = 1.4
				Fx.puff(boss.dungeon.effects, boss.global_position + Vector3(0, 0.3, 0), "dust", 1.8)
			return Vector3.ZERO
		"gust":
			if _left <= 0.55 and not _done_once:
				_done_once = true
				var away: Vector3 = (boss.player.global_position - boss.global_position) * Vector3(1, 0, 1)
				if away.length() < 7.0 and not boss.player.is_held():
					boss.player.knock(away.normalized() * float(boss.data.get("gust", 9.0)))
				for i in 4:
					Fx.puff(boss.dungeon.effects, boss.global_position.lerp(boss.player.global_position, (i + 1) / 5.0) + Vector3(0, 1.0, 0), "ghost_puff", 0.6)
			return Vector3.ZERO
		"acid_spit":
			if _left <= 1.4 and not _done_once:
				_done_once = true
				var count: int = int(boss.data.get("spit", 4)) + (2 if angry() else 0)
				for i in count:
					var spot: Vector3 = boss.player.global_position
					if i > 0:
						spot += Vector3.FORWARD.rotated(Vector3.UP, boss.rng.randf() * TAU) * boss.rng.randf_range(1.2, 2.6)
					BossThrows.lob_acid(boss, spot, 0.8 + 0.08 * i)
			return Vector3.ZERO
		"dash":
			if _left > 0.6:
				boss.flash(0.05)
				_dir = toward
				return Vector3.ZERO
			return _dir * boss.speed() * 4.5
		"charge":
			if _left > 2.3:
				boss.flash(0.05)
				_dir = toward
				return Vector3.ZERO
			if boss.stun_left > 0.0:
				return Vector3.ZERO
			if boss.hit_wall():
				# Ran into the wall: dazed, takes double damage.
				boss.stun_left = STUN_TIME
				_left = STUN_TIME
				boss.shake(0.4)
				_ring(10, 0.0, 0.8)
				return Vector3.ZERO
			return _dir * boss.speed() * 5.0
		"spiral":
			_step -= delta
			if _step <= 0.0:
				_step = 0.12 if angry() else 0.16
				_turn += 0.45
				_ring(3, _turn, 1.0)
			return Vector3.ZERO
		"burrow":
			# Underground, then a red mark under the player, then up it comes.
			if _left > MARK_TIME + 0.3:
				_target = boss.player.global_position
				return Vector3.ZERO
			if not _done_once:
				_done_once = true
				boss.mark(_target, 1.8, MARK_TIME)
				return Vector3.ZERO
			if _left <= 0.3 and boss.hidden_phase:
				boss.hidden_phase = false
				boss.move_to(_target)
				boss.shake(0.5)
				_ring(12, 0.0, 0.9)
				boss.hurt_player_near(1.6)
			return Vector3.ZERO
		"leap":
			if _left > 0.9:
				boss.flash(0.05)
				return Vector3.ZERO
			var to_target: Vector3 = (_target - boss.global_position) * Vector3(1, 0, 1)
			if to_target.length() < 0.4 or _left <= 0.1:
				if not _done_once:
					_done_once = true
					boss.shake(0.5)
					_ring(10, 0.0, 0.9)
					boss.hurt_player_near(1.7)
				return Vector3.ZERO
			return to_target.normalized() * minf(to_target.length() / 0.15, boss.speed() * 6.0)
		"teleport":
			if _left > 0.8:
				return Vector3.ZERO
			if not _done_once:
				_done_once = true
				# Behind the player (where they do not look).
				var behind: Vector3 = boss.player.global_position + boss.player.global_basis.z * 2.0
				boss.move_to(behind)
				boss.hidden_phase = false
				_dir = (boss.player.global_position - behind) * Vector3(1, 0, 1)
				_dir = _dir.normalized()
				boss.flash(0.2)
			if _left > 0.45:
				return Vector3.ZERO
			return _dir * boss.speed() * 5.0
		"phase":
			if _left <= 0.4 and boss.hidden_phase:
				var around: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, boss.rng.randf() * TAU) * 3.5
				boss.move_to(boss.player.global_position + around)
				boss.hidden_phase = false
				boss.shoot_spray(5, 15.0, {})
			return toward * boss.speed() * 0.5 if boss.hidden_phase else Vector3.ZERO
		"mirror":
			return toward * boss.speed() * 0.4
		"axes":
			return -toward * boss.speed() * 0.3
		"aimed_shot":
			if _left <= RELEASE and not _done_once:
				_done_once = true
				boss.shoot(_lead_aim(ARROW_SPEED), {"arrow": true, "speed": ARROW_SPEED, "damage": 2})
			return Vector3.ZERO
		"cross":
			if _left <= 0.6 and not _done_once:
				_done_once = true
				boss.shoot_pattern("diagonal", {"speed": 0.9})
			return Vector3.ZERO
	return Vector3.ZERO


## `count` shots all around, starting at `turn` radians.
func _ring(count: int, turn: float, speed: float) -> void:
	for i in count:
		boss.shoot(Vector3.FORWARD.rotated(Vector3.UP, turn + TAU * i / count), {"speed": speed})


## A wall of shots across the room towards the player, with one gap to slip through.
func _march() -> void:
	var forward: Vector3 = _dir
	var side: Vector3 = forward.cross(Vector3.UP).normalized()
	var gap: int = boss.rng.randi_range(-3, 3)
	for i in range(-6, 7):
		if absi(i - gap) <= 0:
			continue
		boss.shoot_from(boss.global_position + side * i * 0.9 - forward * 0.5, forward, {"speed": 0.6, "life": 5.0})


func _traits(delta: float) -> void:
	var traits: Array = boss.data.get("traits", [])
	if traits.has("regen") and boss.time_since_hit() > 3.0 and boss.hp < boss.max_hp:
		boss.hp = minf(boss.max_hp, boss.hp + boss.max_hp * 0.015 * delta)
