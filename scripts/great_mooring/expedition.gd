extends Node3D
## The Great Mooring, all of it: every space stands where the map puts it and is
## always there, so walking from one to the next never loads or moves the player.
## A trial of its own. It leaves the campaign and its save slots alone.

const FirstWatch = preload("res://scripts/intro/first_watch.gd")
const Notes = preload("res://scripts/reading/voyage_notes.gd")
const SENT_AWAY: StringName = &"home_gullet_gone"
const PAGE_READ: String = "gullet_page_read"
const Space = preload("res://scripts/great_mooring/spaces/space.gd")
const Falls = preload("res://scripts/great_mooring/spaces/falls.gd")
const Mill = preload("res://scripts/great_mooring/spaces/mill.gd")
const Sluices = preload("res://scripts/great_mooring/spaces/sluices.gd")
const Crossing = preload("res://scripts/great_mooring/spaces/crossing.gd")
const Nest = preload("res://scripts/great_mooring/roots/guardians_nest.gd")
const Vault = preload("res://scripts/great_mooring/roots/stone_vault.gd")
const Swallow = preload("res://scripts/great_mooring/roots/swallow.gd")
const Chamber = preload("res://scripts/great_mooring/roots/chain_chamber.gd")
const Hoist = preload("res://scripts/great_mooring/spaces/hoist.gd")
const ClemLamp = preload("res://scripts/great_mooring/clem_lamp.gd")
const Door = preload("res://scripts/great_mooring/lift_door.gd")
const GroundContact = preload("res://scripts/player/ground_contact.gd")
const Tones = preload("res://scripts/great_mooring/tones.gd")
const Map = preload("res://scripts/great_mooring/map_data.gd")
const Companion = preload("res://scripts/night/clem_follows.gd")
const Encounters = preload("res://scripts/great_mooring/small_encounters.gd")
const Stores = preload("res://scripts/great_mooring/stores.gd")
const CHAMBER: PackedScene = preload(
		"res://scenes/prototype/great_mooring/rooms/13_chain_chamber.tscn")
const CHECKPOINT: String = "user://mooring_trial_v2.cfg"
const TITLE: String = "The Great Mooring"
## The rooms on the map that make up each space.
const PARTS: Dictionary[String, Array] = {
	"falls": ["mouth", "falls", "way_in"],
	"mill": ["porch", "hall", "well", "to_sluices"],
	"sluices": ["sluices"],
	"crossing": ["to_crossing", "crossing", "pier_way", "culvert"],
	"nest": ["stair", "nest", "root_way"],
	"vault": ["vault"],
	"gullet": ["swallow", "shaft", "gullet"],
	"chamber": ["chamber"],
}
## What can be seen from each.
const SEEN: Dictionary[String, Array] = {
	"falls": ["falls", "mill"],
	"mill": ["falls", "mill", "sluices", "crossing", "nest"],
	"sluices": ["mill", "sluices"],
	"crossing": ["mill", "crossing"],
	"nest": ["mill", "nest", "vault", "gullet", "chamber"],
	"vault": ["nest", "vault"],
	"gullet": ["nest", "gullet"],
	"chamber": ["nest", "chamber"],
}
## Falling below this in each brings you back to where you last stood.
const DEPTHS: Dictionary[String, float] = {
	"falls": 3.0, "mill": -4.0, "sluices": 3.0, "crossing": -6.0, "nest": -9.75, "vault": -9.75, "chamber": -10.3,
	"gullet": -52.6,
}
## Where the stone underfoot is wet.
const WET: Array[String] = ["Falls", "Sluices", "Crossing"]
## How near Clem the lens can come before they are left out of the picture, in metres.
const TOO_CLOSE: float = 0.85
## The same for the lantern, which floats: any nearer and it fills the picture.
const DAZZLES: float = 1.35
## From here in it draws itself in, so that it never takes over the picture.
const SHY: float = 4.0
## How far to one side of the player's way Clem steps, in metres: clear of the camera behind too.
const ROOM: float = 1.0
const DEEP: Array[String] = ["nest", "vault", "gullet", "chamber"]
## How far into a space you must be before it takes over from the last one.
const OVER: float = 0.5
const WADE: float = 0.75
const BLENDED: Array[StringName] = [
	&"background_color", &"ambient_light_color", &"ambient_light_energy", &"tonemap_exposure",
	&"ssao_radius", &"ssao_intensity", &"glow_intensity", &"fog_light_color", &"fog_light_energy",
	&"fog_density", &"volumetric_fog_density", &"volumetric_fog_albedo",
]

