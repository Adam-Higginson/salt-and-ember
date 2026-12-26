class_name LostShip
extends Node
## The scene after the Grave of the Lanterns: you come up beside a ship lost in the
## fog, climb aboard, and find what her captain means by the flame. She's yours to
## walk from the first rung, and most of it can be done in any order: which hatch
## you go down by, how you wake him, what you cook with.
##
## Nothing here is remembered but in story flags, so [method stand] can put you
## back at any part of it. The words are in data/dialogue/lost_ship.dlg (scenes) and
## lost_ship_talk.dlg (said while you have control).

## Emitted once, when the captain has asked who you are.
signal finished

const FirstWatch = preload("res://scripts/intro/first_watch.gd")
const LINES: StringName = &"lost_ship"
const TALK: StringName = &"lost_ship_talk"
const ADRIFT: StringName = &"ship_adrift"
const FOUND: StringName = &"ship_lost_found"
const ABOARD: StringName = &"ship_lost_aboard"
const KEY: StringName = &"has_captains_key"
const LAID: StringName = &"ship_furnace_laid"
const FURNACE: StringName = &"ship_furnace_lit"
const SPENT: StringName = &"ship_lantern_spent"
const FAMISHED: StringName = &"ship_lantern_famished"
const FED: StringName = &"ship_lantern_fed"
const SEEN: StringName = &"ship_saw_great_lantern"
const ENOUGH: StringName = &"ship_enough_for_me"
const LIT: StringName = &"ship_great_lantern_lit"
const AWAKE: StringName = &"ship_captain_awake"
const DONE: StringName = &"ship_lost_done"
const RANG: StringName = &"ship_lost_rang"
const BLANKET: StringName = &"ship_lost_blanket"
const BLANKET_ON: StringName = &"ship_lost_blanket_on"
const CARD: StringName = &"ship_soup_card_read"
## Plain tomato soup has come out of the pot, so its recipe is yours.
const MADE_SOUP: StringName = &"ship_made_tomato_soup"
## The captain's cabin and the galley with its crawl, in the ship's space.
const CABIN: AABB = AABB(Vector3(-4.3, 6.4, 6.27), Vector3(8.6, 3.0, 5.6))
const GALLEY: AABB = AABB(Vector3(-7.0, 0.0, -1.1), Vector3(14.0, 6.4, 13.5))
## How far he leans to drink, in radians.
const SIP_LEAN: float = -0.32
## What goes in the soup before the chilli, whole or cut, and what it's cooked in.
const SOUP: Array[StringName] = [&"tomato", &"diced_tomato", &"onion", &"chopped_onion"]
const ONIONS: Array[StringName] = [&"onion", &"chopped_onion"]
const WET: Array[StringName] = [&"rainwater", &"boiling_water"]
## How long the soup takes to bring him round, in seconds.
const COMES_ROUND: float = 1.9
## How far above the table he gives out, in metres.
const FALLS_FROM: float = 0.42
## Lifting him off the table: seconds into Stand_Him_Up when you have hold of him, when
## he is on his hook, and when you let go.
const HANDS_ON: float = 0.9
const ON_HIS_HOOK: float = 1.75
const HANDS_OFF: float = 2.05
## How far he sags on the hook, in radians, until he is fed.
const DROOPS: float = 0.09
## How deep you hang in the water at the boat, in metres.
const UP_TO_THE_CHEST: float = 0.98
## Where he hangs as you climb: at your side, clear of your back.
const HIP: Vector3 = Vector3(0.44, 0.85, 0.2)
const FIREWOOD: StringName = &"firewood"
## Said as often as they're needed. Everything else is said once.
const AGAIN: Array[StringName] = [&"go_back", &"locked", &"fog_at_the_hatch",
		&"nothing_to_burn", &"pot_spoilt", &"pot_wants_water", &"pot_wants_tomato",
		&"pot_wants_onion", &"pot_wants_cutting", &"pot_wants_what",
		&"adrift_left", &"adrift_right", &"adrift_idle", &"adrift_call"]
## How long a pot can sit with nothing happening in it before he says so, in
## seconds: full, and with room for more.
const FULL_STALL: float = 3.0
const STALL: float = 14.0
## How long a line waits for a quiet moment before it's too late to say.
const STALE: float = 9.0

@export var player: Player3D
@export var ship: Node3D
@export var relit: GreatLanternRelit
@export var hold: FogHold
@export var fade: ScreenFade
@export var prompt: CutscenePrompt
@export var hud: Hud3D
@export var climb: LadderClimb
@export var captain: SleepingCaptain
@export var sounds: LostShipSound
@export var boat: Rowboat
## Where you cling to the boat.
@export var clinging_at: Marker3D
@export var hob: Hob
@export var chopping_board: Counter3D
@export var supper: SupperTable
@export var furnace: Interactable3D
@export var lamp_reach: Interactable3D
@export var log_in_the_grate: Node3D
@export var blanket_on_him: Node3D
@export var bow_fog: FogEdge
@export var hatch_fog: Array[FogEdge] = []
## Where he lies, and where he waits by the window.
@export var on_the_table: Marker3D
@export var on_the_hook: Marker3D
@export var by_the_window: Marker3D
## What happens before you find her.
@export var adrift: Adrift
@export var locks: Array[Lock] = []
@export var points: Node3D
@export var keeper: LostShipKeeper
## Leans his flame, and has him say something, when you're at a loss.
@export var guide: QuestGuide
## Whether to begin as soon as the scene is ready. Off when the story's flow begins it.
@export var begin_on_start: bool = true
## How far his light holds the fog off, in metres, while he's nearly out and once
## he's well.
@export var low_reach: float = 4.2
@export var well_reach: float = 12.0
## How thick the graveyard's fog is about you: in the water, aboard, and once he has
## pushed it back from the glass.
@export var water_fog: float = 0.075
@export var deck_fog: float = 0.27
@export var seen_fog: float = 0.055
## How thick it closes in again over the bow once you leave the glass, and how far he
## holds it as you walk out into it: more, the nearer you come to the great lantern.
@export var walk_fog: float = 0.36
@export var walk_reach: float = 5.4
@export var bow_reach: float = 10.5
@export_group("Shots and lights")
## The camera while you go over the rail, the board her lightning reads out, and the
## bolt that lights all of her as you climb.
@export var over_the_rail: Node3D
@export var name_board: NameBoard
@export var thunderbolt: Thunderbolt
## Where he goes ahead of you, over the rail.
@export var he_goes_first: Node3D
## The gleam on the brass, once the fog's off it.
@export var glint: MeshInstance3D
## How thick the far fog is once he has pushed it back from the bow (see
## [member GreatLanternRelit.cold_density]).
@export var seen_density: float = 0.012
## And once it has shut again, as you walk out into it.
@export var walk_density: float = 0.04
## Where he goes over her rail, before he waits for you inside it.
@export var over_her_rail: Node3D

