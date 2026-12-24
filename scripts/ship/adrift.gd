class_name Adrift
extends Node3D
## Between the Grave of the Lanterns and the ship: you come up beside your upturned
## boat with nothing in any direction, a bell answers when he calls, and you kick
## towards it until the dark in front of you turns out to be her side.
##
## The words and the shots are data/dialogue/adrift.dlg. The kicking is a
## [DriftCourse], and can't be failed. She never moves; you do. [LostShip] calls
## [method play] and takes over when it returns.

## He has something to say about it: a section of the talk file.
signal noticed(section: StringName)

## Which part it's up to.
enum Beat { WAITING, SURFACING, KICKING, HER_SIDE, FOUND }

const LINES: StringName = &"adrift"
const CLING: StringName = &"Cling"
const KICK: StringName = &"Cling_Kick"
## Clips that stay on their last moment until something else begins.
const HELD: Array[StringName] = [&"Hear_Bell", &"Hull_Jolt"]
## How long a hold of the skip button lets the water carry you in, in seconds.
const SKIP_HOLD: float = 0.8
## What he says when you're no nearer, and after how long, in seconds.
const NUDGES: Dictionary[StringName, float] = {&"adrift_lost_1": 14.0, &"adrift_lost_2": 24.0}

@export var player: Player3D
@export var boat: Rowboat
@export var fade: ScreenFade
@export var prompt: CutscenePrompt
@export var hud: Hud3D
@export var storm: StormWall
@export var sounds: AdriftSound
## Carries the shots taken close to: it goes along with the boat, but never tips.
@export var afloat: Node3D
## Where you hold on, and where he stands, on [member afloat] and on the boat.
@export var astern: Marker3D
@export var his_place: Node3D
## Where it begins, where the bow meets her side, and where the bell is.
@export var set_adrift: Marker3D
@export var her_side: Marker3D
@export var the_bell: Marker3D
## The gold going down under you as you come up.
@export var last_light: OmniLight3D
## The empty boat her crew left behind.
@export var lifeboat: Node3D
@export var barrel: Node3D
## Her, kept out of sight until the lightning: the fog alone lets her edges through.
@export var her: Array[Node3D] = []
@export_group("The kicking")
## How far short of her the kicking ends, in metres.
@export var short_of_her: float = 10.0
## How far off the way there the bow starts, in degrees.
@export var starts_off_by: float = 40.0
## How deep you hang, in metres.
@export var depth: float = 0.98
@export var camera_height: float = 1.95
## How thick the fog is out here, and close to her.
@export var open_fog: float = 0.075
@export var near_fog: float = 0.32
## And as the lightning tears it.
@export var torn_fog: float = 0.03
## And with her side to hold on to.
@export var beside_her: float = 0.1
## The lightning behind her, and how bright it is.
@export var behind_her: Light3D
@export var blaze: float = 60.0

var beat: Beat = Beat.WAITING
var course: DriftCourse

var _model: CharacterModel
var _spirit: LanternSpirit
var _clip: StringName = CLING
var _clip_at: float = 0.0
var _deeper: float = 0.0
var _height: float = 0.0
var _rig_height: float = 0.0
var _skip_held: float = 0.0
var _skipped: bool = false
var _called_at: float = -100.0
var _said: Array[StringName] = []
var _seen_out: bool = false
var _met: Array[Node3D] = []
var _glide: Tween


func _ready() -> void:
	for part: String in ShipFindsYou.LOST_GEAR:
		(lifeboat.get_node(part) as Node3D).hide()
	set_physics_process(false)
	# After the boat has ridden the swell.
	process_physics_priority = 5