## The colour of the shade in each space, and as its alpha how much light is in it. It gets
## darker and bluer on the way down, so that what is lit stands out.
const SHADE: Dictionary[String, Color] = {
	"falls": Color(0.40, 0.52, 0.76, 0.24), "mill": Color(0.38, 0.42, 0.72, 0.17),
	"sluices": Color(0.30, 0.44, 0.66, 0.18), "crossing": Color(0.26, 0.36, 0.70, 0.16),
	"nest": Color(0.32, 0.46, 0.72, 0.30), "chamber": Color(0.42, 0.53, 0.70, 0.40),
	"vault": Color(0.36, 0.42, 0.68, 0.24), "gullet": Color(0.32, 0.46, 0.72, 0.30),
}
## The colour of the mist in each, and as its alpha how thick it hangs.
const MIST: Dictionary[String, Color] = {
	"falls": Color(0.24, 0.34, 0.46, 0.007), "mill": Color(0.20, 0.21, 0.36, 0.006),
	"sluices": Color(0.14, 0.26, 0.36, 0.008), "crossing": Color(0.10, 0.17, 0.38, 0.0035),
	"nest": Color(0.07, 0.14, 0.26, 0.003), "chamber": Color(0.09, 0.15, 0.24, 0.0022),
	"vault": Color(0.10, 0.13, 0.24, 0.003), "gullet": Color(0.07, 0.14, 0.26, 0.003),
}
## The shade once the chain is awake.
const EVENING: Color = Color(0.44, 0.46, 0.76, 0.22)

## Turn off to start from the waterfall and replace the trial checkpoint.
@export var resume_trial: bool = true
## Untick to have the twins lift the first door with the earlier of the two animations.
@export var new_door_lift: bool = true
## What a quick load does. A test puts something gentler here.
var start_again: Callable = func() -> void: get_tree().reload_current_scene()
## Start in this space for testing, with what comes before it done. Leaves the
## player's checkpoint alone.
@export_enum("saved", "falls", "mill", "sluices", "crossing", "keeper", "well", "vault", "nest", "swallow", "gullet", "chamber", "end",
		"bristlebacks", "wickwings", "guttergob")
var preview: String = "saved"
@export var hall_air: Environment
@export var deep_air: Environment
## The air of the cistern under it all, which the trial of the fight uses too.
@export var gullet_air: Environment
@export var chest_cues: ChestCues

var current: Space
var space: String = "falls"
var spaces: Dictionary[String, Space] = {}
var flags: Dictionary[String, bool] = {}
var checkpoint_path: String = CHECKPOINT
var finished: bool = false
var hoist: Hoist
var _clem_lamp: ClemLamp
var door: Door
var _blend: float = 0.0
# The same again, from the air of the caves to the cistern's.
var _under: float = 0.0
var _shade: Color = SHADE["falls"]
var _mist: Color = MIST["falls"]
var _action: Label
var _title: Label
var _title_time: float = 4.0
var _wet: bool = false
var _tones: Tones
var _reloading: bool = false
## A quick load is starting the scene again, so it goes on from the checkpoint whatever
## [member resume_trial] says about a first start.
static var goes_on: bool = false
# The campaign's own answers to what this trial sets, put back on leaving.
var _before: Dictionary = {}
var _spirit_hidden: bool = false
var _encounters: Encounters
var _news: JournalNews
var _stores: Stores

@onready var _player: Player3D = $Player
@onready var _clem: Crewmate = $Clem
@onready var _companion: Companion = $Companion
@onready var _spirit: LanternSpirit = _player.get_node_or_null(^"LanternSpirit") as LanternSpirit
@onready var _launcher: Grapple = $Grapple
@onready var _return: SafeReturn = $SafeReturn
@onready var _air: WorldEnvironment = $Air
@onready var _finish: PaintedLook = $PaintedLook
@onready var _near_end: Vector2 = Vector2(_finish.far_start, _finish.far_end)


func _enter_tree() -> void:
	_before = Game.dialogue.to_dict()


func _exit_tree() -> void:
	if Game.dialogue.flag_changed.is_connected(_on_story):
		Game.dialogue.flag_changed.disconnect(_on_story)
	Game.dialogue.restore(_before)