var running: bool = false
## Whether what you learnt from the soup is still to be given. Nothing's saved till it is.
var paying: bool = false

var _spirit: LanternSpirit
var _model: CharacterModel
var _hip: Node3D
## What carries him down as he falls to the table.
var _fall: Node3D
var _clock: float = 0.0
var _said: Dictionary[StringName, bool] = {}
var _flash: Tween
var _clinging: bool = false
var _window_open: float = 0.0
## How far the fog has gathered over the bow again since, 0 to 1.
var _gathered: float = 0.0
var _lit_as_far_as: float = -1.0
# How well he was fed, 0 to 1, until there's a moment to say so.
var _cooked: float = -1.0
var _rest_in: float = 22.0
var _stalled: float = 0.0
# Lines waiting for a quiet moment, and when each was asked for.
var _waiting: Dictionary[StringName, float] = {}
var _murmur: RemarkPlayback = null
var _saying: StringName = &""
## What he was cut off saying, once each: a second time he lets it go.
var _cut_off: Array[StringName] = []
var _pot_wanted: StringName = &""
## How often he has nudged you towards each thing, so he never says it the same way twice
## running.
var _nudges: Dictionary[StringName, int] = {}
var _news: JournalNews
var _tween: Tween
var _gathering: Tween


func _ready() -> void:
	_spirit = player.get_node(^"LanternSpirit") as LanternSpirit
	_model = player.get_node(^"Model/Character") as CharacterModel
	# Made here and not above, or a ship that never joins the tree would leave them behind.
	_hip = Node3D.new()
	_fall = Node3D.new()
	_hip.position = HIP
	player.get_node(^"Model").add_child(_hip)
	on_the_table.get_parent().add_child(_fall)
	relit.can_light = func() -> bool: return _is(FED) and _is(ENOUGH)
	hold.add(_spirit, _his_reach)
	# From the glass outwards: the deck, the rail, the boom, and last what hangs off it.
	hold.add(by_the_window, func() -> float: return 19.0 * _window_open * (1.0 - _gathered))
	hold.add(ship.get_node(^"Marks/OverTheBurner") as Node3D,
			func() -> float: return 0.0 if _is(LIT) \
					else 10.0 * smoothstep(0.62, 1.0, _window_open) * (1.0 - _gathered))
	Game.dialogue.flag_changed.connect(_on_flag)
	climb.topping_out.connect(func() -> void:
		if _murmur != null:
			_murmur.stop()
		player.camera_rig.hold_shot(over_the_rail, true)
		_spirit.hold_at(over_her_rail)
		get_tree().create_timer(0.7, false).timeout.connect(func() -> void:
			if _spirit.held == over_her_rail:
				_spirit.hold_at(he_goes_first))
		# Turned now, so it has settled behind you by the time it's wanted.
		player.camera_rig.look_along(Vector3(0.35, 0.0, 0.94)))
	climb.topped_out.connect(_over_the_rail)
	sounds.storm.struck.connect(_light_the_name)
	bow_fog.turned_back.connect(_say.bind(&"go_back"))
	for edge: FogEdge in hatch_fog:
		edge.turned_back.connect(_say.bind(&"fog_at_the_hatch"))
	for lock: Lock in locks:
		lock.rattled.connect(_say.bind(&"locked"))
	_wire_the_furnace()
	_wire_the_lamp()
	captain.crewmate.talk = &""
	var him: Interactable3D = captain.crewmate.get_node(^"Reach") as Interactable3D
	him.describe_interact = _captain_prompt
	him.interacted.connect(_rouse)
	for node: Node in points.get_children():
		var point: InteractionPoint = node as InteractionPoint
		if point != null:
			point.used.connect(_on_looked)
	hob.slot.food_made.connect(_on_food_made)
	supper.shared.connect(_on_shared)
	guide.nudged.connect(_on_nudged)
	boat.controls_enabled = false
	adrift.noticed.connect(_say)
	for part: String in ShipFindsYou.LOST_GEAR:
		(boat.get_node(part) as Node3D).hide()
	_join_the_talk.call_deferred()
	_news = JournalNews.new()
	add_child(_news)
	_news.join(hud)
	if begin_on_start:
		begin.call_deferred()


func _join_the_talk() -> void:
	var talk: Conversation = Conversation.find(self)
	if talk != null:
		talk.cue.connect(_on_cue)
		talk.started.connect(func(_tree: StringName) -> void:
			_hush()
			_knife_away(true))
		talk.ended.connect(func(_tree: StringName) -> void:
			captain.let_go()
			_knife_away(false)
			_put_him.call_deferred())


