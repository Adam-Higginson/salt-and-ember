class_name ShipFindsYou
extends Node3D
## The opening's fourth beat (#231): the ship finds you. After the rescue's
## white you surface in the storm, clinging to your upturned rowboat with the
## lantern in your arms, barely lit. What's left of her name is on the bow. A
## bell tolls in the fog, and a big dark ship slides alongside with nobody
## calling out. Lightning: her name on her stern, SALT AND EMBER, the game's
## title. A rope ladder trails in the water, and you climb it carrying him.
## It ends on her dark deck, where [ShipAwakening] takes over.
##
## It's a stage beside the real ship in scenes/prototype/sea.tscn: the
## [code]Surfacing[/code] set (the boat, you, him, the shots) is put down where
## the ship will heave to, the ship sails up to it and stops, and the
## [code]OnTheShip[/code] things (the ladder) ride on her. Both are hidden
## until [method begin]. The cutscene is data/dialogue/ship_finds_you.dlg;
## each of its sections is one [enum Beat], followed by name
## ([constant SECTIONS]), and it never waits for a button, because the ship is
## coming whatever you do (see [member approach_seconds]).
##
## The opening flow (#232) calls [method begin] after the Grave's rescue
## ([signal IntoTheGrave.finished], its "rescue" beat); to work on it alone,
## set [member start_here] to open the game on it. Its sounds are hooks: the script's
## [code]@sound gasp[/code] and [code]@sound bell[/code], the ship's own bell
## ([member bell]), and the signals below. Without the recordings it's silent.

## Emitted as each beat begins, in order: surface, look, bell, title, ladder,
## aboard.
signal beat_changed(beat: Beat)
## Emitted each time the ship's bell tolls in the fog.
signal bell_tolled
## Emitted once you're on her deck and [ShipAwakening] has begun.
signal finished

## Where it's up to.
enum Beat {
	## Not begun.
	WAITING,
	## White, then you surface, clinging to the upturned boat.
	SURFACE,
	## What's left: half the boat's name, and him in your arms, barely lit.
	LOOK,
	## A bell in the fog, and the dark ship sliding alongside.
	BELL,
	## Lightning shows her carved name on her stern; then the title.
	TITLE,
	## The rope ladder, and the climb.
	LADDER,
	## On her dark deck: the ship comes alive (#249) from here.
	ABOARD,
}

## The cutscene file.
const LINES: StringName = &"ship_finds_you"
## Which section of the cutscene is which beat.
const SECTIONS: Dictionary[StringName, Beat] = {
	&"start": Beat.SURFACE,
	&"what_is_left": Beat.LOOK,
	&"the_bell": Beat.BELL,
	&"her_name": Beat.TITLE,
	&"the_ladder": Beat.LADDER,
}
## The animation the climber holds, a moment at a time, going up the ladder.
const CLIMB_ANIMATION: StringName = &"ClimbUp_1m"
## The carving's setting for how brightly its grooves glow (see
## shaders/carved_name.gdshader).
const EMBER_GLOW: StringName = &"ember_glow"
## What went down with the boat when she capsized: the rower greybox, the
## lantern's pole (he's in your arms now), the gear and the oars.
const LOST_GEAR: PackedStringArray = ["Rower", "BowPole", "Gear", "OarPort", "OarStarboard"]

## Open the game here, on the white after the rescue. (The [Opening] stands
## aside for it.)
@export var start_here: bool = false
## Who climbs aboard: the player, hidden while their stand-in on the stage
## plays the part, and in control on deck afterwards.
@export var player: Player3D
## The ship that finds you.
@export var ship: Ship
## The beat after: the dark deck (#249). Begun when you're aboard.
@export var awakening: ShipAwakening
## The ship's lights, dark from the start.
@export var lights: ShipLights
## The storm: its rain, and its Lightning, which strikes only on cue here.
@export var weather: Weather
## The screen's fade: white to begin with, as the rescue left it.
@export var fade: ScreenFade
## The ship's bell, which tolls as she comes out of the fog.
@export var bell: ShipsBell
## Her carved name on her stern (the old title's nameboard): the lightning
## shows it, and its grooves keep an ember glow for a while after.
@export var name_board: CarvedName

@export_group("The storm")
## How hard it's raining (the weather's intensity, 0 to 1).
@export_range(0.0, 1.0) var storm: float = 0.9
## How hard the wind blows meanwhile ([member WindModel.shared]), and how
## many seconds it takes to get up. It's put back once you're aboard.
@export_range(0.0, 3.0) var wind: float = 2.6
@export var wind_seconds: float = 3.0