func _ready() -> void:
	Door.Pose.plays_new = new_door_lift
	# After the camera has had its say about who is in its way. See _process.
	process_priority = 100
	chest_cues.player = _player
	# The lantern's small talk is about the island and the ship.
	$Story/Chatter.process_mode = Node.PROCESS_MODE_DISABLED
	_air.environment = hall_air.duplicate() as Environment
	var hud: CanvasLayer = CanvasLayer.new()
	add_child(hud)
	_title = _caption(hud, 12, 17)
	_title.text = TITLE
	_action = _caption(hud, 196, 14)
	_player.camera_rig.look_up = 35.0
	_player.camera_rig.cuts_aside = true
	_companion.setup(_player, _clem)
	_ground_shadow(_player)
	_ground_shadow(_clem)
	_stores = (load(Stores.SCENE) as PackedScene).instantiate() as Stores
	_stores.hero = _player
	add_child(_stores)
	_load()
	_stores.disturbed.connect(_save)
	for flag: StringName in [Crossing.OWNED, Crossing.CHEST_FLAG]:
		_tell_story(flag, done("launcher"))
	_take_the_journal()
	if done("launcher"):
		_player.give_missing_tools()
		_draw_launcher()
	_build()
	_start()
	_encounters = Encounters.new()
	_encounters.hero = _player
	_encounters.grounded.connect(_ground_shadow)
	_encounters.mill = spaces["mill"]
	_encounters.sluices = spaces["sluices"]
	_encounters.vault = spaces["vault"]
	_encounters.flags = flags
	_encounters.practice = preview
	_encounters.recorded.connect(_save)
	add_child(_encounters)
	_save()
	_launcher.bit.connect((spaces["nest"] as Nest).hooked)
	(spaces["falls"] as Falls).left_for_home.connect(finish)
	_gullet_space().gullet.beaten.connect(func(_quality: float) -> void: (spaces["nest"] as Nest).lift_grille())
	_gullet_space().gullet.beaten.connect(func(_quality: float) -> void: _tell_story(SENT_AWAY, true))


func done(key: String) -> bool:
	return flags.get(key, false)


func _load() -> void:
	if preview != "saved":
		checkpoint_path = ""
		if preview in Encounters.PRACTICE:
			space = "mill"
			flags[Door.DISTURBED] = true
			flags["launcher"] = true
			return
		var order: Array[String] = ["falls", "mill", "sluices", "crossing", "keeper", "well", "vault",
				"nest", "swallow", "gullet", "chamber", "end"]
		var steps: Dictionary[String, Array] = {
			"mill": [Door.DISTURBED], "crossing": ["sluices"], "keeper": ["parted"],
			"well": [Crossing.BEATEN, "launcher", "culvert"],
			"vault": ["freed", "met", "loft", "stair"], "nest": ["vault"], "swallow": ["sluice0", "sluice1", "teeth"],
			"gullet": ["gullet_met"], "chamber": ["nest"],
			"end": ["clem_back", "chain"]}
		for i: int in order.find(preview) + 1:
			for key: String in steps.get(order[i], []):
				flags[key] = true
		space = {"keeper": "crossing", "well": "mill", "end": "chamber", "swallow": "gullet"}.get(preview, preview)
		return
	var starts_afresh: bool = not resume_trial and not goes_on
	goes_on = false
	if starts_afresh or checkpoint_path.is_empty():
		return
	var save: ConfigFile = ConfigFile.new()
	if save.load(checkpoint_path) != OK:
		return
	space = save.get_value("trial", "space", "falls")
	if space not in PARTS:
		space = "falls"
	for key: String in save.get_value("trial", "solved", []):
		flags[key] = true
	# Before there was anything under it, the teeth were all there was to the nest.
	if flags.has("nest"):
		flags["teeth"] = true
	var stores: Dictionary = save.get_value("trial", "stores", {})
	_stores.restore(stores)