# The first sight of all of her comes by lightning: something hangs off the bow.
func _on_cue(cue: StringName, args: PackedStringArray) -> void:
	if cue == &"start":
		# The two of them together have no trouble with it.
		_gather(0.0, 2.4)
	if cue == &"shot" and not args.is_empty() and args[0] == "free" and _is(SEEN) and not _is(LIT):
		# It has shut behind the cut, so you walk out into it.
		_shut_the_bow()
	if cue == &"hold_up":
		captain.let_go()
	if cue == &"shot" and not args.is_empty() and args[0] == "table_close":
		_drop_him()
	if cue == &"anim" and args.size() > 1:
		if args[1] == "Stand_Him_Up":
			_stand_him_up()
		elif args[1] == String(SleepingCaptain.STIR):
			captain.stir()
	if cue == &"shot" and not args.is_empty() and args[0] == "boat_wide":
		await _wait(0.6)
		sounds.storm.strike_now()


func _exit_tree() -> void:
	if Game.dialogue.flag_changed.is_connected(_on_flag):
		Game.dialogue.flag_changed.disconnect(_on_flag)


## Starts it from the furthest part the flags say you've reached. Returns whether
## it began.
func begin() -> bool:
	if running:
		return false
	running = true
	Game.dialogue.set_flag(&"has_chefs_knife")
	# He carried it through the storm, so it came aboard with you.
	Game.dialogue.set_flag(&"home_journal")
	player.give_owned_tools()
	_spirit.leave_home()
	_spirit.min_warmth = 0.12
	_spirit.weakest_flame = 0.12
	_spirit.comes_round_in = COMES_ROUND
	stand()
	if _is(FOUND) or _is(ABOARD):
		adrift.clear_the_water()
	if not _is(ABOARD):
		_come_up()
	elif _is(DONE):
		finished.emit.call_deferred()
	return true


## Puts everything as the flags say it is, at once: for beginning, and for a voyage
## carried on.
func stand() -> void:
	var fed: bool = _is(FED)
	if fed:
		Game.dialogue.clear(LanternSpirit.LOW_FLAG)
	else:
		Game.dialogue.set_flag(LanternSpirit.LOW_FLAG)
	_spirit.low_warmth = 0.12 if _is(FURNACE) else 0.26
	_spirit.warmth = 1.0 if fed else _spirit.low_warmth
	relit.hearth = 1.0 if _is(FURNACE) else 0.0
	hob.lit = _is(FURNACE)
	# Once it burns, what you want at the stove is the pan.
	furnace.enabled = not _is(FURNACE)
	log_in_the_grate.visible = _is(LAID)
	blanket_on_him.visible = _is(BLANKET_ON)
	_window_open = 1.0 if _is(SEEN) else 0.0
	_gathered = 1.0 if _is(SEEN) and not _is(LIT) else 0.0
	if _is(SEEN):
		_far_fog()
	captain.frost = 0.0 if _is(LIT) else 1.0
	if _is(AWAKE):
		captain.awake_already()
	_take_the_blanket(_is(BLANKET))
	if _is(LIT):
		relit.light_at_once()
	_spirit.face().dying = _how_far_gone()
	sounds.storm.rim_light = 2.6 if fed else 1.0
	sounds.storm.thickness = _fog_now()
	_set_edges()
	if _is(ABOARD):
		_place_by_flags()
		if keeper.bring_back():
			_spirit.snap_to_player()
			_put_him(true)
	hold.settle()


func _place_by_flags() -> void:
	var mark: String = "TopOfTheLadder"
	if _is(LIT):
		mark = "OutOnTheWalkway"
	elif _is(FURNACE):
		mark = "ByTheFurnace"
	elif _is(KEY):
		mark = "BesideTheCaptain"
	var spot: Node3D = ship.get_node("Marks/" + mark) as Node3D
	player.global_transform = Transform3D(Basis(), spot.global_position)
	player.reset_motion()
	player.reset_physics_interpolation()
	player.camera_rig.look_along(-spot.global_basis.z)
	_spirit.snap_to_player()
	_put_him(true)


func _process(delta: float) -> void:
	if not running:
		return
	_clock += delta
	boat.capsize_roll = deg_to_rad(176.0 + 3.0 * sin(_clock * 0.8))
	if _clinging:
		_cling(delta)
	var talking: bool = _in_a_scene()
	hud.visible = talking or not (_clinging or climb.is_climbing() or adrift.is_kicking())
	_hear()
	if _lit_as_far_as != relit.spread:
		_lit_as_far_as = relit.spread
		captain.light_from(relit.global_position, relit.spread * relit.whole_ship, relit.spread >= 1.0)
	if climb.is_climbing():
		_on_the_ladder()
	if _is(SEEN):
		sounds.storm.thickness = _fog_now()
		if not _is(LIT):
			_far_fog()
	# A table or a hook has his weight only while he's on it.
	_spirit.set_down = adrift.is_under_way() or not _is(LIT) and _is(SPENT) and _spirit.held in [_fall, on_the_table, on_the_hook]
	var free: bool = player.controls_enabled and not talking
	_news.show_if(free and hud.wants_play_parts(), player)
	guide.enabled = free and _is(ABOARD)
	_say_what_waited()
	if free:
		_notice(delta)


func _unhandled_input(event: InputEvent) -> void:
	if not running or _in_a_scene() or not player.controls_enabled or climb.is_climbing() \
			or ViewButton.is_raw(event):
		return
	var at_recipes: bool = event is InputEventKey and event.is_action_pressed(&"journal_recipes")
	if (at_recipes or event.is_action_pressed(&"journal")) \
			and _news.read(FirstWatch.island_journal(Game.quests, Game.dialogue), player, at_recipes):
		get_viewport().set_input_as_handled()


