@tool
class_name CreatureDetail
extends SkeletonModifier3D
## The small living movements of one of the creature folk (#1146): ears that follow their
## feelings and flick now and then, and whiskers that trail behind a turning head. It
## does nothing for a body without ear bones.
##
## Kept small on purpose: a face is what the player should be reading. It also thins the
## coat of somebody far away, where the layers would be finer than a pixel.

const EARS: Array[StringName] = [&"LeftEar", &"RightEar"]
## How each mood carries the ears, in degrees: x tips them back (negative is forwards),
## y lets them sink.
const CARRIAGE: Dictionary[StringName, Vector2] = {
	&"joy": Vector2(4.0, -3.0),
	&"fun": Vector2(2.0, -2.0),
	&"sorrow": Vector2(19.0, 26.0),
	&"angry": Vector2(28.0, 8.0),
	&"surprised": Vector2(-11.0, -7.0),
}
## Seconds an ear takes to come round to a new feeling, and that a flick lasts.
const SETTLE_SECONDS: float = 0.22
const FLICK_SECONDS: float = 0.26
const FLICK_DEGREES: float = 11.0
## The least and the most seconds between flicks.
const FLICK_EVERY: Vector2 = Vector2(5.0, 13.0)
## How far whisker tips trail, in metres for each metre a second, and the furthest they go.
const TRAIL: float = 0.012
const TRAIL_MOST: float = 0.007
## Where the whiskers grow, from the head bone, for how fast they are carried round.
const MUZZLE: Vector3 = Vector3(0.0, 0.02, 0.10)

## How far below level a head at rest looks, in degrees, and the most a raised chin is
## brought down to get there. The walks and idles are made for people,
## who carry their chins a little high: on a muzzle that looks haughty.
const CHIN_REST: float = 4.0
const CHIN_DOWN: float = 14.0
## Between these many degrees of lift she is looking up on purpose, and is let be.
const CHIN_LOOKS_UP: Vector2 = Vector2(18.0, 32.0)
## How tall the camera's view is where they stand, in metres, up to which the coat is
## drawn with this share of its layers. Beyond the last, only the painted undercoat.
const COAT_SHARES: Array[Vector2] = [Vector2(2.4, 1.0), Vector2(5.0, 0.55), Vector2(10.0, 0.22)]
## How much further than that the view must go before a layer is dropped, so somebody
## standing on the line doesn't flicker.
const COAT_SLACK: float = 1.1

## Whose feelings the ears follow. None leaves only the flicks.
var face: ShapeFace = null
## Every mesh that has whiskers.
var whiskers: Array[MeshInstance3D] = []

var _coats: Array[ShaderMaterial] = []
var _grown: Array[Array] = []
var _share: float = 1.0
var _chance: RandomNumberGenerator = RandomNumberGenerator.new()
var _carried: Vector2 = Vector2.ZERO
var _next_flick: float = 3.0
var _flick_left: float = 0.0
var _flicking: int = 0
var _was_at: Vector3 = Vector3.INF
var _sway: Vector3 = Vector3.ZERO


## Whether [param skeleton] is a body this can bring to life.
static func suits(skeleton: Skeleton3D) -> bool:
	return skeleton != null and skeleton.find_bone(EARS[0]) >= 0


## Where the ears are carried for [param weights], the moods of a [ShapeFace].
static func carriage(weights: Dictionary[StringName, float]) -> Vector2:
	var sum: Vector2 = Vector2.ZERO
	for mood: StringName in weights:
		if CARRIAGE.has(mood):
			sum += CARRIAGE[mood] * weights[mood]
	return sum


## How far to tip down a head that looks along [param ahead] (up is up), in degrees: all of a
## small lift, and nothing of somebody gazing at the sky.
static func chin_drop(ahead: Vector3) -> float:
	var lift: float = rad_to_deg(asin(clampf(ahead.normalized().y, -1.0, 1.0)))
	return clampf(lift + CHIN_REST, 0.0, CHIN_DOWN) \
			* (1.0 - smoothstep(CHIN_LOOKS_UP.x, CHIN_LOOKS_UP.y, lift))


## How much of a coat to draw when the view is [param tall] metres high at whoever wears it
## and [param now] is what is drawn already.
static func coat_share(tall: float, now: float) -> float:
	for step: Vector2 in COAT_SHARES:
		if tall <= step.x * (COAT_SLACK if now >= step.y else 1.0):
			return step.y
	return 0.0


## Thins [param coat] with distance from now on.
func look_after(coat: ShaderMaterial) -> void:
	_coats.append(coat)
	_grown.append(FurredStyle.layers_of(coat))


