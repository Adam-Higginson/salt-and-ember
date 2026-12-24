class_name StoreyLights
extends Node3D
## Looks after the lamps in a two-storey house: puts out the ones shut away on the
## other floor, and gives all their shadows room.
##
## Every shadowed light redraws its shadow each frame when anything moves within
## its reach, so a lit upper floor costs the kitchen below it a great deal even
## when none of its light can be seen from there. While the camera is on one floor,
## the lights listed for the other are put out. On the stairs, outside the house or
## while it is hidden, they are left as they were.
##
## Only list a light that can't be seen from anywhere on the other floor, up or down
## the stairs included: putting one out is a cut, not a fade. The landing lantern once
## went out whenever the stairwell left the view, and the wall it lights beside the
## kitchen stairs flashed as the player turned.
##
## Lights are put out with their distance fade (a light faded to nothing draws
## neither light nor shadow), so scripts that switch them on and off or flicker
## their energy keep working. Their own fade settings are put back afterwards.
##
## Lamps share one shadow map, cut by default into a few large places and many small
## ones, and which lamp has which depends on the view. With as many shadowed lamps as
## a house has, they took places from each other as the camera turned, and every shadow
## in the room shifted. While the house is shown every place is the same size, and there
## are enough for all of them.

## Where the eye is, as far as the lights are concerned.
enum Storey { ALL_LIT, DOWNSTAIRS, UPSTAIRS }

## How far a faded-out light reaches. Any small number culls it at once.
const _OUT_LENGTH: float = 0.01
## The lamps' shadow map while the house is shown, in pixels a side, at the High shadow
## setting. Each place is as large as the largest a lamp could have had before.
const SHADOW_MAP: int = 8192
## The same below High, or with the lamps' shadows off.
const LOWER_SHADOW_MAP: int = 4096
## Each quarter of the map is cut into this many places, all the same size.
const _SHADOW_PLACES: Viewport.PositionalShadowAtlasQuadrantSubdiv = \
		Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_16

## The inside of the house, in this node's space. Outside it every light stays lit.
@export var house_bounds: AABB = AABB(Vector3(-4.5, -0.5, -4.5), Vector3(9.0, 8.0, 9.0))
## The stairs and the open stairwell, in this node's space. Every light stays lit
## with the eye in it.
@export var stairwell: AABB = AABB(Vector3(-4.5, -0.5, -3.6), Vector3(2.55, 8.0, 8.2))
## The height of the upper floor, in this node's space.
@export var floor_height: float = 3.6
## How far above or below the floor the eye must be before a floor counts as left.
@export var margin: float = 0.6
## Frames to keep every light lit after the house appears, so the reflection
## probes, which draw once, see the house fully lit.
@export var settle_frames: int = 30
## Put out while the eye is downstairs: lamps upstairs that can't be seen from there.
@export var never_seen_from_downstairs: Array[Light3D] = []
## Put out while the eye is upstairs: lamps downstairs that can't be seen from there.
@export var never_seen_from_upstairs: Array[Light3D] = []

var _storey: Storey = Storey.ALL_LIT
var _settle_left: int = 0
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
	_was_visible = shown
	var eye_floor: Storey = Storey.ALL_LIT
	if shown and _settle_left <= 0:
		var camera: Camera3D = get_viewport().get_camera_3d()
		if camera != null:
			eye_floor = storey_at(to_local(camera.global_position))
	_settle_left = maxi(_settle_left - 1, 0)
	set_storey(eye_floor)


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


## The floor the lights are set for now.
func storey() -> Storey:
	return _storey


## Sets the lights for an eye on [param eye_floor]: the lamps it can never see from
## there are put out, the rest restored.
func set_storey(eye_floor: Storey) -> void:
	if eye_floor == _storey:
		return
	_storey = eye_floor
	var out: Array[Light3D] = []
	if eye_floor == Storey.DOWNSTAIRS:
		out = never_seen_from_downstairs
	elif eye_floor == Storey.UPSTAIRS:
		out = never_seen_from_upstairs
	for light: Light3D in never_seen_from_downstairs + never_seen_from_upstairs:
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