# How near going out he is, for his glass and his flame.
func _how_far_gone() -> float:
	if _is(FED):
		return 0.0
	return 1.0 if _is(SPENT) else 0.6


func _fog_now() -> float:
	if _is(SEEN):
		return lerpf(seen_fog, walk_fog, _gathered)
	return deck_fog if _is(ABOARD) else water_fog


func _is(flag: StringName) -> bool:
	return Game.dialogue.is_set(flag)


func _in_a_scene() -> bool:
	var talk: Conversation = Conversation.find(self)
	return talk != null and talk.is_active()


## How far his own light holds the fog: hardly at all as it leans on him near the bow.
func _his_reach() -> float:
	if _is(FED):
		# He doesn't know his own strength until he puts it to the glass.
		var ahead: float = lerpf(walk_reach, bow_reach, smoothstep(-13.0, -18.0, _here().z))
		return lerpf(lerpf(low_reach, well_reach, _window_open), ahead, _gathered)
	if _is(SPENT):
		return 0.0
	var pressed: float = smoothstep(-5.0, -13.0, _here().z) if _here().z < -5.0 else 0.0
	return low_reach * (1.0 - 0.45 * pressed) * (1.0 + 0.05 * sin(_clock * 3.1))


func _here() -> Vector3:
	return ship.to_local(player.global_position)


# ------------------------------------------------------------- coming up

func _come_up() -> void:
	fade.cover_white_now()
	player.controls_enabled = false
	player.set_physics_process(false)
	var berth: Transform3D = boat.global_transform
	var bow: float = boat.heading
	# Upside down, whether or not the sea has had hold of it yet.
	berth.basis = Basis.from_euler(Vector3(0.0, bow, boat.capsize_roll))
	sounds.alone = not _is(FOUND)
	if not _is(FOUND):
		sounds.shut()
		# Once: carrying on from here doesn't use up another of the saves the game makes.
		if not _is(ADRIFT):
			Game.dialogue.set_flag(ADRIFT)
			keeper.keep_now()
		await adrift.play()
		if not is_inside_tree():
			return
		Game.dialogue.set_flag(FOUND)
		keeper.keep_now()
	# She has swung side on to the ladder.
	boat.global_transform = berth
	boat.heading = bow
	boat.reset_physics_interpolation()
	sounds.storm.thickness = _fog_now()
	_clinging = true
	_cling(0.0)
	player.face_towards(player.global_position - clinging_at.global_basis.z)
	player.reset_physics_interpolation()
	_spirit.hold_at(boat.get_node(^"HisPlace") as Node3D, true)
	if fade.is_covering():
		fade.fade_in(2.0)
	await _play(&"start")
	_spirit.hold_at(boat.get_node(^"HisPlace") as Node3D, true)
	prompt.show_prompt("Take hold of the ladder", true)
	while get_tree().paused or not Input.is_action_just_pressed(&"interact"):
		await get_tree().process_frame
		if not is_inside_tree():
			return
	prompt.hide_prompt()
	take_the_ladder()


## Off the boat and on to the ladder, with him hooked on your belt.
func take_the_ladder() -> void:
	_clinging = false
	_model.shown_clip = &""
	climb.start(player, 0)
	# At your side, clear of your back.
	_spirit.hold_at(_hip, false)
	player.camera_rig.look_along(-climb.ladder.outward())


func _cling(delta: float) -> void:
	var there: Transform3D = clinging_at.global_transform
	# Chest deep whatever the swell does, a little behind it, as anything that floats is.
	var sea: Sea = get_tree().get_first_node_in_group(&"sea") as Sea
	if sea != null:
		var deep: float = FloatOnSea.surface_height(sea, there.origin) - UP_TO_THE_CHEST
		there.origin.y = deep if delta <= 0.0 \
				else lerpf(player.global_position.y, deep, 1.0 - exp(-5.0 * delta))
	player.global_transform = there
	_model.shown_clip = &"Cling"
	_model.shown_at = fmod(_clock, maxf(_model.clip_length(&"Cling"), 0.1))


# A gust takes the ladder halfway up, and somewhere above you her bell answers it.
func _on_the_ladder() -> void:
	if climb.share() > 0.28 and not _said.has(&"her_name"):
		_said[&"her_name"] = true
		# A flash already dying away would hold her name dim through it.
		if _flash != null:
			_flash.kill()
		thunderbolt.strike()
		sounds.thunder_close()
	if climb.share() < 0.45 or _said.has(&"ladder"):
		return
	_said[&"ladder"] = true
	climb.ladder.gust()
	sounds.play(&"sail_1", -8.0)
	await _wait(1.0)
	sounds.ring()
	await _wait(1.4)
	_said.erase(&"ladder")
	_say(&"ladder")


func _over_the_rail() -> void:
	_spirit.let_go()
	Game.dialogue.set_flag(ABOARD)
	# It stays where it is until both your feet are down, then cuts to behind you: a glide
	# between the two would go through your face.
	player.camera_rig.release_shot(true)
	create_tween().tween_property(sounds.storm, ^"thickness", deck_fog, 4.0)
	await _wait(1.6)
	_say(&"aboard")


# Lightning finds the letters cut in her side, for as long as it lasts.
func _light_the_name() -> void:
	if _is(LIT) or thunderbolt.is_striking():
		return
	_flash = create_tween()
	_flash.tween_method(name_board.set_lightning, 0.0, 1.0, 0.12)
	_flash.tween_method(name_board.set_lightning, 1.0, 0.0, 1.3).set_ease(Tween.EASE_OUT) \
			.set_trans(Tween.TRANS_CUBIC)


# ------------------------------------------------------------- the dark deck