func _process(_delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	if camera == null or _coats.is_empty() or Engine.is_editor_hint():
		return
	var skeleton: Skeleton3D = get_skeleton()
	if skeleton == null:
		return
	var far: float = camera.global_position.distance_to(skeleton.global_position + Vector3.UP)
	var share: float = coat_share(2.0 * far * tan(deg_to_rad(camera.fov) * 0.5), _share)
	if is_equal_approx(share, _share):
		return
	_share = share
	for i: int in _coats.size():
		var grown: Array[ShaderMaterial] = []
		grown.assign(_grown[i])
		FurredStyle.thin(_coats[i], grown, roundi(grown.size() * share))


func _process_modification_with_delta(delta: float) -> void:
	var skeleton: Skeleton3D = get_skeleton()
	if skeleton == null or not suits(skeleton):
		return
	_level_chin(skeleton)
	var wanted: Vector2 = carriage(face.weights) if is_instance_valid(face) else Vector2.ZERO
	_carried = _carried.lerp(wanted, 1.0 - exp(-delta / SETTLE_SECONDS))
	_flick(delta)
	for i: int in EARS.size():
		_turn_ear(skeleton, i)
	_trail(skeleton, delta)


func _level_chin(skeleton: Skeleton3D) -> void:
	var head: int = skeleton.get_bone_parent(skeleton.find_bone(EARS[0]))
	var above: int = skeleton.get_bone_parent(head) if head >= 0 else -1
	if above < 0:
		return
	var pose: Basis = skeleton.get_bone_global_pose(head).basis.orthonormalized()
	var turned: Basis = pose * skeleton.get_bone_global_rest(head).basis.orthonormalized().inverse()
	var ahead: Vector3 = turned * Vector3.BACK
	var side: Vector3 = ahead.cross(Vector3.UP)
	if side.length() < 0.1:
		return
	var tipped: Basis = Basis(side.normalized(), -deg_to_rad(chin_drop(ahead))) * pose
	var neck: Basis = skeleton.get_bone_global_pose(above).basis.orthonormalized()
	skeleton.set_bone_pose_rotation(head, (neck.inverse() * tipped).get_rotation_quaternion())


func _flick(delta: float) -> void:
	_flick_left = maxf(_flick_left - delta, 0.0)
	_next_flick -= delta
	if _next_flick <= 0.0:
		_next_flick = _chance.randf_range(FLICK_EVERY.x, FLICK_EVERY.y)
		_flick_left = FLICK_SECONDS
		_flicking = _chance.randi_range(0, EARS.size() - 1)


func _turn_ear(skeleton: Skeleton3D, which: int) -> void:
	var ear: int = skeleton.find_bone(EARS[which])
	if ear < 0:
		return
	var side: float = 1.0 if which == 0 else -1.0
	var back: float = _carried.x
	if which == _flicking and _flick_left > 0.0:
		back += FLICK_DEGREES * sin(PI * _flick_left / FLICK_SECONDS)
	# Said in the body's own directions (up, and the way it faces), then in the head's.
	var turn: Quaternion = Quaternion(Vector3.UP, deg_to_rad(back) * side) \
			* Quaternion(Vector3.BACK, -deg_to_rad(_carried.y) * side)
	var head: Quaternion = skeleton.get_bone_global_rest(skeleton.get_bone_parent(ear)) \
			.basis.get_rotation_quaternion()
	var rest: Quaternion = skeleton.get_bone_rest(ear).basis.get_rotation_quaternion()
	skeleton.set_bone_pose_rotation(ear, head.inverse() * turn * head * rest)


func _trail(skeleton: Skeleton3D, delta: float) -> void:
	var head: int = skeleton.get_bone_parent(skeleton.find_bone(EARS[0]))
	if whiskers.is_empty() or head < 0 or delta <= 0.0:
		return
	var pose: Transform3D = skeleton.global_transform * skeleton.get_bone_global_pose(head)
	var turned: Basis = pose.basis * skeleton.get_bone_global_rest(head).basis.inverse()
	var at: Vector3 = pose.origin + turned * MUZZLE
	var speed: Vector3 = Vector3.ZERO
	if _was_at != Vector3.INF and at.distance_to(_was_at) < HairSprings.JUMP_METRES:
		speed = (at - _was_at) / delta
	_was_at = at
	var wanted: Vector3 = (turned.inverse() * -speed * TRAIL).limit_length(TRAIL_MOST)
	_sway = _sway.lerp(wanted, 1.0 - exp(-delta / 0.07))
	for mesh: MeshInstance3D in whiskers:
		if is_instance_valid(mesh):
			mesh.set_instance_shader_parameter(&"sway", _sway)