## Plays all of it. The screen is white when it's called, and you're alongside her,
## holding on, when it returns.
func play() -> void:
	_model = player.get_node(^"Model/Character") as CharacterModel
	_spirit = player.get_node(^"LanternSpirit") as LanternSpirit
	var talk: Conversation = Conversation.find(self)
	if talk != null and not talk.cue.is_connected(_on_cue):
		talk.cue.connect(_on_cue)
	beat = Beat.SURFACING
	_show_her(false)
	storm.holds_off = true
	storm.thickness = open_fog
	var from: Vector2 = _flat(set_adrift)
	var to: Vector2 = _flat(her_side)
	var way: Vector2 = (to - from).normalized()
	course = DriftCourse.new(from, DriftCourse.bearing(way) + deg_to_rad(starts_off_by),
			to - way * short_of_her)
	_clip = &"Surface_Gasp"
	_clip_at = 0.0
	_put_boat(course.at, course.heading)
	set_physics_process(true)
	_physics_process(0.0)
	player.reset_physics_interpolation()
	boat.reset_physics_interpolation()
	_spirit.hold_at(his_place, true)
	last_light.global_position = Vector3(from.x, -1.6, from.y)
	last_light.visible = true
	_model.shown_fade = 0.0
	await _wait(1.4)
	sounds.surface()
	fade.fade_in(3.0)
	_clip_at = 0.0
	_model.shown_fade = 0.25
	var sinking: Tween = create_tween().set_parallel()
	sinking.tween_property(last_light, ^"position:y", -9.0, 9.0)
	sinking.tween_property(last_light, ^"light_energy", 0.0, 9.0)
	await _scene(&"start")
	_take_hold()
	last_light.visible = false
	await _kick()
	beat = Beat.HER_SIDE
	var glide: Tween = create_tween().set_parallel()
	glide.tween_property(course, ^"at", _just_off_her(7.5), 7.0).set_ease(Tween.EASE_OUT) \
			.set_trans(Tween.TRANS_SINE)
	glide.tween_property(course, ^"heading", _dead_ahead(), 5.0).set_trans(Tween.TRANS_SINE)
	_glide = glide
	await _scene(&"her_side")
	_take_hold()
	_glide.kill()
	_end()


## Whether any of it is happening.
func is_under_way() -> bool:
	return beat != Beat.WAITING and beat != Beat.FOUND


## Whether the kicking is yours to do now.
func is_kicking() -> bool:
	return beat == Beat.KICKING


## He calls out, and the bell answers him.
func call_out() -> void:
	if beat != Beat.KICKING or course.seconds - _called_at < 5.0:
		return
	_called_at = course.seconds
	prompt.hide_prompt()
	noticed.emit(&"adrift_call")
	_spirit.act(&"hop")
	sounds.answer(1.5)


func _physics_process(delta: float) -> void:
	if beat == Beat.KICKING:
		_steer(delta)
	_put_boat(course.at, course.heading)
	_hold_on(delta)
	_show(delta)
	sounds.away = clampf(inverse_lerp(0.0, 45.0, _flat(her_side).distance_to(course.at)), 0.0, 1.0)


func _kick() -> void:
	beat = Beat.KICKING
	course.seconds = 0.0
	course.lost_for = 0.0
	var rig: CameraRig = player.camera_rig
	_rig_height = rig.height
	rig.height = camera_height
	var bow: Vector2 = Rowboat.forward_of(course.heading)
	rig.look_along(Vector3(bow.x, -0.12, bow.y))
	hud.pause_screen().skip_can_be_held = true
	the_bell.add_to_group(LanternSpirit.LONGS_FOR_GROUP)
	sounds.tolling = true
	if not sounds.tolled.is_connected(_on_tolled):
		sounds.tolled.connect(_on_tolled)
	sounds.answer(0.8)
	prompt.show_prompt("%s   Kick" % _stick())
	while not course.has_arrived() and not _skipped:
		await get_tree().physics_frame
		if not is_inside_tree():
			return
	prompt.hide_prompt()
	sounds.tolling = false
	hud.pause_screen().skip_can_be_held = false
	the_bell.remove_from_group(LanternSpirit.LONGS_FOR_GROUP)
	rig.height = _rig_height
	_do(CLING)


func _steer(delta: float) -> void:
	var stick: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var rig: CameraRig = player.camera_rig
	var push: Vector2 = stick.rotated(-rig.yaw)
	var before: float = course.phase
	course.step(push, delta)
	if course.kicking:
		_clip = KICK
		_clip_at = course.phase * _model.clip_length(KICK)
		if course.phase < before or before == 0.0:
			sounds.kick()
	elif _clip == KICK:
		_do(CLING)
	if stick.length() > 0.25:
		var bow: Vector2 = Rowboat.forward_of(course.heading)
		rig.follow_heading(Vector3(bow.x, 0.0, bow.y), delta)
	storm.thickness = lerpf(open_fog, near_fog, smoothstep(0.45, 1.0, course.share()))
	_mind(stick.length() > 0.25)
	_watch_for_skip(delta)
	if Input.is_action_just_pressed(&"interact"):
		call_out()