# What there is to notice as you go about: never a marker, and never twice.
func _notice(delta: float) -> void:
	var at: Vector3 = _here()
	var below: bool = GALLEY.has_point(at)
	if not _is(KEY) and _is(ABOARD) and at.distance_to(Vector3(1.9, 6.6, 5.0)) < 2.6:
		_say(&"at_the_door")
	if below and not _is(FURNACE):
		if at.y < 2.0:
			_say(&"supper")
		if at.distance_to(Vector3(0.0, 1.0, 2.0)) < 3.2:
			_say(&"the_furnace")
	if _is(FED) and not _is(SEEN):
		# Upstairs, on the balcony by the glass: not from the table below it.
		if at.y > 3.3 and by_the_window.global_position.distance_to(player.global_position) < 4.5:
			_look_out()
	if _is(SEEN) and not _is(LIT):
		if at.y > 3.3 and at.z < -7.0 and not below:
			_say(&"follow")
		if at.z < -16.6 and at.y > 3.3:
			_say(&"enormous")
		if at.z < -18.6 and not _is(ENOUGH):
			_play(&"enough")
	if _is(LIT) and not _is(DONE) and CABIN.has_point(at):
		_last_words()
	if _is(FAMISHED) and not _is(FED):
		if at.distance_to(Vector3(0.0, 1.0, 2.0)) < 2.4:
			_say(&"hot_enough")
		# What's wrong in the pot matters more than how he feels.
		if _stalled <= 0.0:
			_rest_in -= delta
		if _rest_in <= 0.0:
			_rest_in = INF
			_say(&"resting")
		_mind_the_pot(delta)


func _take_the_blanket(gone: bool) -> void:
	var her: ShipState = ship.get_node(^"Model") as ShipState
	her.take(her.get_node(^"CaptainBlanket") as MeshInstance3D, gone)


func _on_looked(point: InteractionPoint) -> void:
	match point.id:
		&"ship_bell":
			sounds.ring()
			if not _is(KEY):
				Game.dialogue.set_flag(RANG)
			_say(&"bell")
		&"ship_blanket":
			Game.dialogue.set_flag(BLANKET)
			_take_the_blanket(true)
			_say(&"blanket")
		&"ship_card":
			Game.dialogue.set_flag(CARD)
			_say(&"card")
		_:
			_say(StringName(String(point.id).trim_prefix("ship_")))


# Says section [param section] of the talk file in bubbles, once.
func _say(section: StringName) -> void:
	var once: bool = section not in AGAIN and not String(section).begins_with("nudge_")
	if once and _said.has(section):
		return
	if _in_a_scene() or _hands_busy() or _murmur != null and _murmur.is_playing():
		# Nobody talks across anybody, or over a scene, or while you're bent over the pot.
		if once and not _waiting.has(section):
			_waiting[section] = _clock
		return
	_waiting.erase(section)
	_said[section] = true
	_saying = section
	var tree: DialogueTree = DialogueLibrary.find(TALK)
	if tree == null or not tree.has_section(section):
		return
	var speakers: Dictionary[StringName, Speaker] = {}
	for node: Node in get_tree().get_nodes_in_group(Speaker.GROUP):
		var speaker: Speaker = node as Speaker
		if speaker.who == &"":
			continue
		# A voice through a door comes from whichever of its places is nearest you.
		var other: Speaker = speakers.get(speaker.who)
		if other == null or speaker.global_position.distance_to(player.global_position) \
				< other.global_position.distance_to(player.global_position):
			speakers[speaker.who] = speaker
	_murmur = RemarkPlayback.new()
	_murmur.start(Remark.from_section(tree, section), speakers, Game.dialogue)


func _hands_busy() -> bool:
	return (hob.get_node(^"HandCooking") as HandCooking).busy


func _say_what_waited() -> void:
	if _hands_busy() and _murmur != null and _murmur.is_playing():
		# It would hang across the view of the pot. He'll say it again after.
		_murmur.stop()
		if _saying not in _cut_off:
			_cut_off.append(_saying)
			_waiting[_saying] = _clock
			_said.erase(_saying)
		return
	if _waiting.is_empty() or _in_a_scene() or _hands_busy() \
			or _murmur != null and _murmur.is_playing():
		return
	var section: StringName = _waiting.keys()[0]
	var asked: float = _waiting[section]
	_waiting.erase(section)
	if _clock - asked < STALE:
		_say(section)


# While he's low he hasn't the breath to chatter ([method LanternSpirit.remark]), so
# what he says when you're at a loss is said here.
func _on_nudged(_quest: Quest, moment: StringName) -> void:
	if _spirit.is_low():
		_nudges[moment] = _nudges.get(moment, 0) + 1
		# Once you have the recipe and no onion, where to find one is the useful thing.
		var said: StringName = moment
		if moment == &"nudge_fed" and _is(CARD) and needs_onion():
			said = &"nudge_onion"
		_say(StringName("%s_%d" % [said, 2 - _nudges[moment] % 2]))


## Whether there's no onion yet: none on you, on the board or in the pot, and no
## soup made with one.
func needs_onion() -> bool:
	for id: StringName in ONIONS:
		if player.toolbar.has_item(id):
			return false
	var found: Array[StringName] = []
	# The board is a vessel too, and so is a pot or bowl you're carrying: an onion in one is
	# in its contents.
	var places: Array[ItemInstance] = player.toolbar.get_items()
	places.append_array([chopping_board.slot.get_item(), hob.slot.get_item()])
	for held: ItemInstance in places:
		if held == null:
			continue
		found.append(held.item.id)
		if held.is_vessel():
			for food: ItemInstance in held.contents.get_contents():
				found.append(food.item.id)
	return not found.any(func(id: StringName) -> bool:
			return id in ONIONS or id == &"tomato_soup" or id == &"spicy_tomato_soup")


# ------------------------------------------------------------- the captain

