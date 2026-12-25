extends Node3D
## Clem's lamp, at the end (#805): seen close once as it goes up, then from the
## water as the last light home, which the fog takes after everything else.

const Halo: Shader = preload("res://shaders/beacon_halo.gdshader")
const CLEM: PackedScene = preload("res://scenes/prototype/people/twin.tscn")
const NELL: PackedScene = preload("res://scenes/prototype/people/nell.tscn")
const LAMP: PackedScene = preload("res://scenes/prototype/props/lantern.tscn")
## How long the light holds out once the fog starts to close, in seconds.
const HOLDS: float = 9.4
## How long nothing at all happens after it.
const SILENCE: float = 2.2
## Where Nell comes from, and where she stops, from where Clem stands.
const NELL_FROM: Vector3 = Vector3(0.5, 0.0, 6.2)
const NELL_BY: Vector3 = Vector3(0.62, 0.0, 0.3)
## Where the waving starts in the clip, once the lamp is up, in seconds.
const WAVES_FROM: float = 0.9
## Where the lamp comes up into sight in them, in seconds.
const LAMP_RISES: float = 0.45

var _far: Node3D
var _spot: Marker3D
var _view: Camera3D
var _clem: Crewmate
var _nell: Crewmate
var _figure: CharacterModel
var _animator: CrewAnimator
var _lamp: Lantern
var _palm: Node3D
var _trail: Vector3 = Vector3.INF
var _ring: RingHand
var _glow: ShaderMaterial
var _bloom: MeshInstance3D
var _key: OmniLight3D


func setup(far: Node3D, spot: Marker3D, view: Camera3D) -> void:
	_far = far
	_spot = spot
	_view = view
	# From the boat, the figure is only its light.
	(_far.get_node(^"Body") as Node3D).hide()
	(_far.get_node(^"Lamp/Halo") as Node3D).hide()
	_glow = ShaderMaterial.new()
	_glow.shader = Halo
	_glow.render_priority = 20
	_bloom = MeshInstance3D.new()
	_bloom.mesh = QuadMesh.new()
	_bloom.scale = Vector3.ONE * 9.0
	_bloom.material_override = _glow
	_bloom.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_far.get_node(^"Lamp").add_child(_bloom)
	_shine(1.1)


func ready_clem() -> void:
	_clem = CLEM.instantiate() as Crewmate
	(_clem.get_node(^"Walker") as GroundWalker).follow_ground = false
	add_child(_clem)
	_clem.global_position = _spot.global_position
	_clem.face_towards(_spot.global_position + Vector3(1.6, 0.0, -4.0))
	_clem.reset_physics_interpolation()
	(_clem.get_node(^"Reach") as Interactable3D).enabled = false
	_animator = _clem.get_node(^"Animator") as CrewAnimator
	_clem.hide()


func raise_lamp(mood: StringName = &"worried", wave: StringName = &"Lamp_Wave_Desperate") -> void:
	_figure = _animator.character
	_clem.show()
	_far.hide()
	_lamp = LAMP.instantiate() as Lantern
	_lamp.casts_shadows = false
	_lamp.light_energy = 0.5
	_lamp.light_range = 6.0
	add_child(_lamp)
	(_lamp.get_node(^"Cord") as Node3D).hide()
	_lamp.scale = Vector3.ONE * 0.6
	# One arm, as high as it goes, with the lamp hanging clear of the face.
	var ahead: Vector3 = -_clem.global_basis.z
	var left: Vector3 = Vector3.UP.cross(ahead)
	var aloft: Marker3D = Marker3D.new()
	_clem.add_child(aloft)
	aloft.global_position = _clem.global_position + left * 0.4 + ahead * 0.16 + Vector3.UP * 1.62
	# On the way up already: the clip starts by dipping it out of the shot.
	if not _wave(wave, LAMP_RISES):
		_figure.reach_for = aloft
		create_tween().tween_property(_figure, "reach", 1.0, 0.7).from(0.35) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_palm = aloft
	_trail = Vector3.INF
	# By its ring, from their fingers. The greybox figure has none, so there it
	# hangs from the mark.
	_ring = RingHand.take(_figure, self)
	# Hung again each time the hand is posed: moved from a tween it trails the
	# fingers by a frame, and a big wave leaves the ring in mid air.
	_lamp.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if _figure.skeleton != null \
			and not _figure.skeleton.skeleton_updated.is_connected(_hang_lamp):
		_figure.skeleton.skeleton_updated.connect(_hang_lamp)
	_key = OmniLight3D.new()
	add_child(_key)
	_key.light_color = Color("ffc27a")
	_key.omni_range = 5.0
	_key.light_energy = 0.9
	var face: FacePerformer = FacePerformer.of(_figure)
	if face != null:
		face.set_mood(mood, 1.0, 0.3)
	watch(0.0)
	_view.make_current()


# Up with the lamp, and wave it until somebody sees. After the heave the clip
# goes round from [constant WAVES_FROM]. Returns whether they have it.
func _wave(clip: StringName, from: float) -> bool:
	if not _animator.direct(clip, &"hold"):
		return false
	if from > 0.0:
		_figure.settle_direct(from)
	var left: float = _figure.clip_length(clip) - from
	get_tree().create_timer(left, false, true).timeout.connect(func() -> void:
		if is_instance_valid(_figure) and _figure.is_inside_tree():
			_wave(clip, WAVES_FROM))
	return true