func _build() -> void:
	var half_turn: Basis = Basis(Vector3.UP, PI)
	_add("falls", Falls.new(), Transform3D.IDENTITY)
	_add("mill", Mill.new(), Transform3D(half_turn, Vector3(-4, 6, 83)))
	_add("sluices", Sluices.new(), Space.spot("sluices"))
	_add("crossing", Crossing.new(), Transform3D.IDENTITY)
	_add("nest", Nest.new(), Transform3D(Basis(Vector3.UP, PI / 2), Vector3(-4, -9, 110.5)))
	_add("vault", Vault.new(), Transform3D(Basis.IDENTITY, Vector3(20.7, -9, 102)))
	(spaces["vault"] as Vault).nest = spaces["nest"] as Nest
	_add("gullet", Swallow.new(), Transform3D(Basis.IDENTITY, Vector3(-21.5, -50, 77)))
	_add("chamber", CHAMBER.instantiate() as Space, Transform3D(Basis.IDENTITY, Vector3(-33, -9, 86)))
	hoist = Hoist.new()
	_prepare(hoist, "Hoist", Transform3D.IDENTITY)
	(spaces["mill"] as Mill).hoist = hoist
	(spaces["chamber"] as Chamber).hoist = hoist
	_clem_lamp = ClemLamp.new()
	_clem_lamp.name = "BeltLamp"
	_clem.add_child(_clem_lamp)
	_clem_lamp.hang_on(_clem, hoist)
	_tones = Tones.new()
	add_child(_tones)
	for step: Node in _player.find_children("*", "AudioStreamPlayer", true, false):
		if step.get_parent() is GroundContact:
			(step as AudioStreamPlayer).bus = Tones.CAVERN
	door = Door.new()
	door.name = "LiftDoor"
	door.position = Vector3(-4, 6, 54)
	add_child(door)
	for one: Space in _all():
		one.restore()


func _add(key: String, one: Space, at: Transform3D) -> void:
	spaces[key] = one
	_prepare(one, key.to_pascal_case(), at)


func _prepare(one: Space, title: String, at: Transform3D) -> void:
	one.name = title
	one.transform = at
	one.player = _player
	one.clem = _clem
	one.companion = _companion
	one.launcher = _launcher
	one.flags = flags
	one.recorded.connect(_save)
	one.set_meta(&"step_surface", "wet_rock" if title in WET else "stone")
	add_child(one)
	one.add_child(one.look)


func _all() -> Array[Space]:
	var every: Array[Space] = []
	every.assign(spaces.values())
	every.append(hoist)
	return every


## Where a save puts you: the way into the space you were in, or as near to it as
## the story still lets you be.
func _start() -> void:
	var at: Vector3 = Vector3(-12, 10.4, 34.5)
	var toward: Vector3 = Vector3(-12, 10.4, 41)
	if done("stair") and space == "mill":
		space = "nest"
	if done("clem_back") or done("chain"):
		space = "chamber"
		at = Vector3(-26.4, -9, 91.5)
		toward = Vector3(-33, -9, 84)
	elif space == "chamber":
		at = Vector3(-21.6, -9, 101.7)
		toward = Vector3(-33, -9, 96)
	elif space == "gullet":
		var swallow: Swallow = spaces["gullet"] as Swallow
		if swallow.is_met():
			swallow.wait_below()
			at = swallow.to_global(Swallow.FOOT)
			toward = swallow.to_global(Vector3.ZERO)
		else:
			at = Vector3(-15.5, -9, 113.0)
			toward = Vector3(-21.5, -9, 114.5)
	elif done("nest"):
		space = "nest"
		at = Vector3(-2.6, -9, 110.5)
		toward = Vector3(-8, -9, 110.5)
	elif space == "vault":
		at = Vector3(14.9, -9, 105.7)
		toward = Vector3(20.7, -9, 101)
		# Somebody who stopped in here has seen it.
		(spaces["vault"] as Vault).has_looked = preview == "saved"
	elif space == "nest" and not done("vault"):
		# This side of the bars, with the one way on in front of them.
		at = Vector3(11.0, -9, 105.5)
		toward = Vector3(17, -9, 105.2)
	elif space == "nest":
		at = Vector3(8.3, -9, 106)
		toward = Vector3(-4, -9, 110.5)
	elif done("met") and not done("loft"):
		# Up on the walkway, with Clem by the plate.
		space = "mill"
		at = spaces["mill"].to_global(Mill.on_walk(Mill.BESIDE + 0.25))
		toward = spaces["mill"].to_global(Mill.on_walk(Mill.PLATE_WAY))
	elif done("loft"):
		space = "mill"
		at = spaces["mill"].to_global(Mill.on_walk(Mill.STAIR_WAY, 14.6) + Vector3.UP * Mill.LOW)
		toward = spaces["mill"].to_global(Mill.on_walk(Mill.STAIR_WAY, 17) + Vector3.UP * Mill.LOW)
	elif done("culvert"):
		space = "mill"
		at = Vector3(13.6, -1, 84)
		toward = Vector3(-4, -1, 83)
	elif done("parted"):
		space = "crossing"
		at = Vector3(32.4, -2.6, 86.5) if done(Crossing.BEATEN) or done("launcher") else Crossing.FACING_HIM
		toward = Vector3(33.6, -2.6, 90.4)
	elif space == "crossing":
		at = Vector3(20.3, 6, 88.9)
		toward = Vector3(29, 6, 88.9)
	elif space == "sluices":
		at = Vector3(-24.6, 6, 62.4)
		toward = Vector3(-28.4, 6, 58.6)
	elif space == "mill":
		at = Vector3(-4, 6, 57.6)
		toward = Vector3(-4, 6, 83)
	if preview in Encounters.PRACTICE:
		at = spaces["mill"].to_global(Mill.on_walk(0.18))
		toward = spaces["mill"].to_global(Mill.on_walk(0.5))
		_player.toolbar.select_knife()
	_player.global_position = at + Vector3.UP * 0.05
	_player.reset_motion()
	_player.face_towards(toward)
	_player.camera_rig.look_along(Falls.FIRST_LOOK if space == "falls" else toward - at)
	if preview in Encounters.PRACTICE:
		_player.camera_rig.pitch = deg_to_rad(-31.0)
	_player.reset_physics_interpolation()
	# It noted where the scene stands the player, which is the waterfall. A rescue mustn't
	# go all the way back there.
	_return.set(&"_footings", PackedVector3Array([at]))
	current = spaces[space]
	var together: bool = not done("parted") or done("clem_back")
	if together:
		_companion.join()
		var ahead: Vector3 = (toward - at).normalized()
		_clem.global_position = at + ahead.cross(Vector3.UP) * 1.0
		_clem.reset_physics_interpolation()
		_clem.face_towards(toward)
	if preview == "saved":
		spaces["chamber"].set(&"has_looked", space == "chamber")
	_blend = 1.0 if space in DEEP else 0.0
	_shade = _shade_here()
	_mist = MIST[space]
	_show_near()
	_tint()
	current.arrived()


