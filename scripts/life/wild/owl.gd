class_name Owl
extends PerchingBird
## The little owl of the wood (#1238). You hear it long before you see it: it calls at night
## from wherever it really is, and stops to look at you when you find it.
##
## Put a second one in the scene and the two answer each other, each always in its own voice.

## It has called.
signal called

const GROUP: StringName = &"owls"
## How near you have to be for it to stop calling and mutter instead, in metres.
const NOTICES: float = 9.0
## At this distance or nearer it wants you to be able to follow its call.
const FOLLOWED: float = 60.0
## A while after you stop still, it speaks up again whatever the noise, in seconds.
const ANSWERS_YOU: Vector2 = Vector2(2.5, 4.5)
const MOVING: float = 1.2
const TOOT_AT: float = 0.55
## How long it bobs to work out how far off you are, before it goes. Stop or back off in that
## time and it thinks better of it, and doesn't ask again for a moment.
const BOBS: float = 1.5
const BOBS_AT_LEAST: float = 0.6
const SATISFIED: float = 3.0
## With somebody sitting to listen, it comes to where they can see it after this long, in
## seconds, to a perch no further than this from them, in metres.
const COMES_AFTER: float = 50.0
const COMES_WITHIN: float = 17.0
## It comes no nearer than this to somebody listening, in metres. Keep it further than it minds
## anybody sitting still.
const COMES_NO_NEARER: float = 3.0

## Its eyes catch the light when it looks at you from nearer than this, in metres.
const SHINES: float = 16.0
## Where the eyes are, from the middle of its head's bone, in metres. Just behind the lids, so
## that a blink covers them.
const EYES: Array[Vector3] = [Vector3(0.04, 0.0545, 0.0755), Vector3(-0.04, 0.0545, 0.0755)]
const SHINE: Color = Color(1.0, 0.72, 0.3)

@onready var _toot: WildVoice = $Toot
@onready var _chirr: WildVoice = $Chirr
@onready var _clack: WildVoice = $Clack

var _was_up: bool = false
var _first_in: float = INF
var _owes: bool = false
var _still: float = 0.0
var _answers_in: float = INF
var _patience: float = 3.0
var _sizing_up: float = -1.0
var _satisfied: float = 0.0
var _away_from: Vector3
var _calls_on_landing: bool = false
var _sat_with: float = 0.0
var _shine: StandardMaterial3D = null


func _ready() -> void:
	super()
	add_to_group(GROUP)
	if _gaze != null:
		_gaze.cocks = 14.0
	_light_eyes()


func startle(from: Vector3) -> void:
	if state != State.PERCHED or not is_up:
		return
	_sizing_up = -1.0
	_toot.cut_off()
	_clack.call_out()
	_calls_on_landing = true
	fly_to(best_perch(from, 8.0, 24.0))


## Another owl has called. It answers in a moment.
func hear_an_owl() -> void:
	if is_up and not is_finite(_answers_in) and _random.randf() < 0.5:
		_answers_in = _random.randf_range(1.6, 3.2)


func _idles() -> bool:
	return super() and _sizing_up < 0.0


func _think(delta: float, at: Vector3, speed: float) -> void:
	super(delta, at, speed)
	var away: float = at.distance_to(global_position)
	_wake_up()
	if not is_up:
		return
	_still = 0.0 if speed > MOVING else _still + delta
	if speed > MOVING:
		_owes = true
	_first_in -= delta
	_answers_in -= delta
	_satisfied -= delta
	if state == State.PERCHED and _sizing_up >= 0.0:
		_size_up(delta, away, speed)
	if state != State.PERCHED or _sizing_up >= 0.0:
		return
	_come_to_a_listener(delta, at)
	# The night's first call comes whatever you are doing, and so does one from a new perch.
	if _first_in <= 0.0:
		_call()
		return
	if away < NOTICES:
		if _chirr.is_due(delta):
			_chirr.call_out(0.1)
		return
	# However loud you were, standing still is always answered.
	if (_owes and _still > _patience and away < FOLLOWED) or _answers_in <= 0.0 \
			or _toot.is_due(delta, lerpf(1.0, 0.3, smoothstep(FOLLOWED, 110.0, away))):
		_call()