# What to say and show, going by how it's going.
func _mind(trying: bool) -> void:
	if trying and course.seconds > 5.0 and prompt.is_prompting and &"kicked" not in _said:
		_said.append(&"kicked")
		prompt.hide_prompt()
	if course.seconds > 11.0 and &"calling" not in _said and trying:
		_said.append(&"calling")
		prompt.show_prompt("Call out", true)
	if course.share() > 0.14:
		_drifts_by(barrel, 13.0, -2.3)
	if course.share() > 0.34:
		_drifts_by(lifeboat, 15.0, 2.9)
	for section: StringName in NUDGES:
		if course.lost_for > NUDGES[section]:
			_say_once(section)
	if not _seen_out and lifeboat != null \
			and lifeboat.global_position.distance_to(player.global_position) < 8.5:
		_seen_out = true
		_say_once(&"adrift_lifeboat")
	if course.share() > 0.8:
		_say_once(&"adrift_near")


# Out of the fog ahead, whichever way they've gone: [param ahead] of the bow and
# [param aside] to starboard, in metres.
func _drifts_by(what: Node3D, ahead: float, aside: float) -> void:
	if _met.has(what):
		return
	_met.append(what)
	var bow: Vector2 = Rowboat.forward_of(course.heading)
	var there: Vector2 = course.at + bow * ahead - bow.orthogonal() * aside
	what.global_position = Vector3(there.x, what.global_position.y, there.y)
	what.reset_physics_interpolation()


func _say_once(section: StringName) -> void:
	if section not in _said:
		_said.append(section)
		noticed.emit(section)


func _watch_for_skip(delta: float) -> void:
	_skip_held = _skip_held + delta if Input.is_action_pressed(Conversation.SKIP_ACTION) else 0.0
	if _skip_held >= SKIP_HOLD:
		_skipped = true
		hud.pause_screen().forget_tap()


# Each toll shows as well as sounds: his flame starts up at it.
func _on_tolled() -> void:
	if beat != Beat.KICKING:
		return
	var was: float = _spirit.low_warmth
	var jump: Tween = create_tween()
	jump.tween_property(_spirit, ^"warmth", minf(was + 0.3, 1.0), 0.14)
	jump.tween_property(_spirit, ^"warmth", was, 1.3).set_ease(Tween.EASE_OUT)


func _on_cue(cue: StringName, args: PackedStringArray) -> void:
	if beat not in [Beat.SURFACING, Beat.HER_SIDE]:
		return
	var what: String = args[0] if not args.is_empty() else ""
	if cue == &"sound" and what == "bell":
		sounds.toll()
	elif cue == &"anim" and args.size() > 1 and what == "player":
		_do(StringName(args[1]))
	elif cue == &"shot" and what == "no_answer":
		await _wait(1.6)
		storm.strike_now()
	elif cue == &"shot" and what == "her_side":
		# The last of the way goes by behind the cut.
		_glide.kill()
		course.at = _just_off_her(1.6)
		course.heading = _dead_ahead()
		lifeboat.hide()
		barrel.hide()
		sounds.lee()
		await _wait(1.4)
		_strike()
	elif cue == &"shot" and what == "against_her":
		storm.thickness = beside_her
		_meet_her()


# The fog tears from the storm behind her as it lights, and she's what's in the way. The
# second is weaker, and closer to dark.
func _strike() -> void:
	_show_her(true)
	_tear(torn_fog, 1.5)
	sounds.thunder()
	await _wait(2.7)
	if beat == Beat.HER_SIDE:
		_tear(lerpf(torn_fog, near_fog, 0.25), 1.2)


func _show_her(seen: bool) -> void:
	for part: Node3D in her:
		part.visible = seen


