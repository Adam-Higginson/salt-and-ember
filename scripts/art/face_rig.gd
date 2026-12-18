class_name FaceRig
extends FacePerformer
## Moves a whole character's face (#409): it blinks, looks at things, and
## wears expressions, each a weight that eases in and out, so a smile, a
## blink and a look can all be on at once. The face itself is paint (see
## [FaceSpec]); this only works out the numbers and hands them to the
## character's stylised material. Put one beside a [CharacterModel] that is
## drawn from the spec's model, point [member model] at it, and call
## [method express], [method blink] and [method look_at_point], or animate
## [member gaze] and the weights from a clip. Without the art it does
## nothing.

## The eyes shut and opened again.
signal blinked

## A blink: seconds to shut, to stay shut, and to open.
const BLINK_SHUT: float = 0.07
const BLINK_HELD: float = 0.04
const BLINK_OPEN: float = 0.14
## A change of gaze this big brings a blink with it, as people's do.
const BLINK_ON_SHIFT: float = 0.7
## How far the eyes wander when they have nothing to look at.
const WANDER: float = 0.12

## The face.
@export var spec: FaceSpec
## Blink now and then without being asked.
@export var blinks: bool = true
## Seconds between blinks: the least and the most.
@export var blink_every: Vector2 = Vector2(2.2, 5.5)
## Let the eyes drift a little while they look at nothing in particular.
@export var wanders: bool = true
## Something to keep looking at. Optional: without it the eyes look where
## [member gaze] says.
@export var look_target: Node3D
## Where the eyes look when there's no [member look_target]: x from -1 (the
## character's right) to 1 (its left), y from -1 (up) to 1 (down).
@export var gaze: Vector2 = Vector2.ZERO
## How shut the eyes are held, blinks apart: 0 open, 0.5 heavy-lidded, 1 shut.
@export_range(0.0, 1.0) var shut: float = 0.0
## Seconds an expression takes to come or go, unless [method express] says.
@export var expression_seconds: float = 0.3
## Seconds the eyes take to settle on a new place.
@export var gaze_seconds: float = 0.07
## Seeds the blinks and the wandering, so tests can repeat them.
@export var chance_seed: int = 0:
	set(value):
		chance_seed = value
		_chance.seed = value

## Each expression's weight now, in the spec's order.
var weights: PackedFloat32Array = PackedFloat32Array()
## How shut the upper lids are now (0 to 1), how far the lower lids have
## risen, and where the eyes are looking now.
var lid: float = 0.0
var squint: float = 0.0
var looking: Vector2 = Vector2.ZERO

var _wanted: PackedFloat32Array = PackedFloat32Array()
var _rates: PackedFloat32Array = PackedFloat32Array()
var _blink_at: float = -1.0
var _next_blink: float = 3.0
var _last_aim: Vector2 = Vector2.ZERO
var _wander: Vector2 = Vector2.ZERO
var _next_wander: float = 1.0
var _materials: Array[ShaderMaterial] = []
var _chance: RandomNumberGenerator = RandomNumberGenerator.new()
var _warned: bool = false
var _gaze_rate: float = -1.0


func _ready() -> void:
	_size_weights()
	# An authored seed wins.
	if Seeding.is_on() and chance_seed == 0:
		_chance.seed = Seeding.seed_for(self, &"face_rig")
	_next_blink = _chance.randf_range(blink_every.x, blink_every.y)


func _process(delta: float) -> void:
	advance(delta)
	_show()


## Starts an expression moving to [param weight] (0 off, 1 full), over
## [param seconds] (the usual [member expression_seconds] if negative).
## Others are left as they are: expressions add up.
func express(called: StringName, weight: float, seconds: float = -1.0) -> void:
	_size_weights()
	var which: int = spec.index_of(called) if spec != null else -1
	if which < 0:
		push_warning("FaceRig: no expression called %s" % called)
		return
	_wanted[which] = weight
	_rates[which] = seconds if seconds >= 0.0 else expression_seconds