func _live(delta: float, at: Vector3, speed: float) -> void:
	var away: float = at.distance_to(global_position)
	var watches: bool = away < SHINES and is_up and state == State.PERCHED
	look_at_this(at + Vector3.UP * 1.1, watches and away < NOTICES)
	if _shine != null:
		var bright: float = (1.0 - smoothstep(NOTICES, SHINES, away)) if watches else 0.0
		_shine.albedo_color = Color(SHINE, lerpf(_shine.albedo_color.a, bright * 0.25, delta * 3.0))
	if not is_up:
		_play(&"doze", 0.4)
		return
	if state != State.PERCHED:
		return
	if _sizing_up >= 0.0:
		_play(&"bob", 0.1)
	elif minds(away, speed, nerve) and (_satisfied <= 0.0 or speed > RUNNING
			or minds(away, 0.0, nerve)):
		_away_from = at
		if speed > RUNNING:
			startle(at)
		else:
			_sizing_up = BOBS
			_toot.cut_off()
			_chirr.call_out(0.2)
	elif _clips == null or not _clips.is_playing() \
			or _clips.current_animation in [&"doze", &"bob"]:
		_play(&"perch", 0.25)


# Whether to go. Carried on with whether or not anybody is looking at it.
func _size_up(delta: float, away: float, speed: float) -> void:
	_sizing_up -= delta
	if minds(away, 0.0, nerve) or _sizing_up < 0.0:
		_sizing_up = -1.0
		_calls_on_landing = true
		fly_to(best_perch(_away_from, 8.0, 24.0))
	elif _sizing_up < BOBS - BOBS_AT_LEAST and not minds(away, speed, nerve * 1.15):
		_sizing_up = -1.0
		_satisfied = SATISFIED


func _on_leaving() -> void:
	look_at_this(Vector3.ZERO, false)


func _on_landed() -> void:
	if _calls_on_landing:
		_calls_on_landing = false
		_first_in = 0.9


func _call() -> void:
	_first_in = INF
	_answers_in = INF
	_owes = false
	_patience = _random.randf_range(ANSWERS_YOU.x, ANSWERS_YOU.y)
	if not _toot.call_out(TOOT_AT):
		return
	_play(&"call", 0.15)
	called.emit()
	for other: Node in get_tree().get_nodes_in_group(GROUP):
		if other != self:
			(other as Owl).hear_an_owl()


# The first call of a night is soon after it wakes.
func _wake_up() -> void:
	if is_up and not _was_up:
		_first_in = _random.randf_range(2.0, 5.0) if first_perch == 0 else INF
	_was_up = is_up


func _come_to_a_listener(delta: float, at: Vector3) -> void:
	var hush: Hush = Hush.where_sat(get_tree(), at)
	_sat_with = _sat_with + delta if hush != null else 0.0
	if _sat_with < COMES_AFTER:
		return
	_sat_with = -INF
	if at.distance_to(global_position) < COMES_WITHIN and _shows(global_position):
		return
	var to: int = best_perch(at, COMES_NO_NEARER, COMES_WITHIN)
	if perches[to].origin.distance_to(at) <= COMES_WITHIN:
		_calls_on_landing = true
		fly_to(to)


# Two soft discs that ride on its head. Only with the art: without it there is no head.
func _light_eyes() -> void:
	var skeleton: Skeleton3D = _gaze.get_skeleton() if _gaze != null else null
	if skeleton == null:
		return
	var head: BoneAttachment3D = BoneAttachment3D.new()
	head.bone_name = "Head"
	skeleton.add_child(head)
	var fade: Gradient = Gradient.new()
	# A ring: it lights the iris and leaves the pupil dark.
	fade.set_color(0, Color(1, 1, 1, 0))
	fade.set_color(1, Color(1, 1, 1, 0))
	fade.add_point(0.45, Color(1, 1, 1, 0))
	fade.add_point(0.7, Color.WHITE)
	var round_spot: GradientTexture2D = GradientTexture2D.new()
	round_spot.gradient = fade
	round_spot.fill = GradientTexture2D.FILL_RADIAL
	round_spot.fill_from = Vector2(0.5, 0.5)
	round_spot.fill_to = Vector2(1.0, 0.5)
	_shine = StandardMaterial3D.new()
	_shine.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shine.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shine.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_shine.albedo_texture = round_spot
	_shine.albedo_color = Color(SHINE, 0.0)
	var disc: QuadMesh = QuadMesh.new()
	disc.size = Vector2.ONE * 0.042
	disc.material = _shine
	for place: Vector3 in EYES:
		var eye: MeshInstance3D = MeshInstance3D.new()
		eye.mesh = disc
		eye.position = place
		eye.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		eye.visibility_range_end = 30.0
		head.add_child(eye)
