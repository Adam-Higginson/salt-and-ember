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
## The captain's cabin and the galley with its crawl, in the ship's space.
const CABIN: AABB = AABB(Vector3(-4.3, 6.4, 6.27), Vector3(8.6, 3.0, 5.6))
const GALLEY: AABB = AABB(Vector3(-7.0, 0.0, -1.1), Vector3(14.0, 6.4, 13.5))
const FIREWOOD: StringName = &"firewood"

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
## The gold going down under you as you come up.
@export var last_light: OmniLight3D
@export var locks: Array[Lock] = []
@export var points: Node3D
@export var keeper: LostShipKeeper
## Whether to begin as soon as the scene is ready. Off when the story's flow begins it.
@export var begin_on_start: bool = true
## How far his light holds the fog off, in metres, while he's nearly out and once
## he's well.
@export var low_reach: float = 5.0
@export var well_reach: float = 12.0
## How thick the far fog is once he has pushed it back from the bow (see
## [member GreatLanternRelit.cold_density]).
@export var seen_density: float = 0.012

var running: bool = false

var _spirit: LanternSpirit
var _model: CharacterModel
var _clock: float = 0.0
var _said: Dictionary[StringName, bool] = {}
var _clinging: bool = false
var _window_open: float = 0.0
var _lit_as_far_as: float = -1.0
# How well he was fed, 0 to 1, until there's a moment to say so.
var _cooked: float = -1.0
var _rest_in: float = 22.0
var _murmur: RemarkPlayback = null
var _news: JournalNews
var _tween: Tween


func _ready() -> void:
	_spirit = player.get_node(^"LanternSpirit") as LanternSpirit
	_model = player.get_node(^"Model/Character") as CharacterModel
	relit.can_light = func() -> bool: return _is(FED) and _is(ENOUGH)
	hold.add(_spirit, _his_reach)
	hold.add(by_the_window, func() -> float: return 9.0 * _window_open)
	hold.add(ship.get_node(^"Marks/OverTheBurner") as Node3D,
			func() -> float: return 0.0 if _is(LIT) else 11.0 * _window_open)
	Game.dialogue.flag_changed.connect(_on_flag)
	climb.topped_out.connect(_over_the_rail)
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
		talk.ended.connect(func(_tree: StringName) -> void: _put_him.call_deferred())


# The first sight of all of her comes by lightning: something hangs off the bow.
func _on_cue(cue: StringName, args: PackedStringArray) -> void:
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
	stand()
	if not _is(ABOARD):
		_come_up()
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
	if _is(SEEN):
		relit.cold_density = seen_density
	captain.frost = 0.0 if _is(LIT) else 1.0
	if _is(LIT):
		relit.light_at_once()
	_set_edges()
	if _is(ABOARD):
		_place_by_flags()
		if keeper.bring_back():
			_spirit.snap_to_player()
			_put_him(true)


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
	hud.visible = talking or not _clinging
	_hear()
	if _lit_as_far_as != relit.spread:
		_lit_as_far_as = relit.spread
		captain.light_from(relit.global_position, relit.spread * relit.whole_ship, relit.spread >= 1.0)
	if climb.is_climbing():
		_on_the_ladder()
	var free: bool = player.controls_enabled and not talking
	_news.show_if(free and hud.wants_play_parts())
	if free:
		_notice(delta)


func _unhandled_input(event: InputEvent) -> void:
	if not running or _in_a_scene() or not player.controls_enabled or climb.is_climbing():
		return
	var at_recipes: bool = event is InputEventKey and event.is_action_pressed(&"journal_recipes")
	if (at_recipes or event.is_action_pressed(&"journal")) \
			and _news.read(FirstWatch.island_journal(Game.quests, Game.dialogue), player, at_recipes):
		get_viewport().set_input_as_handled()


func _is(flag: StringName) -> bool:
	return Game.dialogue.is_set(flag)


func _in_a_scene() -> bool:
	var talk: Conversation = Conversation.find(self)
	return talk != null and talk.is_active()


## How far his own light holds the fog: hardly at all as it leans on him near the bow.
func _his_reach() -> float:
	if _is(FED):
		return well_reach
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
	_clinging = true
	_cling(0.0)
	_spirit.hold_at(boat.get_node(^"HisPlace") as Node3D, true)
	last_light.visible = true
	await _wait(1.4)
	fade.fade_in(3.4)
	var sinking: Tween = create_tween().set_parallel()
	sinking.tween_property(last_light, ^"position:y", -9.0, 9.0)
	sinking.tween_property(last_light, ^"light_energy", 0.0, 9.0)
	await _play(&"start")
	last_light.visible = false
	prompt.show_prompt("Take hold of the ladder", true)
	while not Input.is_action_just_pressed(&"interact"):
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
	if _model.belt != null:
		_spirit.hold_at(_model.belt, false)
	else:
		_spirit.let_go()
	player.camera_rig.look_along(-climb.ladder.outward())


func _cling(_delta: float) -> void:
	player.global_transform = clinging_at.global_transform
	_model.shown_clip = &"Cling"
	_model.shown_at = fmod(_clock, maxf(_model.clip_length(&"Cling"), 0.1))