func _captain_prompt(_who: Player3D) -> String:
	if _is(KEY):
		return ""
	return "Lay the blanket over him" if _is(BLANKET) and not _is(BLANKET_ON) else "Speak to him"


func _rouse(_who: Player3D) -> void:
	if _is(KEY) or _in_a_scene():
		return
	if _is(BLANKET):
		Game.dialogue.set_flag(BLANKET_ON)
	await _play(&"captain")
	captain.asleep()


# ------------------------------------------------------------- the furnace

func _wire_the_furnace() -> void:
	furnace.describe_use = func(who: Player3D) -> String:
		var held: ItemInstance = who.arms.top()
		return "Put the wood in" if not _is(LAID) and held != null and held.item.id == FIREWOOD else ""
	furnace.describe_interact = func(_who: Player3D) -> String:
		return "Ask him to light it" if _is(LAID) else "Look in the furnace"
	furnace.used.connect(func(who: Player3D) -> void:
		var held: ItemInstance = who.arms.top()
		if not _is(LAID) and held != null and held.item.id == FIREWOOD:
			who.arms.take_top()
			who.reach_out()
			sounds.play_at(&"door_knock_2", furnace.global_position, -10.0)
			Game.dialogue.set_flag(LAID))
	furnace.interacted.connect(func(_who: Player3D) -> void:
		if _is(LAID):
			_play(&"furnace")
		else:
			_say(&"nothing_to_burn"))


func _wire_the_lamp() -> void:
	lamp_reach.describe_interact = func(_who: Player3D) -> String:
		return "Stand him up" if _is_fallen() else ""
	lamp_reach.interacted.connect(func(_who: Player3D) -> void:
		if _is_fallen():
			_play(&"famished"))


func _is_fallen() -> bool:
	return _is(SPENT) and not _is(FAMISHED) and not _is(FED)


# ------------------------------------------------------------- the soup

# A pot with nothing happening in it: he says what's missing, or that it's past
# saving. Only what the card says, and only once you've read it.
func _mind_the_pot(delta: float) -> void:
	var wants: StringName = what_the_pot_wants(hob.slot.get_item(), _is(CARD))
	if wants != _pot_wanted:
		_pot_wanted = wants
		_stalled = 0.0
	if wants == &"":
		return
	var before: float = _stalled
	_stalled += delta
	var after: float = FULL_STALL if wants == &"pot_spoilt" else STALL
	if before < after and _stalled >= after:
		_say(wants)
	elif _stalled > after + 40.0:
		_stalled = 0.0


## What to say about [param pot] when nothing is happening in it: a section of the
## talk file, or "" if it's empty, cooking or soup already.
static func what_the_pot_wants(pot: ItemInstance, knows_how: bool) -> StringName:
	if pot == null or not pot.is_vessel():
		return &""
	var inside: Array[StringName] = []
	for food: ItemInstance in pot.contents.get_contents():
		inside.append(food.item.id)
	if inside.is_empty() or not pot.contents.get_active_reactions().is_empty() \
			or &"tomato_soup" in inside or &"spicy_tomato_soup" in inside:
		return &""
	var dry: Array[StringName] = inside.filter(func(id: StringName) -> bool: return id not in WET)
	if pot.contents.room() <= 0 or dry.any(func(id: StringName) -> bool:
			return id not in SOUP or dry.count(id) > 1) or inside.size() - dry.size() > 1:
		return &"pot_spoilt"
	if not knows_how:
		return &"pot_wants_what"
	if &"tomato" in inside or &"onion" in inside:
		return &"pot_wants_cutting"
	if &"boiling_water" not in inside and &"rainwater" not in inside:
		return &"pot_wants_water"
	return &"pot_wants_onion" if &"diced_tomato" in inside else &"pot_wants_tomato"


func _on_food_made(food: ItemInstance) -> void:
	match food.item.id:
		&"tomato_soup":
			Game.dialogue.set_flag(MADE_SOUP)
			_say(&"tasting")
		&"spicy_tomato_soup":
			_say(&"smells")


func _on_shared(food: ItemInstance, _warmth: float) -> void:
	if food.item.id == &"spicy_tomato_soup":
		_cooked = Crafts.share_of_stars(food.quality)


# ------------------------------------------------------------- the window

# He falls out of the air on to the table: nothing's holding him up any more.
func _drop_him() -> void:
	var talk: Conversation = Conversation.find(self)
	var down: Vector3 = on_the_table.position
	_fall.transform = on_the_table.transform
	_fall.position = down + Vector3(0.0, FALLS_FROM, 0.0)
	_spirit.slumped = 0.12
	_spirit.hold_at(_fall, true)
	var fall: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	fall.tween_interval(0.05)
	fall.tween_property(_fall, ^"position", down, 0.3) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.parallel().tween_property(_spirit, ^"slumped", 1.2, 0.3).set_ease(Tween.EASE_IN)
	fall.tween_callback(func() -> void:
		if talk != null and talk.is_active():
			sounds.play_at(&"lantern_drop", on_the_table.global_position, 0.0, -1.0))
	# One small knock back up, and he's still.
	fall.tween_property(_fall, ^"position", down + Vector3(0.0, 0.05, 0.0), 0.08) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	fall.tween_property(_fall, ^"position", down, 0.08) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