func _process(_delta: float) -> void:
	_news.show_if(_player.controls_enabled and ($Hud3D as Hud3D).wants_play_parts(), _player)
	_clear_the_lens()
	# The camera fades whoever it comes too close to, or who gets in its way. Halfway there a face
	# is a ghost's, so down here Clem is gone only when the lens is all but touching them, lantern
	# and all, and never while they are in plain view.
	var body: Node3D = _clem.get_node_or_null(^"Model") as Node3D
	if body == null:
		return
	var skin: Array[Node] = body.find_children("*", "GeometryInstance3D", true, false)
	var lens: Camera3D = get_viewport().get_camera_3d()
	if skin.is_empty() or lens == null:
		return
	var eye: Vector3 = lens.global_position
	var beside: Vector3 = body.global_position
	beside.y = clampf(eye.y, beside.y + 0.2, beside.y + 1.2)
	body.visible = eye.distance_to(beside) > (TOO_CLOSE if body.visible else TOO_CLOSE + 0.15)
	_clem_lamp.show_case(body.visible)
	for one: Node in skin:
		(one as GeometryInstance3D).transparency = 0.0


# The lantern is left out while the lens is right behind it. Its light stays.
func _clear_the_lens() -> void:
	var lens: Camera3D = get_viewport().get_camera_3d()
	if lens == null or _spirit == null:
		return
	var face: Node3D = _spirit.get_node_or_null(^"Body") as Node3D
	if face == null:
		return
	var off: float = lens.global_position.distance_to(face.global_position)
	face.scale = Vector3.ONE * lerpf(0.5, 1.0, smoothstep(DAZZLES, SHY, off))
	var hides: bool = off < DAZZLES + (0.25 if _spirit_hidden else 0.0)
	if hides != _spirit_hidden:
		_spirit_hidden = hides
		for one: Node in face.find_children("*", "GeometryInstance3D", true, false):
			var part: GeometryInstance3D = one as GeometryInstance3D
			if hides:
				part.set_meta(&"shown_on", part.layers)
				part.layers = 0
			elif part.has_meta(&"shown_on"):
				var shown_on: int = part.get_meta(&"shown_on")
				part.layers = shown_on


# Before the pause screen hears of it, or it offers the voyage's own quick save instead.
func _input(event: InputEvent) -> void:
	if event.is_action_pressed(&"quick_load") and not checkpoint_path.is_empty() and not _reloading \
			and not finished:
		get_viewport().set_input_as_handled()
		_reloading = true
		goes_on = true
		start_again.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if finished or not _player.controls_enabled or _gullet_space().is_fighting() or ViewButton.is_raw(event):
		return
	var at_recipes: bool = event is InputEventKey and event.is_action_pressed(&"journal_recipes")
	if (at_recipes or event.is_action_pressed(&"journal")) \
			and _news.read(FirstWatch.island_journal(Game.quests, Game.dialogue), _player, at_recipes):
		get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	if finished or _reloading:
		return
	_find_space()
	_encounters.step(space)
	for one: Space in _all():
		one.run(delta)
	current.advance(delta)
	var falls: Falls = spaces["falls"] as Falls
	if falls.is_guarded():
		if current == falls:
			falls.try_shutter()
	elif not falls.is_barred():
		door.offer(current)
	hoist.offer(current)
	_clem_lamp.burn(delta, _is_clem_away())
	if current.follow and not _is_clem_away() and not hoist.is_moving() and not hoist.is_boarding():
		_companion.step(delta, falls.is_fighting())
		if not falls.is_fighting():
			_make_room(delta)
	_action.visible = not current.prompt.is_empty() and _player.controls_enabled
	if _action.visible:
		_action.text = "%s   %s" % [InputGlyphs.name_of(&"interact"), current.prompt]
	_title_time -= delta
	_title.modulate.a = clampf(_title_time, 0, 1)
	_return.bottom = DEPTHS[space]
	_splash()
	var deep: float = 1.0 if space in DEEP and _player.global_position.y < 0.0 else 0.0
	if space == "mill" and _player.global_position.y < 3.0:
		# Down in the well, half way to the air of the caves.
		deep = 0.5
	for one: Space in _all():
		if one.holds_breath > 0.0:
			_tones.dip(one.holds_breath)
			one.holds_breath = 0.0
	_tones.breathe(delta, clampf(inverse_lerp(5.5, -9.0, _player.global_position.y), 0.0, 1.0),
			(spaces["chamber"] as Chamber).is_hushed() or _gullet_space().is_hushed(), space, done("chain"))
	var shade: Color = _shade_here()
	var under: float = _gullet_space().depth() if space == "gullet" else 0.0
	if not is_equal_approx(_under, under) or not is_equal_approx(_blend, deep) or not _shade.is_equal_approx(shade) \
			or not _mist.is_equal_approx(MIST[space]):
		_blend = move_toward(_blend, deep, delta / 1.6)
		_under = move_toward(_under, under, delta / 1.6)
		var share: float = 1.0 - exp(-delta * 2.2)
		_shade = _shade.lerp(shade, share)
		_mist = _mist.lerp(MIST[space], share)
		_tint()
	_show_near()


# Nothing keeps the twins apart, so that Clem can never block the way. Clem steps aside
# instead of being walked through, and out of the way of the camera that comes after.
func _make_room(delta: float) -> void:
	var pace: Vector3 = _player.velocity.slide(Vector3.UP)
	if absf(_clem.global_position.y - _player.global_position.y) > 0.6 or pace.length() < 0.5:
		return
	if _step_aside(_player.global_position, pace.normalized(), 1.9, delta):
		return
	var lens: Camera3D = get_viewport().get_camera_3d()
	if lens:
		_step_aside(lens.global_position, (-lens.global_basis.z).slide(Vector3.UP).normalized(),
				2.4, delta)


# Moves Clem off the line from [param from] along [param way], if they are on it and there
# is floor beside it. Returns whether they are.
func _step_aside(from: Vector3, way: Vector3, reach: float, delta: float) -> bool:
	var off: Vector3 = (_clem.global_position - from).slide(Vector3.UP)
	var side: Vector3 = way.cross(Vector3.UP)
	var across: float = off.dot(side)
	var ahead: float = off.dot(way)
	if ahead < -0.3 or ahead > reach or absf(across) > ROOM:
		return false
	var step_by: Vector3 = side * (signf(across) if across != 0.0 else 1.0) \
			* minf(ROOM - absf(across), 3.4 * delta)
	var to: Vector3 = _clem.global_position + step_by
	var over: Vector3 = to + step_by.normalized() * 0.25
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			over + Vector3.UP * 0.5, over + Vector3.DOWN * 0.4)
	ray.exclude = [_player.get_rid(), _clem.get_rid()]
	if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty() \
			and not _clem.test_move(_clem.global_transform.translated(Vector3.UP * 0.15), step_by):
		_clem.global_position = to
	return true


# Across the bridge, or up on the walkway while the player is below: wherever the player
# wanders meanwhile, Clem stays where the story has them.
func _is_clem_away() -> bool:
	if done("clem_back"):
		return false
	return done("parted") or (spaces["crossing"] as Crossing).is_clem_across()


# The space on the map the player has properly walked into. Standing in a doorway
# changes nothing, so stopping or turning back there can't flip the save.
func _find_space() -> void:
	var at: Vector3 = _player.global_position
	if _is_in(space, at, -OVER):
		return
	for key: String in PARTS:
		if key != space and _is_in(key, at, 0.0):
			if key == "falls" and not done(Door.DISTURBED):
				continue
			space = key
			current = spaces[key]
			current.arrived()
			_save()
			return


static func _is_in(key: String, at: Vector3, inset: float) -> bool:
	for part: String in PARTS[key]:
		var row: Array = Map.ROOMS[part]
		var low: float = row[6]
		var top: float = row[7]
		var size: Vector2 = Space.half(part)
		var local: Vector3 = Space.spot(part).affine_inverse() * at
		if at.y < low - 1.0 or at.y > top + 0.5:
			continue
		if part in ["hall", "well", "shaft", "gullet"]:
			if Vector2(local.x, local.z).length() < size.x - inset:
				return true
		elif absf(local.x) < size.x - inset and absf(local.z) < size.y - inset:
			return true
	return false


func _show_near() -> void:
	var from: String = space
	var seen: Array = SEEN[from]
	var riding_high: bool = hoist.is_aboard(_player) and _player.global_position.y > -1.0
	for key: String in spaces:
		var near: bool = key in seen
		if key == "nest" and from == "mill":
			near = _player.global_position.y < 3.0 or spaces["mill"].look.is_on()
		elif key == "nest" and from == "crossing":
			# The gate to the stair is in sight from the end of the culvert.
			near = _player.global_position.y < 1.0 and _player.global_position.x < 21.0
		elif key == "mill" and from == "nest":
			near = _player.global_position.y > -8.0
		if riding_high or hoist.is_seen_above and hoist.look.is_on():
			near = key in ["mill", "sluices", "crossing"]
		if key == "gullet":
			# It is a lot to have awake for a door they aren't at.
			near = near and (from == "gullet" or _player.global_position.x < -11.0) \
					and not (done("nest") and from == "nest" and _player.global_position.z < 108.0)
			spaces[key].process_mode = Node.PROCESS_MODE_INHERIT if near else Node.PROCESS_MODE_DISABLED
		elif key == "nest" and from == "gullet":
			near = _player.global_position.y > -14.0
		spaces[key].visible = near
	for shelf: Node in _stores.get_children():
		(shelf as Node3D).visible = spaces[String(shelf.name).to_lower()].visible
	(spaces["chamber"].get_node(^"Shell") as Node3D).visible = from == "chamber" \
			and not (hoist.is_seen_above and hoist.look.is_on())


# Deep water breaks a fall, slows the legs and throws up a ring.
func _splash() -> void:
	var feet: Vector3 = _player.global_position
	var pool: Space = null
	for one: Space in spaces.values():
		if one.visible and one.is_in_water(feet):
			pool = one
	var wet: bool = pool != null
	if wet and not _wet:
		var hard: float = clampf(absf(_player.velocity.y) / 9.0, 0.45, 1.5)
		pool.splash(pool.to_local(Vector3(feet.x, pool.water_top(feet), feet.z)), hard)
		_player.reset_motion()
		if hard >= 0.9:
			pool.crown(pool.to_local(Vector3(feet.x, pool.water_top(feet), feet.z)), hard)
			# The knees give when the feet find the bottom.
			get_tree().create_timer(0.14, false, true).timeout.connect(_crouch)
		current.knock(preload("res://assets/audio/reef/plunge_body.wav"), current.to_local(feet), 6.0, 0.9)
		current.knock(preload("res://assets/audio/water/pot_dip.wav"), current.to_local(feet), 4.0, 0.6)
	if wet != _wet:
		_player.wade_factor = WADE if wet else 1.0
	_wet = wet


func _crouch() -> void:
	for child: Node in _player.find_children("*", "CharacterModel", true, false):
		var body: CharacterModel = child as CharacterModel
		if body and _player.controls_enabled:
			body.act(CharacterModel.LANDING, 0.0, 0.0, body.clip_length(CharacterModel.LANDING),
					CharacterModel.Pose.RECOVER, 0.06)


