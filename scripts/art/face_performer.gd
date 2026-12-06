class_name FacePerformer
extends Node
## What every kind of face answers to (#415): a mood by name and how strongly,
## where the eyes look, and a blink. [FaceRig] (painted faces) and
## [ShapeFace] (blend-shape faces) both extend this, so a cutscene's
## [code]@mood[/code], [code]@gaze[/code] and [code]@blink[/code] and the
## rehearsal room treat any character the same. A face that lacks something
## does the nearest thing, or nothing: [method set_mood] says which it was.

## Where the eyes look when they are asked to look at things: how far they
## can turn from the face, in degrees, for the faces that turn eye bones.
const EYE_ASIDE_DEGREES: float = 22.0
const EYE_UP_DEGREES: float = 12.0

## How far aside and up or down a painted face's eyes can look, in radians:
## beyond this the head has to turn.
const GAZE_ASIDE: float = 0.6
const GAZE_UP: float = 0.42

## The character whose face it is.
@export var model: CharacterModel


## Which kind of face this is.
func kind() -> FaceMoods.Kind:
	return FaceMoods.Kind.SHAPES


## Wears [param called] (a word from [constant FaceMoods.NAMES], or
## [constant FaceMoods.AUTO]) at [param intensity] (0 to 1), arriving over
## [param seconds] (the face's usual time if negative). Others fade out.
## Returns how well this face could: [enum FaceMoods.Support].
func set_mood(_called: StringName, _intensity: float = 1.0, _seconds: float = -1.0) \
		-> FaceMoods.Support:
	return FaceMoods.Support.NONE


## Looks at [param target] and keeps looking as it moves, the eyes arriving
## over [param seconds].
func gaze_at(_target: Node3D, _seconds: float = -1.0) -> void:
	pass


## Looks straight ahead.
func gaze_ahead(_seconds: float = -1.0) -> void:
	pass


## Blinks once, now.
func blink() -> void:
	pass


## Hands the face back to itself: no mood held, the eyes free again.
func release() -> void:
	set_mood(StringName(FaceMoods.AUTO), 0.0, 0.2)


## The face of [param actor]: the first performer in it or under it, or null.
static func of(actor: Node) -> FacePerformer:
	if actor == null:
		return null
	var direct: FacePerformer = actor as FacePerformer
	if direct != null:
		return direct
	for node: Node in actor.find_children("*", "", true, false):
		var found: FacePerformer = node as FacePerformer
		if found != null:
			return found
	return null


## Where to look to meet [param target]'s eyes: a mark exactly where it is, a
## person at their head (the head bone, or head height above their feet), any
## other thing exactly where it is.
static func look_point(target: Node3D) -> Vector3:
	if target is Marker3D:
		return target.global_position
	for node: Node in target.find_children("*", "Skeleton3D", true, false):
		var rig: Skeleton3D = node as Skeleton3D
		var head: int = rig.find_bone(&"Head")
		if head >= 0:
			return rig.to_global(rig.get_bone_global_pose(head).origin) \
					+ Vector3(0.0, 0.07, 0.0) * rig.global_basis.get_scale().y
	# A person whose model has no head bone: head height above their feet.
	# Anything else (a prop, a marker's stand-in) is looked at where it is.
	if target is PhysicsBody3D:
		return target.global_position + Vector3(0.0, 1.5, 0.0)
	return target.global_position


## Where [param point] (in the world) is from [param model]'s eyes, as the
## gaze it takes: x from -1 (the character's right) to 1 (its left), y from
## -1 (up) to 1 (down). Zero if the character has no head to look from.
static func gaze_towards(model: CharacterModel, point: Vector3) -> Vector2:
	if model == null or model.skeleton == null:
		return Vector2.ZERO
	var rig: Skeleton3D = model.skeleton
	var head: int = rig.find_bone(&"Head")
	if head < 0:
		return Vector2.ZERO
	# The face's own space: the skeleton's, turned as far as the head has
	# turned from its rest.
	var turned: Basis = rig.get_bone_global_pose(head).basis \
			* rig.get_bone_global_rest(head).basis.inverse()
	var face: Transform3D = rig.global_transform \
			* Transform3D(turned, rig.get_bone_global_pose(head).origin)
	return gaze_for(face.affine_inverse() * point)


## The gaze that looks along [param direction], given in the face's own
## space: +Z out of the face, +X to the character's left, +Y up. Each part
## stops at 1: the eyes turn only so far.
static func gaze_for(direction: Vector3) -> Vector2:
	if direction.length_squared() < 0.000001:
		return Vector2.ZERO
	var aside: float = atan2(direction.x, maxf(direction.z, 0.0001))
	var up: float = atan2(direction.y, Vector2(direction.x, direction.z).length())
	return Vector2(clampf(aside / GAZE_ASIDE, -1.0, 1.0), clampf(-up / GAZE_UP, -1.0, 1.0))