# The lamp hangs from the hand, and is always a little behind it.
func _hang_lamp() -> void:
	if not is_instance_valid(_lamp) or not is_instance_valid(_palm):
		return
	var hand: Vector3 = _ring.grip() if _ring != null else _palm.global_position
	if _trail == Vector3.INF:
		_trail = hand
	_trail = _trail.lerp(hand, 1.0 - exp(-9.0 * get_process_delta_time()))
	var behind: Vector3 = ((_trail - hand) * 2.6).limit_length(0.7)
	var hang: Vector3 = (Vector3.UP - Vector3(behind.x, 0.0, behind.z)).normalized()
	var turn: Basis = Basis(Quaternion(Vector3.UP, hang))
	if _ring != null:
		turn = turn * _ring.turn()
	_lamp.global_transform = Transform3D(turn.scaled(Vector3.ONE * 0.6),
			hand + hang * RingHand.RING_TOP * 0.6)


## The close shot, drawing back from the lamp as [param t] goes from 0 to 1.
func watch(t: float) -> void:
	var stand: Vector3 = _clem.global_position
	_hang_lamp()
	var back: float = smoothstep(0.0, 1.0, t)
	_view.global_position = stand + Vector3(1.55, 0.7, -1.7).lerp(Vector3(2.5, 0.55, -2.9), back)
	_view.look_at(stand + Vector3.UP * lerpf(1.35, 1.3, back))
	_view.fov = 36.0
	_key.global_position = _view.global_position.lerp(stand + Vector3.UP, 0.45)


## Nell is somewhere behind them, in what is left of the fog.
func ready_nell() -> void:
	_nell = NELL.instantiate() as Crewmate
	(_nell.get_node(^"Walker") as GroundWalker).follow_ground = false
	add_child(_nell)
	_nell.global_position = _clem.global_position + NELL_FROM
	_nell.face_towards(_clem.global_position)
	_nell.reset_physics_interpolation()
	(_nell.get_node(^"Reach") as Interactable3D).enabled = false


## With the fog gone she can see who is on the end of the jetty.
func nell_comes() -> void:
	var walker: GroundWalker = _nell.get_node(^"Walker") as GroundWalker
	walker.speed = 2.5
	walker.walk_to_point(_clem.global_position + NELL_BY, Vector3(0.1, 0.0, -1.0))
	_mood(_nell, &"surprised")


## Already at Clem's side, an arm round them, with nothing left to do but look.
func nell_stands_by() -> void:
	ready_nell()
	_nell.global_position = _clem.global_position + NELL_BY
	_nell.face_towards(_nell.global_position + Vector3(0.1, 0.0, -1.0))
	_nell.reset_physics_interpolation()
	_mood(_nell, &"worried")
	hold_on()


## Nell's hand finds Clem's shoulder.
func hold_on() -> void:
	var shoulder: Marker3D = Marker3D.new()
	_clem.add_child(shoulder)
	shoulder.global_position = _clem.global_position + Vector3(0.12, 1.08, 0.04)
	var figure: CharacterModel = (_nell.get_node(^"Animator") as CrewAnimator).character
	if figure == null:
		return
	figure.reach_for = shoulder
	create_tween().tween_property(figure, "reach", 1.0, 0.45).from(0.0) \
			.set_trans(Tween.TRANS_SINE)


func clem_hears_her() -> void:
	_mood(_clem, &"surprised")
	var face: FacePerformer = FacePerformer.of(_figure)
	if face != null:
		face.gaze_at(_nell, 0.2)


## They've both looked up, and seen the light.
func both_glad() -> void:
	for who: Crewmate in [_clem, _nell]:
		_mood(who, &"smile")
		var face: FacePerformer = FacePerformer.of(who)
		if face != null:
			face.gaze_ahead(0.3)
	var clem: ShapeFace = FacePerformer.of(_clem) as ShapeFace
	if clem != null:
		clem.express(&"joy", 0.45)
	(_nell.get_node(^"Animator") as CrewAnimator).play_once(&"Hello")


func _mood(who: Crewmate, mood: StringName) -> void:
	var face: FacePerformer = FacePerformer.of(who)
	if face != null:
		face.set_mood(mood, 1.0, 0.25)


## The close shot of the two of them, as [param t] goes from 0 to 1. The
## light on them is the beacon's, once the fog has let it through:
## [param lit], 0 to 1.
func watch_both(t: float, lit: float) -> void:
	var stand: Vector3 = _clem.global_position
	_hang_lamp()
	var back: float = smoothstep(0.0, 1.0, t)
	_view.global_position = stand \
			+ Vector3(1.0, 1.0, -2.3).lerp(Vector3(1.25, 1.15, -3.5), back)
	_view.look_at(stand + Vector3(0.12, 1.12, 0.0).lerp(Vector3(0.3, 1.1, 0.0), back))
	_view.fov = 40.0
	_key.global_position = _view.global_position + Vector3(-0.9, 0.7, 0.4)
	_key.omni_range = 9.0
	_key.light_energy = lerpf(0.5, 2.6, lit)


## Clem's lamp, small across the water, wherever they are standing.
func from_the_boat() -> void:
	_far.global_position = _spot.global_position
	_far.show()
	_figure.reach_for = null
	if _ring != null:
		_ring.let_go()
		_ring = null
	for part: Node in [_clem, _nell, _lamp, _key]:
		if is_instance_valid(part):
			part.queue_free()


## The fog takes the light over [param seconds]: it dwindles, and gutters, and
## is gone.
func take(seconds: float) -> void:
	var going: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	going.tween_interval(seconds * 0.4)
	going.tween_method(func(t: float) -> void:
		_bloom.scale = Vector3.ONE * lerpf(9.0, 2.6, t)
		_shine((1.1 - 0.5 * t) * (1.0 - 0.45 * t * maxf(0.0, sin(t * 47.0)))),
			0.0, 1.0, seconds * 0.6)
	going.tween_callback(_far.hide)


func _shine(much: float) -> void:
	_glow.set_shader_parameter(&"strength", much)