@export_group("Her approach")
## How long after it begins the ship comes to a stop alongside, in seconds.
## She's put far enough off to sail in at her own speed and heave to in time;
## the cutscene's waits are written to match (she stops as the lightning
## shows her name).
@export var approach_seconds: float = 29.0
## How many times her bell tolls, and how far apart, in seconds.
@export var tolls: int = 2
@export var toll_seconds: float = 2.6
## Whether she gets under way again once you're aboard.
@export var sail_on_after: bool = true

@export_group("Her name")
## How brightly the grooves of her carved name glow just after the flash,
## and how many seconds that takes to die back to their usual faint ember.
@export var ember_after_flash: float = 0.6
@export var ember_seconds: float = 5.0

@export_group("The climb")
## How far up the ladder you are, 0 to 1: the first [member swim_share] is
## the few strokes from the boat to the ladder's foot, the rest the climb
## to the top edge. The [code]climb_aboard[/code] clip moves it.
@export_range(0.0, 1.0) var climb: float = 0.0:
	set(value):
		climb = clampf(value, 0.0, 1.0)
		if is_node_ready():
			_pose_climber()
@export_range(0.0, 0.9) var swim_share: float = 0.25
## How far out from the ladder you are as you climb, in metres (your front to
## the rungs).
@export var off_the_ladder: float = 0.3
## How far below your hands your feet hang at the bottom of the ladder, in
## metres (you start with your legs in the water).
@export var legs_hanging: float = 1.0
## How many times the climbing animation goes round on the way up.
@export var climb_cycles: float = 9.0

## Where it's up to.
var beat: Beat:
	get:
		return _beat

var _beat: Beat = Beat.WAITING
var _conversation: Conversation = null
# Until the ship heaves to, in seconds (-1 once she has been told).
var _heave_in: float = -1.0
var _tolls_left: int = 0
var _toll_clock: float = 0.0
var _wind_was: float = WindModel.DEFAULT_STRENGTH
var _wind_ease_was: float = 0.0
var _lightning_floor_was: float = -1.0
# Where you cling, in the Afloat frame, before the climb moves you.
var _clinging: Transform3D = Transform3D.IDENTITY
# The carving's own ember glow, while the flash's lingers (-1 when it isn't).
var _ember_was: float = -1.0
var _ember_tween: Tween = null

@onready var _surfacing: Node3D = $Surfacing
@onready var _boat: Rowboat = $Surfacing/Rowboat
@onready var _afloat: Node3D = $Surfacing/Afloat
@onready var _you: Node3D = $Surfacing/Afloat/You
@onready var _you_model: CharacterModel = $Surfacing/Afloat/You/Character
@onready var _grip: Node3D = $Surfacing/Afloat/Grip
@onready var _on_ship: Node3D = $OnTheShip
@onready var _ladder: RopeLadder = $OnTheShip/RopeLadder
@onready var _come_aboard: Marker3D = $OnTheShip/ComeAboard
@onready var _title: TitleDrop = $TitleDrop


func _ready() -> void:
	_clinging = _you.transform
	_you_model.reach_for = _grip
	_pose_climber()
	for part: String in LOST_GEAR:
		var lost: Node3D = _boat.get_node_or_null(part) as Node3D
		if lost != null:
			lost.visible = false
	_put_away()
	_on_ship.visible = false
	# The ladder and where you come aboard ride on the ship, in her own space.
	if ship != null:
		_on_ship.reparent.call_deferred(ship, false)
	_listen.call_deferred()
	if start_here:
		# The rescue ended on white: so does this begin, from the first frame.
		if fade != null:
			fade.cover_white_now()
		begin.call_deferred()


func _physics_process(delta: float) -> void:
	if _beat == Beat.WAITING or _beat == Beat.ABOARD:
		return
	_follow_the_boat()
	_track_section()
	if _heave_in >= 0.0:
		_heave_in -= delta
		if _heave_in < 0.0 and ship != null:
			ship.heave_to()
	if _tolls_left > 0:
		_toll_clock -= delta
		if _toll_clock <= 0.0:
			_toll()


## Begins: white, then you surface beside where the ship will heave to, and
## the cutscene plays through to the climb. Does nothing if it has begun.
## Returns whether it began.
func begin() -> bool:
	if _beat != Beat.WAITING:
		return false
	_listen()
	_place_the_stage()
	_raise_the_storm()
	if lights != null:
		lights.go_dark()
	_ready_the_player()
	_surfacing.visible = true
	_surfacing.process_mode = Node.PROCESS_MODE_INHERIT
	_on_ship.visible = true
	_boat.capsize_roll = PI
	_you.transform = _clinging
	climb = 0.0
	_follow_the_boat()
	if fade != null and not fade.is_covering():
		fade.cover_white_now()
	_set_beat(Beat.SURFACE)
	if _conversation == null or not _conversation.play(LINES, player):
		push_warning("ShipFindsYou: couldn't play '%s'" % LINES)
		_finish()
	return true