## Starts every expression moving to nothing.
func relax(seconds: float = -1.0) -> void:
	_size_weights()
	for which: int in _wanted.size():
		_wanted[which] = 0.0
		_rates[which] = seconds if seconds >= 0.0 else expression_seconds


## A painted face.
func kind() -> FaceMoods.Kind:
	return FaceMoods.Kind.PAINT


## See [method FacePerformer.set_mood]: the mood's own expression at
## [param intensity] and every other one fading out. A mood the face has no
## expression like (anger) is left alone, and reported as NONE.
func set_mood(called: StringName, intensity: float = 1.0, seconds: float = -1.0) \
		-> FaceMoods.Support:
	var how: FaceMoods.Support = FaceMoods.support(FaceMoods.Kind.PAINT, called)
	if how == FaceMoods.Support.NONE or spec == null:
		return FaceMoods.Support.NONE
	_size_weights()
	var wanted: Dictionary = FaceMoods.target(FaceMoods.Kind.PAINT, called, intensity)
	for which: int in spec.expressions.size():
		var here: bool = StringName(spec.expressions[which]) == wanted["name"]
		_wanted[which] = wanted["weight"] if here else 0.0
		_rates[which] = seconds if seconds >= 0.0 else expression_seconds
	return how


## Looks at [param target] and goes on looking as it moves.
func gaze_at(target: Node3D, seconds: float = -1.0) -> void:
	look_target = target
	_gaze_rate = seconds


## Hands the face back: no expression held, the eyes free and settling as usual.
func release() -> void:
	relax(0.2)
	look_target = null
	gaze = Vector2.ZERO
	_gaze_rate = -1.0


## Looks straight ahead.
func gaze_ahead(seconds: float = -1.0) -> void:
	look_target = null
	gaze = Vector2.ZERO
	_gaze_rate = seconds


## Blinks once, now.
func blink() -> void:
	if _blink_at < 0.0:
		_blink_at = 0.0


## Moves everything on by [param delta] seconds: the expressions towards
## where they were sent, the blink, and the eyes towards what they look at.
func advance(delta: float) -> void:
	_size_weights()
	for which: int in weights.size():
		weights[which] = ease_towards(weights[which], _wanted[which], _rates[which], delta)
	# The blink.
	var blinking: float = 0.0
	if _blink_at >= 0.0:
		_blink_at += delta
		blinking = blink_amount(_blink_at)
		if _blink_at >= BLINK_SHUT + BLINK_HELD + BLINK_OPEN:
			_blink_at = -1.0
			blinked.emit()
	elif blinks:
		_next_blink -= delta
		if _next_blink <= 0.0:
			_next_blink = _chance.randf_range(blink_every.x, blink_every.y)
			_blink_at = 0.0
	# The eyes.
	var aim: Vector2 = gaze
	if look_target != null and is_instance_valid(look_target):
		aim = _gaze_at(look_point(look_target))
	if blinks and aim.distance_to(_last_aim) > BLINK_ON_SHIFT:
		blink()
	_last_aim = aim
	if wanders:
		_next_wander -= delta
		if _next_wander <= 0.0:
			_next_wander = _chance.randf_range(0.8, 2.6)
			_wander = Vector2(_chance.randf_range(-WANDER, WANDER),
					_chance.randf_range(-WANDER, WANDER) * 0.5)
		aim += _wander
	aim = aim.clamp(-Vector2.ONE, Vector2.ONE)
	var settle: float = gaze_seconds if _gaze_rate < 0.0 else _gaze_rate
	looking = Vector2(ease_towards(looking.x, aim.x, settle, delta),
			ease_towards(looking.y, aim.y, settle, delta))
	# The lids: the blink, and what the expressions ask of them.
	var asked: float = shut
	squint = 0.0
	if spec != null:
		for which: int in weights.size():
			if which < spec.lids.size():
				asked += weights[which] * spec.lids[which]
			if which < spec.squints.size():
				squint += weights[which] * spec.squints[which]
	asked = clampf(asked, 0.0, 1.0)
	lid = clampf(asked + (1.0 - asked) * blinking, 0.0, 1.0)
	squint = clampf(squint, 0.0, 1.0)


## Keeps the eyes on [param point] (in the world) for now: sets
## [member gaze] from where the head is at this moment.
func look_at_point(point: Vector3) -> void:
	gaze = _gaze_at(point)


## How shut the eyes are [param seconds] into a blink: quickly down, a
## moment shut, more slowly up.
static func blink_amount(seconds: float) -> float:
	if seconds <= 0.0:
		return 0.0
	if seconds < BLINK_SHUT:
		var down: float = seconds / BLINK_SHUT
		return down * down
	if seconds < BLINK_SHUT + BLINK_HELD:
		return 1.0
	var up: float = (seconds - BLINK_SHUT - BLINK_HELD) / BLINK_OPEN
	if up >= 1.0:
		return 0.0
	return 1.0 - smoothstep(0.0, 1.0, up)


## Whether [param mesh] carries a face plate's UVs (a second UV set).
static func has_plate(mesh: Mesh) -> bool:
	var arrays: ArrayMesh = mesh as ArrayMesh
	if arrays == null:
		return false
	for surface: int in arrays.get_surface_count():
		if arrays.surface_get_format(surface) & Mesh.ARRAY_FORMAT_TEX_UV2 != 0:
			return true
	return false


## [param from] moved towards [param to], most of the way there in
## [param seconds], whatever the frame rate.
static func ease_towards(from: float, to: float, seconds: float, delta: float) -> float:
	if seconds <= 0.0:
		return to
	return lerpf(to, from, exp(-3.0 * delta / seconds))


func _gaze_at(point: Vector3) -> Vector2:
	return gaze_towards(model, point)


func _size_weights() -> void:
	var count: int = spec.expressions.size() if spec != null else 0
	if weights.size() != count:
		weights.resize(count)
		_wanted.resize(count)
		_rates.resize(count)


# Hands the numbers to the character's materials, finding them again if the
# character has been dressed afresh.
func _show() -> void:
	if spec == null or model == null or not spec.has_art():
		return
	if _materials.is_empty() or not _still_worn():
		_find_materials()
	var moves: PackedVector2Array = spec.moves_for(weights)
	for material: ShaderMaterial in _materials:
		material.set_shader_parameter(&"face_moves", moves)
		material.set_shader_parameter(&"face_lid", lid)
		material.set_shader_parameter(&"face_squint", squint)
		material.set_shader_parameter(&"face_gaze", looking)


func _still_worn() -> bool:
	for mesh_node: MeshInstance3D in _body_meshes():
		for surface: int in mesh_node.mesh.get_surface_count():
			if not _materials.has(mesh_node.get_active_material(surface) as ShaderMaterial):
				return false
	return true


func _body_meshes() -> Array[MeshInstance3D]:
	var found: Array[MeshInstance3D] = []
	if model.skeleton == null:
		return found
	for child: Node in model.skeleton.get_children():
		var mesh_node: MeshInstance3D = child as MeshInstance3D
		if mesh_node != null and mesh_node.mesh != null \
				and not String(mesh_node.name).begins_with("Outfit_"):
			found.append(mesh_node)
	return found


func _find_materials() -> void:
	_materials.clear()
	for mesh_node: MeshInstance3D in _body_meshes():
		if not _warned and not has_plate(mesh_node.mesh):
			# The character is drawn from another model than the spec's (an
			# outfit with a model of its own, say): nothing would move.
			_warned = true
			push_warning("FaceRig: %s has no face plate UVs; is it the spec's model?"
					% mesh_node.mesh.resource_path)
		for surface: int in mesh_node.mesh.get_surface_count():
			var material: ShaderMaterial = mesh_node.get_active_material(surface) as ShaderMaterial
			if material != null and not _materials.has(material):
				spec.apply(material)
				_materials.append(material)