# A gust takes the ladder halfway up, and somewhere above you her bell answers it.
func _on_the_ladder() -> void:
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
	# The camera was out over the water behind you: bring it round to look along her.
	player.camera_rig.look_along(Vector3(0.75, 0.0, 0.65).normalized())
	await _wait(1.6)
	_say(&"aboard")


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
		if at.z < -14.5 and at.y > 3.3:
			_say(&"enormous")
		if at.z < -18.6 and not _is(ENOUGH):
			_play(&"enough")
	if _is(LIT) and not _is(DONE) and CABIN.has_point(at):
		_last_words()
	if _is(FAMISHED) and not _is(FED):
		if at.distance_to(Vector3(0.0, 1.0, 2.0)) < 2.4:
			_say(&"hot_enough")
		_rest_in -= delta
		if _rest_in <= 0.0:
			_rest_in = INF
			_say(&"resting")


func _on_looked(point: InteractionPoint) -> void:
	match point.id:
		&"ship_bell":
			sounds.ring()
			if not _is(KEY):
				Game.dialogue.set_flag(RANG)
			_say(&"bell")
		&"ship_blanket":
			Game.dialogue.set_flag(BLANKET)
			(ship.get_node(^"Model/CaptainBlanket") as Node3D).hide()
			_say(&"blanket")
		&"ship_card":
			Game.dialogue.set_flag(CARD)
			_say(&"card")
		_:
			_say(StringName(String(point.id).trim_prefix("ship_")))


# Says section [param section] of the talk file in bubbles, once.
func _say(section: StringName) -> void:
	var once: bool = section not in [&"go_back", &"locked", &"fog_at_the_hatch", &"nothing_to_burn"]
	if once and _said.has(section):
		return
	if not once and _murmur != null and _murmur.is_playing():
		return
	_said[section] = true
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
	speakers[&"narrator"] = speakers.get(&"lantern")
	_murmur = RemarkPlayback.new()
	_murmur.start(Remark.from_section(tree, section), speakers, Game.dialogue)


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
			sounds.play_at(&"door_knock_2", furnace.global_position, -10.0)
			Game.dialogue.set_flag(LAID))
	furnace.interacted.connect(func(_who: Player3D) -> void:
		if _is(LAID):
			_play(&"furnace")
		else:
			_say(&"nothing_to_burn"))


func _wire_the_lamp() -> void:
	lamp_reach.describe_interact = func(_who: Player3D) -> String:
		return "Stand him up" if _is(SPENT) and not _is(FAMISHED) else ""
	lamp_reach.interacted.connect(func(_who: Player3D) -> void:
		if _is(SPENT) and not _is(FAMISHED):
			_play(&"famished"))


func _on_food_made(food: ItemInstance) -> void:
	match food.item.id:
		&"tomato_soup":
			_say(&"tasting")
		&"spicy_tomato_soup":
			_say(&"smells")


func _on_shared(food: ItemInstance, _warmth: float) -> void:
	if food.item.id == &"spicy_tomato_soup":
		_cooked = Crafts.share_of_stars(food.quality)


# ------------------------------------------------------------- the window

# The fog draws back from him at the glass, and shows what's in the bow.
func _look_out() -> void:
	_open_the_fog(5.0)
	await _play(&"window")
	_set_edges()


func _open_the_fog(seconds: float) -> void:
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, ^"_window_open", 1.0, seconds).set_trans(Tween.TRANS_SINE)
	_tween.parallel().tween_property(relit, ^"cold_density", seen_density, seconds)
	sounds.play(&"fog_lean", -8.0)


func _last_words() -> void:
	sounds.music = false
	await _play(&"who_are_you")
	finished.emit()


# ------------------------------------------------------------- what follows the flags

func _on_flag(flag: StringName, value: int) -> void:
	if not running or value == 0:
		if running and flag == LanternSpirit.LOW_FLAG:
			_spirit.set_down = false
			_spirit.rekindle(1.0)
		return
	match flag:
		&"ship_captain_roused":
			captain.stir()
		LAID:
			log_in_the_grate.show()
		BLANKET_ON:
			blanket_on_him.show()
		FURNACE:
			_catch()
		SPENT:
			_spirit.low_warmth = 0.12
			_put_him()
			sounds.play_at(&"lantern_drop", on_the_table.global_position)
			_set_edges()
		FED:
			_set_edges()
			_after_soup()
		LIT:
			_set_edges()
			create_tween().tween_property(captain, ^"frost", 0.0, 6.0)
		AWAKE:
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
	while _in_a_scene():
		await get_tree().process_frame
	if not is_inside_tree():
		return
	if _cooked >= 0.0:
		Game.crafts.grant(Crafts.COOKING, &"lamp_soup", _cooked, supper.global_position)
	_say(&"we_lit_it")


# Where he waits when he isn't with you. A scene lets go of him when it ends, so
# this is asked for again after each.
func _put_him(at_once: bool = false) -> void:
	if _is(FED):
		if not _is(SEEN):
			_spirit.hold_at(by_the_window, at_once)
	elif _is(SPENT):
		_spirit.hold_at(on_the_hook if _is(FAMISHED) else on_the_table, at_once)
	_spirit.set_down = _is(SPENT) and not _is(FED)
	_spirit.slumped = 1.2 if _is(SPENT) and not _is(FAMISHED) else 0.0


func _set_edges() -> void:
	bow_fog.thickness = 0.0 if _is(FED) else 1.0
	for edge: FogEdge in hatch_fog:
		edge.thickness = 1.0 if _is(SPENT) and not _is(FED) else 0.0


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


# Plays section [param section] and waits until it's over.
func _play(section: StringName) -> void:
	var talk: Conversation = Conversation.find(self)
	if talk == null or talk.is_active():
		return
	if _murmur != null:
		_murmur.stop()
	for node: Node in get_tree().get_nodes_in_group(Speaker.GROUP):
		(node as Speaker).hush()
	if talk.play(LINES, player, section):
		await talk.ended


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout
