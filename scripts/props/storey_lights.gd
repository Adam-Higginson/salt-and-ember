class_name StoreyLights
extends Node3D
## Puts out the lights of the floor the eye is not on, in a two-storey house.
##
## Every shadowed light redraws its shadow each frame when anything moves within
## its reach, so a lit upper floor costs the kitchen below it a great deal even
## when none of its light can be seen from there. While the camera is clearly on
## one floor and looking along it, the lights listed for the other floor are put
## out; on the stairs, in the stairwell, looking up or down the stairs, outside
## the house or while the house is hidden, every light is left as it was. Only list a light whose glow cannot be seen from the other
## floor: putting one out is a cut, not a fade.
##
## Lights are put out with their distance fade (a light faded to nothing draws
## neither light nor shadow), so scripts that switch them on and off or flicker
## their energy keep working. Their own fade settings are put back afterwards.

## Where the eye is, as far as the lights are concerned.
enum Storey { ALL_LIT, DOWNSTAIRS, UPSTAIRS }

## How far a faded-out light reaches. Any small number culls it at once.
const _OUT_LENGTH: float = 0.01
## How far apart, in metres, the points checked along the camera's view are.
const _LOOK_STEP: float = 0.5

## The inside of the house, in this node's space. Outside it every light stays lit.
@export var house_bounds: AABB = AABB(Vector3(-4.5, -0.5, -4.5), Vector3(9.0, 8.0, 9.0))
## The stairs and the open stairwell, in this node's space: every light stays lit there.
@export var stairwell: AABB = AABB(Vector3(-4.5, -0.5, -3.6), Vector3(2.55, 8.0, 8.2))
## The height of the upper floor, in this node's space.
@export var floor_height: float = 3.6
## How far above or below the floor the eye must be before a floor counts as left.
@export var margin: float = 0.6
## How far ahead of the camera to look for the other floor or the stairwell.
@export var look_reach: float = 6.0
## Frames to keep every light lit after the house appears, so the reflection
## probes, which draw once, see the house fully lit.
@export var settle_frames: int = 30
## Put out while the eye is downstairs: upper-floor lights unseen from the kitchen.
@export var upstairs_only: Array[Light3D] = []
## Put out while the eye is upstairs: kitchen lights unseen from the upper floor.
@export var downstairs_only: Array[Light3D] = []

var _storey: Storey = Storey.ALL_LIT
var _settle_left: int = 0
var _was_visible: bool = false
## Each light put out, by instance id: its own fade settings, to put back.
var _saved: Dictionary[int, SavedFade] = {}


func _process(_delta: float) -> void:
	var shown: bool = is_visible_in_tree()
	if shown and not _was_visible:
		_settle_left = settle_frames
	_was_visible = shown
	var wanted: Storey = Storey.ALL_LIT
	if shown and _settle_left <= 0:
		var camera: Camera3D = get_viewport().get_camera_3d()
		if camera != null:
			wanted = storey_at(to_local(camera.global_position))
	_settle_left = maxi(_settle_left - 1, 0)
	set_storey(wanted)


func _exit_tree() -> void:
	set_storey(Storey.ALL_LIT)


## Which floor a point in this node's space belongs to.
func storey_at(local: Vector3) -> Storey:
	if not house_bounds.has_point(local) or stairwell.has_point(local):
		return Storey.ALL_LIT
	if local.y < floor_height - margin:
		return Storey.DOWNSTAIRS
	if local.y > floor_height + margin:
		return Storey.UPSTAIRS
	return Storey.ALL_LIT


## Which floor the eye at [param eye] sees while looking towards [param target],
## both in this node's space. The upper floor blocks the view except over the
## stairwell: a view that reaches the stairwell, or passes up or down through it,
## keeps every light lit.
func storey_seen(eye: Vector3, target: Vector3) -> Storey:
	var at_eye: Storey = storey_at(eye)
	if at_eye == Storey.ALL_LIT:
		return at_eye
	var end: Vector3 = target
	var rise: float = target.y - eye.y
	if not is_zero_approx(rise):
		var through: float = (floor_height - eye.y) / rise
		if through >= 0.0 and through <= 1.0:
			end = eye.lerp(target, through)
			if _over_stairwell(end):
				return Storey.ALL_LIT
	var steps: int = maxi(ceili(eye.distance_to(end) / _LOOK_STEP), 1)
	for i: int in range(1, steps + 1):
		if stairwell.has_point(eye.lerp(end, float(i) / steps)):
			return Storey.ALL_LIT
	return at_eye


## The floor the lights are set for now.
func storey() -> Storey:
	return _storey


## Sets the lights for a floor: the other floor's list is put out, the rest restored.
func set_storey(wanted: Storey) -> void:
	if wanted == _storey:
		return
	_storey = wanted
	var out: Array[Light3D] = []
	if wanted == Storey.DOWNSTAIRS:
		out = upstairs_only
	elif wanted == Storey.UPSTAIRS:
		out = downstairs_only
	for light: Light3D in upstairs_only + downstairs_only:
		if not is_instance_valid(light):
			continue
		if light in out:
			_put_out(light)
		else:
			_restore(light)


func _put_out(light: Light3D) -> void:
	var id: int = light.get_instance_id()
	if _saved.has(id):
		return
	_saved[id] = SavedFade.new(light)
	light.distance_fade_enabled = true
	light.distance_fade_begin = 0.0
	light.distance_fade_length = _OUT_LENGTH
	light.distance_fade_shadow = 0.0


func _over_stairwell(point: Vector3) -> bool:
	return stairwell.has_point(Vector3(point.x, stairwell.get_center().y, point.z))


func _restore(light: Light3D) -> void:
	var id: int = light.get_instance_id()
	if not _saved.has(id):
		return
	var own: SavedFade = _saved[id]
	_saved.erase(id)
	own.put_back(light)


## A light's own distance fade, kept while it is put out.
class SavedFade:
	var enabled: bool
	var begin: float
	var length: float
	var shadow: float


	func _init(light: Light3D) -> void:
		enabled = light.distance_fade_enabled
		begin = light.distance_fade_begin
		length = light.distance_fade_length
		shadow = light.distance_fade_shadow


	func put_back(light: Light3D) -> void:
		light.distance_fade_enabled = enabled
		light.distance_fade_begin = begin
		light.distance_fade_length = length
		light.distance_fade_shadow = shadow