# You take him by his sides, and lift him up on to his hook. The body is the clip's; he
# goes with your hands.
func _stand_him_up() -> void:
	var talk: Conversation = Conversation.find(self)
	if talk != null and talk.is_skipping():
		return  # he's put on his hook as the scene ends
	player.set_physics_process(false)
	_fall.transform = on_the_table.transform
	_spirit.slumped = 1.2
	_spirit.hold_at(_fall, true)
	var hands: Array[HandHold] = []
	var sides: Array[Marker3D] = []
	for left: bool in [true, false]:
		var side: Marker3D = Marker3D.new()
		_fall.get_parent().add_child(side)
		sides.append(side)
		if _model.skeleton != null:
			var hand: HandHold = HandHold.take(_model, left, side)
			hand.curl = HandHold.CUPPED
			hand.body = _model
			hand.elbow_pole = Vector3(-0.5 if left else 0.5, -1.0, 0.2)
			hand.amount = 0.0
			hands.append(hand)
	var to_you: Basis = Basis(Vector3.UP, (player.get_node(^"Model") as Node3D).global_rotation.y)
	var up: Tween = create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	for hand: HandHold in hands:
		up.tween_property(hand, ^"amount", 1.0, 0.3).set_delay(HANDS_ON - 0.3)
		up.tween_property(hand, ^"amount", 0.0, 0.3).set_delay(HANDS_OFF)
	var lifts: float = ON_HIS_HOOK - HANDS_ON - 0.1
	up.tween_method(func(share: float) -> void:
		_fall.position = on_the_table.position.lerp(on_the_hook.position, smoothstep(0.1, 1.0, share)) \
				+ Vector3.UP * 0.17 * sin(PI * share)
		_spirit.slumped = lerpf(1.2, 0.0, smoothstep(0.0, 0.75, share)),
			0.0, 1.0, lifts).set_delay(HANDS_ON + 0.1)
	# He swings on it as he's let go, and hangs there.
	up.tween_property(_spirit, ^"slumped", -0.13, 0.22).set_delay(HANDS_OFF)
	up.tween_property(_spirit, ^"slumped", 0.17, 0.4).set_delay(HANDS_OFF + 0.22)
	up.tween_property(_spirit, ^"slumped", DROOPS, 0.45).set_delay(HANDS_OFF + 0.62)
	var gone: float = 0.0
	while gone < HANDS_OFF + 0.32 and is_inside_tree():
		for i: int in 2:
			# On his ribs either side, palms in.
			var out: Vector3 = to_you.x * (-1.0 if i == 0 else 1.0)
			sides[i].global_transform = Transform3D(Basis((-to_you.z).cross(-out), -to_you.z, -out),
					_spirit.global_position + out * 0.11 + to_you.z * 0.07)
		await get_tree().physics_frame
		gone += get_physics_process_delta_time()
	for hand: HandHold in hands:
		hand.queue_free()
	for side: Marker3D in sides:
		side.queue_free()
	if _spirit.held == _fall:
		_spirit.hold_at(on_the_hook)


# The fog draws back from him at the glass, and shows what's in the bow.
func _look_out() -> void:
	_open_the_fog(4.6)
	await _play(&"window")
	# Skipped, the cut never came.
	if _is(SEEN) and not _is(LIT):
		_shut_the_bow()


func _open_the_fog(seconds: float) -> void:
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	# First there's nothing there at all.
	_tween.tween_interval(0.9)
	_tween.tween_callback(sounds.play.bind(&"fog_lean", -8.0))
	_tween.tween_property(self, ^"_window_open", 1.0, seconds).set_trans(Tween.TRANS_SINE)
	_tween.parallel().tween_property(relit, ^"cold_density", seen_density, seconds)
	_tween.parallel().tween_property(sounds.storm, ^"thickness", seen_fog, seconds)
	_tween.tween_callback(_gleam)


# Lets the fog off the bow, or back over it.
func _gather(goal: float, seconds: float) -> void:
	if _gathering != null:
		_gathering.kill()
	_gathering = create_tween()
	_gathering.tween_property(self, ^"_gathered", goal, seconds).set_trans(Tween.TRANS_SINE)


func _shut_the_bow() -> void:
	_gathered = 1.0
	_far_fog()
	hold.settle()


func _far_fog() -> void:
	relit.cold_density = lerpf(seen_density, walk_density, _gathered)


# He leans over the bowl and draws it up.
func _sip() -> void:
	var bowl: Vector3 = (supper.get_node(^"PlateSpot") as Node3D).global_position + Vector3.UP * 0.08
	var way: Vector3 = _spirit.global_position + Vector3.UP * 0.12 - bowl
	var lean: Tween = create_tween()
	lean.tween_property(_spirit, ^"slumped", SIP_LEAN, 0.5).set_trans(Tween.TRANS_SINE)
	lean.tween_interval(supper.eat_seconds - 1.0)
	lean.tween_property(_spirit, ^"slumped", 0.0, 0.4).set_trans(Tween.TRANS_SINE)
	var drawn: CPUParticles3D = PanFeel.make_steam()
	drawn.color = Color(1.0, 0.3, 0.12, 3.2)
	drawn.amount = 26
	drawn.lifetime = 0.7
	drawn.emission_sphere_radius = 0.035
	drawn.direction = way.normalized()
	drawn.spread = 5.0
	drawn.gravity = Vector3.ZERO
	drawn.initial_velocity_min = way.length() / drawn.lifetime
	drawn.initial_velocity_max = drawn.initial_velocity_min
	drawn.scale_amount_min = 0.35
	drawn.scale_amount_max = 0.7
	add_child(drawn)
	drawn.global_position = bowl
	drawn.emitting = true
	await _wait(supper.eat_seconds - 0.5)
	drawn.emitting = false
	await _wait(1.0)
	drawn.queue_free()


# The last of it slides off the brass.
func _gleam() -> void:
	glint.show()
	var shine: Tween = create_tween()
	shine.tween_property(glint, ^"scale", Vector3.ONE, 0.35).from(Vector3.ONE * 0.05) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	shine.tween_property(glint, ^"scale", Vector3.ONE * 0.05, 0.9).set_trans(Tween.TRANS_SINE)
	shine.tween_callback(glint.hide)