## Whether the title's been dropped over her stern.
func title_was_dropped() -> bool:
	return _title.has_dropped


## Where the ladder comes aboard, in the world: where you stand on deck after
## the climb.
func come_aboard_point() -> Vector3:
	return _come_aboard.global_position


## How brightly the grooves of her carved name glow now (see
## [member ember_after_flash]), or -1 without a name board.
func name_glow() -> float:
	var material: ShaderMaterial = _name_material()
	if material == null:
		return -1.0
	var value: Variant = material.get_shader_parameter(EMBER_GLOW)
	# A setting the material leaves alone is the shader's own default.
	if value == null and material.shader != null:
		value = RenderingServer.shader_get_parameter_default(material.shader.get_rid(), EMBER_GLOW)
	if value == null:
		return 0.0
	var glow: float = value
	return glow


func _listen() -> void:
	if _conversation != null:
		return
	_conversation = Conversation.find(self)
	if _conversation == null:
		return
	_conversation.cue.connect(func(_cue: StringName, _args: PackedStringArray) -> void:
		_track_section())
	_conversation.ended.connect(_on_talk_ended)


# The stage goes where she'll come to a stop: far enough along her route to
# sail in at her own speed, then heave to in her usual time.
func _place_the_stage() -> void:
	if ship == null:
		return
	var coming: float = 0.0
	_heave_in = -1.0
	if ship.is_sailing and not ship.is_heaving_to:
		var cruise: float = maxf(approach_seconds - ship.ease_seconds, 0.0)
		coming = ship.speed * cruise + ship.stopping_distance()
		_heave_in = cruise
	_surfacing.global_transform = ship.transform_along(ship.distance_along + coming)
	_surfacing.reset_physics_interpolation()


func _raise_the_storm() -> void:
	if weather != null:
		weather.intensity = storm
		# The lightning strikes when the script says, so the flash that
		# shows her name is the first.
		var lightning: Lightning = weather.get_node_or_null("Lightning") as Lightning
		if lightning != null:
			_lightning_floor_was = lightning.min_intensity
			lightning.min_intensity = 2.0
	_wind_was = WindModel.shared.target_strength
	_wind_ease_was = WindModel.shared.ease_seconds
	WindModel.shared.set_target(wind, wind_seconds)


func _calm_the_storm() -> void:
	if weather != null and _lightning_floor_was >= 0.0:
		var lightning: Lightning = weather.get_node_or_null("Lightning") as Lightning
		if lightning != null:
			lightning.min_intensity = _lightning_floor_was
	_lightning_floor_was = -1.0
	WindModel.shared.set_target(_wind_was, _wind_ease_was)


# You're played by your stand-in on the stage. The real you waits, hidden, on
# deck where you'll come aboard, and the lantern is weak, held in your arms.
func _ready_the_player() -> void:
	Game.dialogue.set_flag(LanternSpirit.LOW_FLAG)
	if player == null:
		return
	player.controls_enabled = false
	player.global_position = _come_aboard.global_position
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	var spirit: LanternSpirit = _spirit()
	if spirit != null:
		var warmth: float = awakening.starting_warmth if awakening != null else 0.5
		spirit.leave_home()
		spirit.low_warmth = warmth
		spirit.warmth = warmth


# You and what you see by bob with the boat, without its tilt; until you
# start the climb, when the ladder has you.
func _follow_the_boat() -> void:
	# Both are on the stage, so its frame will do: the boat's heading is a
	# turn about the stage's up. Afloat is at the water's surface, where the
	# boat floats from.
	_afloat.position = _boat.position - Vector3.UP * _boat.float_height
	_afloat.rotation = Vector3(0.0, _boat.heading, 0.0)
	if climb > 0.0:
		_pose_climber()