func _tear(to: float, seconds: float) -> void:
	storm.strike_now()
	var torn: Tween = create_tween()
	torn.tween_method(_part_fog.bind(to), 0.0, 1.0, 0.1)
	torn.tween_interval(0.15)
	torn.tween_method(_part_fog.bind(to), 1.0, 0.0, seconds).set_trans(Tween.TRANS_SINE)


func _part_fog(much: float, to: float) -> void:
	storm.veiled = lerpf(1.0, 0.1, much)
	storm.thickness = lerpf(near_fog, to, much)
	behind_her.light_energy = blaze * much * much


# A scene gives everything back as it ends: your legs, and him.
func _take_hold() -> void:
	player.controls_enabled = false
	player.set_physics_process(false)
	_spirit.hold_at(his_place, true)


# The bow comes up against her, and she doesn't give.
func _meet_her() -> void:
	var last: Tween = create_tween()
	last.tween_property(course, ^"at", _flat(her_side), 0.5).from(_just_off_her(0.4))
	last.tween_callback(func() -> void:
		_do(&"Hull_Jolt")
		sounds.knock())
	last.tween_property(course, ^"at", _just_off_her(0.16), 0.5).set_ease(Tween.EASE_OUT) \
			.set_trans(Tween.TRANS_SINE)
	last.tween_property(course, ^"at", _flat(her_side), 0.9).set_trans(Tween.TRANS_SINE)
	last.tween_callback(sounds.knock.bind(-7.0))


func _end() -> void:
	beat = Beat.FOUND
	set_physics_process(false)
	storm.holds_off = false
	storm.veiled = 1.0
	behind_her.light_energy = 0.0
	_show_her(true)
	sounds.done()
	_model.shown_fade = 0.0
	_model.shown_clip = &""


# ------------------------------------------------------------- holding on

func _put_boat(where: Vector2, bow: float) -> void:
	boat.global_position.x = where.x
	boat.global_position.z = where.y
	boat.heading = bow
	afloat.global_position = Vector3(where.x, _surface(Vector3(where.x, 0.0, where.y)), where.y)
	afloat.global_rotation = Vector3(0.0, bow, 0.0)


func _hold_on(delta: float) -> void:
	var there: Vector3 = astern.global_position
	var goal: float = _surface(there) - depth - _deeper
	_height = goal if delta <= 0.0 else lerpf(_height, goal, 1.0 - exp(-9.0 * delta))
	there.y = _height
	player.global_position = there
	player.face_towards(there - astern.global_basis.z)


func _show(delta: float) -> void:
	if _clip != KICK:
		_clip_at += delta
		var length: float = maxf(_model.clip_length(_clip), 0.1)
		if _clip == CLING:
			_clip_at = fmod(_clip_at, length)
		elif _clip_at >= length:
			if _clip in HELD:
				_clip_at = length - 0.001
			else:
				_do(CLING)
	# Under, and up in one go.
	_deeper = 0.42 * (1.0 - smoothstep(0.08, 0.34, _clip_at)) if _clip == &"Surface_Gasp" else 0.0
	_model.shown_clip = _clip
	_model.shown_at = _clip_at


func _do(clip: StringName) -> void:
	_clip = clip
	_clip_at = 0.0


func _surface(there: Vector3) -> float:
	var sea: Sea = get_tree().get_first_node_in_group(&"sea") as Sea
	return FloatOnSea.surface_height(sea, there) if sea != null else 0.0


func _just_off_her(metres: float) -> Vector2:
	var way: Vector2 = (_flat(her_side) - _flat(set_adrift)).normalized()
	return _flat(her_side) - way * metres


func _dead_ahead() -> float:
	var bow: float = DriftCourse.bearing(_flat(her_side) - _flat(set_adrift))
	return course.heading + angle_difference(course.heading, bow)


func _flat(node: Node3D) -> Vector2:
	return Vector2(node.global_position.x, node.global_position.z)


func _stick() -> String:
	return "[WASD]" if Input.get_connected_joypads().is_empty() else "[Left stick]"


func _scene(section: StringName) -> void:
	var talk: Conversation = Conversation.find(self)
	if talk != null and not talk.is_active() and talk.play(LINES, player, section):
		await talk.ended


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout
