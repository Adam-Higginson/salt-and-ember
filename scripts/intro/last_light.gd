extends Node3D
## Clem's lamp, at the end (#805): seen close once as it goes up, then from the
## water as the last light home, which the fog takes after everything else.

const Halo: Shader = preload("res://shaders/beacon_halo.gdshader")
const CLEM: PackedScene = preload("res://scenes/prototype/people/twin.tscn")
const LAMP: PackedScene = preload("res://scenes/prototype/props/lantern.tscn")
## How long the light holds out once the fog starts to close, in seconds.
const HOLDS: float = 9.4
## How long nothing at all happens after it.
const SILENCE: float = 2.2

var _far: Node3D
var _spot: Marker3D
var _view: Camera3D
var _clem: Crewmate
var _figure: CharacterModel
var _animator: CrewAnimator
var _lamp: Lantern
var _palm: Node3D
var _grip: Vector3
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


func raise_lamp() -> void:
	_figure = _animator.character
	_clem.show()
	_far.hide()
	_lamp = LAMP.instantiate() as Lantern
	_lamp.casts_shadows = false
	_lamp.light_energy = 1.7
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
	_figure.reach_for = aloft
	create_tween().tween_property(_figure, "reach", 1.0, 0.7).from(0.35) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_palm = aloft
	# The greybox figure has no hand, so there it hangs from the mark.
	var rig: Skeleton3D = _figure.skeleton
	if rig != null and rig.find_bone("LeftMiddleProximal") >= 0:
		var hand: BoneAttachment3D = BoneAttachment3D.new()
		hand.bone_name = "LeftHand"
		rig.add_child(hand)
		_grip = rig.get_bone_rest(rig.find_bone("LeftMiddleProximal")).origin * 0.9
		_palm = hand
	_key = OmniLight3D.new()
	add_child(_key)
	_key.light_color = Color("ffc27a")
	_key.omni_range = 4.0
	_key.light_energy = 0.55
	var face: FacePerformer = FacePerformer.of(_figure)
	if face != null:
		face.set_mood(&"worried", 1.0, 0.3)
	watch(0.0)
	_view.make_current()


## The close shot, drawing back from the lamp as [param t] goes from 0 to 1.
func watch(t: float) -> void:
	var stand: Vector3 = _clem.global_position
	_lamp.global_position = _palm.to_global(_grip) + Vector3.UP * 0.28
	var back: float = smoothstep(0.0, 1.0, t)
	_view.global_position = stand + Vector3(1.55, 0.7, -1.7).lerp(Vector3(2.5, 0.55, -2.9), back)
	_view.look_at(stand + Vector3.UP * lerpf(1.35, 1.3, back))
	_view.fov = 36.0
	_key.global_position = _view.global_position.lerp(stand + Vector3.UP, 0.45)


func from_the_boat() -> void:
	_far.show()
	for part: Node in [_clem, _lamp, _key]:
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