# Puts you where [member climb] says: swimming from the boat to the ladder's
# foot, then on the ladder, facing the hull.
func _pose_climber() -> void:
	if climb <= 0.0:
		_you.transform = _clinging
		_you_model.afloat = 1.0
		_you_model.reach = 1.0
		_you_model.hand_grip = 1.0
		_you_model.set_process(true)
		return
	_you_model.afloat = 0.0
	_you_model.reach = 0.0
	var outward: Vector3 = _ladder.outward()
	var foot: Vector3 = _ladder.climb_point(0.0) + outward * off_the_ladder \
			- Vector3.UP * legs_hanging
	var at: Vector3
	var up: float = 0.0
	if climb < swim_share:
		var start: Vector3 = _afloat.to_global(_clinging.origin)
		var share: float = smoothstep(0.0, 1.0, climb / swim_share)
		at = start.lerp(foot, share)
	else:
		up = (climb - swim_share) / (1.0 - swim_share)
		at = _ladder.climb_point(up) + outward * off_the_ladder \
				- Vector3.UP * legs_hanging * (1.0 - up)
	var facing: Vector3 = Vector3(-outward.x, 0.0, -outward.z)
	_you.global_transform = Transform3D(Basis.looking_at(facing, Vector3.UP), at)
	_you.reset_physics_interpolation()
	if up > 0.0:
		var length: float = _you_model.clip_length(CLIMB_ANIMATION)
		if length > 0.0:
			_you_model.hold(CLIMB_ANIMATION, fposmod(up * climb_cycles, 1.0) * length)


# Follows the cutscene's sections: each is a beat.
func _track_section() -> void:
	if _conversation == null or not _conversation.is_active() \
			or _conversation.talking != LINES:
		return
	var section: StringName = _conversation.section()
	if SECTIONS.has(section):
		_set_beat(SECTIONS[section])


# Moves on to [param next], only ever forwards.
func _set_beat(next: Beat) -> void:
	if next <= _beat:
		return
	_beat = next
	if next == Beat.BELL:
		_tolls_left = tolls
		_toll_clock = 0.0
	elif next == Beat.TITLE:
		_kindle_the_name()
	beat_changed.emit(next)


# The lightning shows her name: its grooves flare with ember, then die back
# slowly to their usual glow. Not while the cutscene's being skipped.
func _kindle_the_name() -> void:
	var material: ShaderMaterial = _name_material()
	if material == null or (_conversation != null and _conversation.is_skipping()):
		return
	if _ember_was < 0.0:
		_ember_was = name_glow()
	material.set_shader_parameter(EMBER_GLOW, ember_after_flash)
	_ember_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	var glow_at: Callable = func(glow: float) -> void:
		material.set_shader_parameter(EMBER_GLOW, glow)
	_ember_tween.tween_method(glow_at, ember_after_flash, _ember_was, ember_seconds) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)


# Back to the carving's own glow, at once.
func _settle_the_name() -> void:
	if _ember_tween != null:
		_ember_tween.kill()
		_ember_tween = null
	var material: ShaderMaterial = _name_material()
	if material != null and _ember_was >= 0.0:
		material.set_shader_parameter(EMBER_GLOW, _ember_was)
	_ember_was = -1.0


func _name_material() -> ShaderMaterial:
	return name_board.material_override as ShaderMaterial if name_board != null else null


# Her bell, out in the fog. Not while the cutscene's being skipped.
func _toll() -> void:
	_tolls_left -= 1
	_toll_clock = toll_seconds
	if _conversation != null and _conversation.is_skipping():
		return
	if bell != null:
		bell.ring()
	bell_tolled.emit()


func _on_talk_ended(tree_id: StringName) -> void:
	if tree_id != LINES or _beat == Beat.WAITING or _beat == Beat.ABOARD:
		return
	# After every cue handler has tidied up after the cutscene.
	_finish.call_deferred()


# You're aboard: the stage goes, the storm's wind drops back, and the dark
# deck is yours.
func _finish() -> void:
	if _beat == Beat.ABOARD:
		return
	_set_beat(Beat.ABOARD)
	_heave_in = -1.0
	_tolls_left = 0
	_put_away()
	_calm_the_storm()
	_settle_the_name()
	var spirit: LanternSpirit = _spirit()
	if spirit != null:
		spirit.let_go()
	if awakening != null:
		if ship != null:
			awakening.arrival_spot = ship.to_local(_come_aboard.global_position)
		awakening.begin()
	elif player != null:
		player.controls_enabled = true
	if sail_on_after and ship != null:
		ship.get_under_way()
	finished.emit()


func _put_away() -> void:
	_surfacing.visible = false
	# Nothing on the stage runs while it's away: the boat, you, the clips.
	_surfacing.process_mode = Node.PROCESS_MODE_DISABLED


func _spirit() -> LanternSpirit:
	if player == null:
		return null
	return player.get_node_or_null("LanternSpirit") as LanternSpirit
