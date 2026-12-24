class_name StoreyLights
extends Node3D
## Puts out the lights of the floor the eye is not on, in a two-storey house.
##
## Every shadowed light redraws its shadow each frame when anything moves within
## its reach, so a lit upper floor costs the kitchen below it a great deal even
## when none of its light can be seen from there. While the camera is clearly on
## one floor, the lights listed for the other floor are put out. On the stairs,
## whenever the opening the stairs climb through is in view, outside the house
## or while the house is hidden, those lights are left as they were. Only list a
## light whose glow cannot be seen from the other floor: putting one out is a cut,
## not a fade.
##
## A light shut away from the stairs (a lamp in a bedroom) can't be seen from the
## other floor even through that opening. Listed as never seen from there, it is
## put out for as long as the eye is on the other floor.
##
## Lights are put out with their distance fade (a light faded to nothing draws
## neither light nor shadow), so scripts that switch them on and off or flicker
## their energy keep working. Their own fade settings are put back afterwards.
##
## While the house is shown it also gives the lamps' shadows room of their own. Lamps
## share one shadow map, cut by default into a few large places and many small ones, and
## which lamp has which depends on the view. With as many shadowed lamps as a house has,
## they took places from each other as the camera turned, and every shadow in the room
## shifted. Here every place is the same size and there are enough for all of them.

## Where the eye is, as far as the lights are concerned.
enum Storey { ALL_LIT, DOWNSTAIRS, UPSTAIRS }

## How far a faded-out light reaches. Any small number culls it at once.
const _OUT_LENGTH: float = 0.01
## Half the thickness of the opening in the upper floor, in metres.
const _OPENING_HALF: float = 0.2
## How much wider than the camera's own view the opening is looked for, so a
## camera turning or cutting towards it never sees it before the lights are back.
const _VIEW_WIDENING: float = 1.1
## A small turn at the stairwell edge can alternate between floors every frame.
## Restore lights immediately, but require a steady view before culling again.
const _CLEAR_FRAMES: int = 6
## The lamps' shadow map while the house is shown, in pixels a side, at the High shadow
## setting and below it (or with the lamps' shadows off). High keeps the largest size a lamp could have had before.
const SHADOW_MAP: int = 8192
const LOWER_SHADOW_MAP: int = 4096
## Each quarter of the map is cut into this many places, all the same size.
const _SHADOW_PLACES: Viewport.PositionalShadowAtlasQuadrantSubdiv = \
		Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_16

## The inside of the house, in this node's space. Outside it every light stays lit.
@export var house_bounds: AABB = AABB(Vector3(-4.5, -0.5, -4.5), Vector3(9.0, 8.0, 9.0))
## The stairs and the open stairwell, in this node's space. Every light stays lit
## with the eye in it.
@export var stairwell: AABB = AABB(Vector3(-4.5, -0.5, -3.6), Vector3(2.55, 8.0, 8.2))
## The hole in the upper floor that the stairs climb through, seen from above in
## this node's space (x across, y along z). Every light stays lit while any of it
## is in view.
@export var opening: Rect2 = Rect2(-4.3, -1.2, 1.85, 3.7)
## The height of the upper floor, in this node's space.
@export var floor_height: float = 3.6
## How far above or below the floor the eye must be before a floor counts as left.
@export var margin: float = 0.6
## Frames to keep every light lit after the house appears, so the reflection
## probes, which draw once, see the house fully lit.
@export var settle_frames: int = 30
## Put out while the eye is downstairs: upper-floor lights unseen from the kitchen.
@export var upstairs_only: Array[Light3D] = []
## Put out while the eye is upstairs: kitchen lights unseen from the upper floor.
@export var downstairs_only: Array[Light3D] = []
## Put out while the eye is downstairs, whether or not the opening is in view.
@export var never_seen_from_downstairs: Array[Light3D] = []
## Put out while the eye is upstairs, whether or not the opening is in view.
@export var never_seen_from_upstairs: Array[Light3D] = []

var _storey: Storey = Storey.ALL_LIT
## The floor the eye is on, whatever it can see from there.
var _eye_floor: Storey = Storey.ALL_LIT
var _settle_left: int = 0
var _clear_left: int = 0
var _was_visible: bool = false
## Each light put out, by instance id: its own fade settings, to put back.
var _saved: Dictionary[int, SavedFade] = {}
## The view whose lamp shadow map was changed, and how it was, to put back.
var _roomy: Viewport
var _own_map: int = 0
var _own_places: Array[Viewport.PositionalShadowAtlasQuadrantSubdiv] = []


func _ready() -> void:
	# Late in the frame, after cameras and cutscenes have moved.
	process_priority = 1000


func _process(_delta: float) -> void:
	var shown: bool = is_visible_in_tree()
	_make_room(shown)
	if shown and not _was_visible:
		_settle_left = settle_frames
		_clear_left = 0
	_was_visible = shown
	var wanted: Storey = Storey.ALL_LIT
	var eye_floor: Storey = Storey.ALL_LIT
	if shown and _settle_left <= 0:
		var camera: Camera3D = get_viewport().get_camera_3d()
		if camera != null:
			eye_floor = storey_at(to_local(camera.global_position))
			wanted = storey_seen(camera)
		if wanted == Storey.ALL_LIT:
			_clear_left = _CLEAR_FRAMES
		elif _clear_left > 0:
			_clear_left -= 1
			wanted = Storey.ALL_LIT
	_settle_left = maxi(_settle_left - 1, 0)
	set_storey(wanted, eye_floor)


func _exit_tree() -> void:
	set_storey(Storey.ALL_LIT)
	_make_room(false)


## Which floor a point in this node's space belongs to.
func storey_at(local: Vector3) -> Storey:
	if not house_bounds.has_point(local) or stairwell.has_point(local):
		return Storey.ALL_LIT
	if local.y < floor_height - margin:
		return Storey.DOWNSTAIRS
	if local.y > floor_height + margin:
		return Storey.UPSTAIRS
	return Storey.ALL_LIT


## Which floor a camera sees: its own, unless the opening in the upper floor is in view.
func storey_seen(camera: Camera3D) -> Storey:
	var at_eye: Storey = storey_at(to_local(camera.global_position))
	if at_eye != Storey.ALL_LIT and opening_in_view(camera):
		return Storey.ALL_LIT
	return at_eye


## Whether any of the opening in the upper floor lies within a
## camera's view, a little widened. Walls are not counted, so this errs towards
## keeping lights lit. It reads the camera's transform as it is now, not as it
## was last drawn.
func opening_in_view(camera: Camera3D) -> bool:
	if camera.projection != Camera3D.PROJECTION_PERSPECTIVE:
		return true
	var size: Vector2 = camera.get_viewport().get_visible_rect().size
	var aspect: float = size.x / maxf(size.y, 1.0)
	var tan_half: float = tan(deg_to_rad(camera.fov) * 0.5)
	var tan_up: float = tan_half
	var tan_side: float = tan_half * aspect
	if camera.keep_aspect == Camera3D.KEEP_WIDTH:
		tan_side = tan_half
		tan_up = tan_half / aspect
	tan_up *= _VIEW_WIDENING
	tan_side *= _VIEW_WIDENING
	var to_eye: Transform3D = camera.global_transform.affine_inverse() * global_transform
	var corners: Array[Vector3] = []
	for corner: int in 8:
		var x: float = opening.position.x if corner & 1 == 0 else opening.end.x
		var y: float = floor_height + (_OPENING_HALF if corner & 2 == 0 else -_OPENING_HALF)
		var z: float = opening.position.y if corner & 4 == 0 else opening.end.y
		corners.append(to_eye * Vector3(x, y, z))
	# In the camera's space it looks down -z: a corner is in view when its depth
	# lies between near and far and it is within the sides at that depth. The
	# opening is out of view only if every corner is beyond the same side.
	var beyond: Array[Callable] = [
		func(p: Vector3) -> bool: return -p.z < camera.near,
		func(p: Vector3) -> bool: return -p.z > camera.far,
		func(p: Vector3) -> bool: return p.x > -p.z * tan_side,
		func(p: Vector3) -> bool: return p.x < p.z * tan_side,
		func(p: Vector3) -> bool: return p.y > -p.z * tan_up,
		func(p: Vector3) -> bool: return p.y < p.z * tan_up,
	]
	for side: Callable in beyond:
		var all_beyond: bool = true
		for point: Vector3 in corners:
			if not side.call(point):
				all_beyond = false
				break
		if all_beyond:
			return false
	return true


## The floor the lights are set for now.
func storey() -> Storey:
	return _storey


## Sets the lights for a floor: the other floor's lists are put out, the rest restored.
## [param eye_floor] is where the eye is, for the lights that can never be seen from there.
func set_storey(wanted: Storey, eye_floor: Storey = wanted) -> void:
	if wanted == _storey and eye_floor == _eye_floor:
		return
	_storey = wanted
	_eye_floor = eye_floor
	var out: Array[Light3D] = []
	if wanted == Storey.DOWNSTAIRS:
		out.append_array(upstairs_only)
	elif wanted == Storey.UPSTAIRS:
		out.append_array(downstairs_only)
	if eye_floor == Storey.DOWNSTAIRS:
		out.append_array(never_seen_from_downstairs)
	elif eye_floor == Storey.UPSTAIRS:
		out.append_array(never_seen_from_upstairs)
	for light: Light3D in upstairs_only + downstairs_only \
			+ never_seen_from_downstairs + never_seen_from_upstairs:
		if not is_instance_valid(light):
			continue
		if light in out:
			_put_out(light)
		else:
			_restore(light)


# Gives the view's lamp shadow map its even places while the house is shown, and its own
# back afterwards. The size follows the shadow setting, which can change while indoors.
func _make_room(shown: bool) -> void:
	if not shown:
		if is_instance_valid(_roomy):
			_roomy.positional_shadow_atlas_size = _own_map
			for quarter: int in 4:
				_roomy.set_positional_shadow_atlas_quadrant_subdiv(quarter, _own_places[quarter])
		_roomy = null
		return
	if _roomy == null:
		_roomy = get_viewport()
		_own_map = _roomy.positional_shadow_atlas_size
		_own_places.clear()
		for quarter: int in 4:
			_own_places.append(_roomy.get_positional_shadow_atlas_quadrant_subdiv(quarter))
			_roomy.set_positional_shadow_atlas_quadrant_subdiv(quarter, _SHADOW_PLACES)
	var full: bool = GameSettings.shadow_level() == 0 and GameSettings.lamp_shadows()
	var wanted: int = SHADOW_MAP if full else LOWER_SHADOW_MAP
	if _roomy.positional_shadow_atlas_size != wanted:
		_roomy.positional_shadow_atlas_size = wanted


func _put_out(light: Light3D) -> void:
	var id: int = light.get_instance_id()
	if _saved.has(id):
		return
	_saved[id] = SavedFade.new(light)
	light.distance_fade_enabled = true
	light.distance_fade_begin = 0.0
	light.distance_fade_length = _OUT_LENGTH
	light.distance_fade_shadow = 0.0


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