func _tint() -> void:
	for key: StringName in BLENDED:
		var from: Variant = hall_air.get(key)
		var to: Variant = deep_air.get(key)
		_air.environment.set(key, lerp(from, to, _blend))
	var air: Environment = _air.environment
	air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.ambient_light_color = Color(_shade, 1.0)
	air.ambient_light_energy = _shade.a
	air.fog_light_color = Color(_mist, 1.0)
	air.volumetric_fog_density = _mist.a
	for key: StringName in BLENDED:
		var above: Variant = air.get(key)
		var below: Variant = gullet_air.get(key)
		air.set(key, lerp(above, below, _under))
	# Its far side is a long way off, and painted only once it is.
	_finish.far_start = lerpf(_near_end.x, 10.0, _under)
	_finish.far_end = lerpf(_near_end.y, 34.0, _under)


func _gullet_space() -> Swallow:
	return spaces["gullet"] as Swallow


func _shade_here() -> Color:
	var shade: Color = SHADE[space]
	return shade.lerp(EVENING, 0.6) if done("chain") and space not in DEEP else shade


func finish() -> void:
	finished = true
	_action.hide()
	_title.modulate.a = 1
	if not checkpoint_path.is_empty() and FileAccess.file_exists(checkpoint_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(checkpoint_path))


func _save() -> void:
	if checkpoint_path.is_empty() or finished:
		return
	var save: ConfigFile = ConfigFile.new()
	save.set_value("trial", "space", space)
	save.set_value("trial", "solved", flags.keys())
	save.set_value("trial", "stores", _stores.to_dict())
	# Written beside it and then swapped, so quitting half way can't spoil the last one.
	var unfinished: String = checkpoint_path + ".tmp"
	if save.save(unfinished) != OK \
			or DirAccess.rename_absolute(unfinished, checkpoint_path) != OK:
		push_warning("The mooring trial couldn't be saved")


# The journal is in the bag by the time anyone comes down here. What it has to say about the
# trial is the trial's own, and goes when it does.
func _take_the_journal() -> void:
	Game.dialogue.set_flag(&"home_journal")
	_news = JournalNews.new()
	add_child(_news)
	_news.join($Hud3D)
	if done("nest") and done("gullet_met"):
		_tell_story(SENT_AWAY, true)
		if done(PAGE_READ):
			Game.dialogue.clear(Notes.UNREAD[Notes.GULLET])
	Game.dialogue.flag_changed.connect(_on_story)


func _on_story(flag: StringName, value: int) -> void:
	if value == 0 and flag == Notes.UNREAD[Notes.GULLET]:
		flags[PAGE_READ] = true
		_save()


func _tell_story(flag: StringName, on: bool) -> void:
	if on:
		Game.dialogue.set_flag(flag)
	elif Game.dialogue.is_set(flag):
		Game.dialogue.clear(flag)


func _draw_launcher() -> void:
	for i: int in Toolbar.SLOT_COUNT:
		if _player.toolbar.get_tool(i) == Grapple.TOOL:
			_player.toolbar.select(i)


func _caption(hud: CanvasLayer, y: float, size: int) -> Label:
	var label: Label = Label.new()
	hud.add_child(label)
	HearthUI.caption(label)
	label.add_theme_font_size_override(&"font_size", size)
	label.add_theme_constant_override(&"outline_size", 4)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	label.offset_left = -222
	label.offset_right = 222
	label.offset_top = y
	label.offset_bottom = y + 40
	return label


## A shallow projection follows the boots across moving decks and fades on jumps.
func _ground_shadow(person: Node3D) -> void:
	var falloff: Gradient = Gradient.new()
	falloff.colors = PackedColorArray([Color(0.055, 0.033, 0.06, 0.84),
			Color(0.06, 0.05, 0.11, 0.42), Color(0.08, 0.06, 0.12, 0)])
	falloff.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	var pool: GradientTexture2D = GradientTexture2D.new()
	pool.gradient = falloff
	pool.fill = GradientTexture2D.FILL_RADIAL
	pool.fill_from = Vector2(0.5, 0.5)
	pool.fill_to = Vector2(1, 0.5)
	var shadow: Decal = Decal.new()
	shadow.texture_albedo = pool
	shadow.size = Vector3(1.1, 0.52, 1.35)
	shadow.position = Vector3(0, -0.09, 0.09)
	person.add_child(shadow)