# The murmuring you've heard since you came aboard has stopped.
func _gone_quiet() -> void:
	await _wait(9.0)
	if is_inside_tree() and not _is(AWAKE):
		_say(&"gone_quiet")


func _last_words() -> void:
	sounds.music = false
	await _play(&"who_are_you")
	if not finished.get_connections().is_empty():
		# It ends on black, and stays there for whatever comes next.
		await get_tree().process_frame
		fade.cover_now()
	finished.emit()


# ------------------------------------------------------------- what follows the flags

func _on_flag(flag: StringName, value: int) -> void:
	if not running or value == 0:
		if running and flag == LanternSpirit.LOW_FLAG:
			_spirit.rekindle(1.0, COMES_ROUND)
			_sip()
			var clear: Tween = create_tween()
			clear.tween_property(_spirit.face(), ^"dying", 0.0, COMES_ROUND * 0.7) \
					.set_trans(Tween.TRANS_SINE)
			clear.parallel().tween_property(sounds.storm, ^"rim_light", 2.6, COMES_ROUND)
		return
	match flag:
		&"ship_captain_roused":
			captain.surface()
		LAID:
			log_in_the_grate.show()
		BLANKET_ON:
			blanket_on_him.show()
		FURNACE:
			_catch()
		SPENT:
			_spirit.low_warmth = 0.12
			create_tween().tween_property(_spirit.face(), ^"dying", 1.0, 1.4)
			_set_edges()
		FAMISHED:
			_set_edges()
		FED:
			_set_edges()
			_after_soup()
		SEEN:
			_set_edges()
			# When you have the camera back, it's on the way to her.
			player.camera_rig.look_along(Vector3.FORWARD)
			if _tween != null:
				_tween.kill()
			_window_open = 1.0
		ENOUGH:
			# A little to one side, or a rope hangs down the middle of you.
			player.camera_rig.look_along(Vector3(0.24, 0.0, -1.0))
		LIT:
			if _gathering != null:
				_gathering.kill()
			_gathered = 0.0
			_set_edges()
			create_tween().tween_property(captain, ^"frost", 0.0, 6.0)
			_gone_quiet()
		AWAKE:
			_waiting.clear()  # whatever he had to say, this is bigger
			captain.wake()


func _catch() -> void:
	hob.lit = true
	furnace.enabled = false
	sounds.play_at(&"stove_catch", furnace.global_position)
	var up: Tween = create_tween()
	up.tween_property(relit, ^"hearth", 1.0, 1.8).set_trans(Tween.TRANS_BACK)
	up.parallel().tween_property(_spirit, ^"low_warmth", 0.14, 1.8)


# He goes to the window by himself, and waits there for you.
func _after_soup() -> void:
	paying = true
	while _in_a_scene():
		await get_tree().process_frame
	if not is_inside_tree():
		return
	if _cooked >= 0.0:
		Game.crafts.grant(Crafts.COOKING, &"lamp_soup", _cooked, supper.global_position)
	paying = false
	_say(&"we_lit_it")


# Where he waits when he isn't with you. A scene lets go of him when it ends, so
# this is asked for again after each.
func _put_him(at_once: bool = false) -> void:
	if _is(FED):
		if not _is(SEEN):
			_spirit.hold_at(by_the_window, at_once)
	elif _is(SPENT):
		_spirit.hold_at(on_the_hook if _is(FAMISHED) else on_the_table, at_once)
	_spirit.slumped = 0.0
	if _is(SPENT) and not _is(FED):
		_spirit.slumped = DROOPS if _is(FAMISHED) else 1.2
	if not _clinging and not climb.is_climbing() and not adrift.is_under_way():
		player.set_physics_process(true)


func _set_edges() -> void:
	# It opens for what he sees from the window, and you don't go out without him.
	bow_fog.thickness = 0.0 if _is(SEEN) else 1.0
	for edge: FogEdge in hatch_fog:
		edge.thickness = 1.0 if _is(SPENT) and not _is(SEEN) else 0.0
	# There's nobody at the table to set a place for until he's on the hook.
	(supper.get_node(^"Reach") as Interactable3D).enabled = _is(FAMISHED)


# ------------------------------------------------------------- the rest

func _hear() -> void:
	var eye: Camera3D = get_viewport().get_camera_3d()
	var at: Vector3 = ship.to_local(eye.global_position) if eye != null else _here()
	var in_cabin: bool = CABIN.has_point(at)
	var step: float = get_process_delta_time() * 1.6
	sounds.outside = move_toward(sounds.outside, 0.0 if in_cabin or GALLEY.has_point(at) else 1.0, step)
	sounds.cabin = move_toward(sounds.cabin, 1.0 if in_cabin else 0.0, step)
	sounds.stove = relit.hearth
	sounds.captain_murmurs = _is(ABOARD) and not _is(LIT) and not _in_a_scene()
	sounds.door_knocks = _is(ABOARD) and not _is(&"ship_cabin_open")
	sounds.dread = 0.45 if _in_a_scene() else 1.0


# Nobody's words hang over a scene, whoever began it.
func _hush() -> void:
	if _murmur != null:
		_murmur.stop()
	for node: Node in get_tree().get_nodes_in_group(Speaker.GROUP):
		(node as Speaker).hush(true)


# Nobody comforts a friend with a knife in their hand.
func _knife_away(away: bool) -> void:
	var fighter: Duellist = player.get_node_or_null(^"Duellist") as Duellist
	if fighter != null:
		fighter.pan_shown = Duellist.PanShown.PUT_BY if away else Duellist.PanShown.WORN


# Plays section [param section] and waits until it's over.
func _play(section: StringName) -> void:
	var talk: Conversation = Conversation.find(self)
	if talk == null or talk.is_active():
		return
	if talk.play(LINES, player, section):
		await talk.ended


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout
