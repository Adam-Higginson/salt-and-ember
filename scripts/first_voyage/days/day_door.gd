@tool
class_name DayDoor
extends Node3D
## A cottage door people go in and out by. The cottages are solid models with the door painted on,
## so while it is open a leaf swings over the painted one and a lit room shows behind it; shut,
## none of this is drawn. Put it at the foot of the doorway, +Z out of the house.
##
## Nell's has a real door and rooms: name her [member facade] and it swings that.

const LEAF: PackedScene = preload("res://scenes/prototype/dressing/nells_front_door.tscn")
const ROOM: Shader = preload("res://shaders/doorway_room.gdshader")
const OPEN: float = 1.95
const SWING_SECONDS: float = 0.7
## How bright the room is on the step, with the door wide and the lamps lit.
const SPILL: float = 1.3
## Only a walker's look for footing finds this layer, as with Nell's own steps.
const STEPS_LAYER: int = 1 << 31
## The leaf as it was made, in metres.
const LEAF_SIZE: Vector2 = Vector2(1.0, 2.1)

## How wide and high the way in is.
@export var opening: Vector2 = Vector2(1.08, 2.1)
## The way down from the sill, as (out, up) from it. The last is on the ground.
@export var steps: PackedVector2Array = PackedVector2Array()
## The colour the planks are painted.
@export var paint: Color = Color.WHITE
## How far in front of the wall the room is drawn, to cover what sticks out of the painted door.
@export var proud: float = 0.012
## A house with a door of its own, from the world.
@export var facade: String = ""
## Where the recorded latch is, if the art is here.
@export_file("*.ogg", "*.wav", "*.mp3") var latch: String = ""

## How lit the room behind is, 0 to 1.
var glow: float = 1.0

var _leaf: Node3D
var _room: MeshInstance3D
var _look: ShaderMaterial
var _spill: OmniLight3D
var _house: Node
var _swing: Tween
var _using: int = 0
var _sound: AudioStreamPlayer3D


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	_lay_steps()
	if not facade.is_empty():
		return
	_look = ShaderMaterial.new()
	_look.shader = ROOM
	var pane: QuadMesh = QuadMesh.new()
	pane.size = opening
	_room = MeshInstance3D.new()
	_room.mesh = pane
	_room.material_override = _look
	_room.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_look.set_shader_parameter(&"opening", opening)
	add_child(_room)
	_room.position = Vector3(0.0, opening.y * 0.5, proud)
	# Firelight on the step, for as long as the door is open.
	_spill = OmniLight3D.new()
	_spill.light_color = Color(1.0, 0.62, 0.3)
	_spill.light_energy = 0.0
	_spill.omni_range = 2.8
	_spill.light_volumetric_fog_energy = 0.0
	_spill.hide()
	add_child(_spill)
	_spill.position = Vector3(0.0, opening.y * 0.45, 0.45)
	_leaf = LEAF.instantiate() as Node3D
	add_child(_leaf)
	_leaf.position = Vector3(-opening.x * 0.5, 0.0, proud + 0.038)
	_leaf.scale = Vector3(opening.x / LEAF_SIZE.x, opening.y / LEAF_SIZE.y, 1.0)
	if paint != Color.WHITE:
		_paint_planks()
	_room.hide()
	_leaf.hide()


func setup(world: Node) -> void:
	if not facade.is_empty():
		_house = world.get_node_or_null(facade)
	if not latch.is_empty() and ResourceLoader.exists(latch):
		_sound = AudioStreamPlayer3D.new()
		_sound.stream = load(latch) as AudioStream
		_sound.bus = Ambience.BUS
		_sound.volume_db = -9.0
		_sound.unit_size = 4.0
		_sound.max_distance = 28.0
		add_child(_sound)


## Where somebody waits on the ground outside, and just past the sill where nobody sees them.
func outside() -> Vector3:
	var out: Vector2 = steps[-1] if not steps.is_empty() else Vector2(1.0, 0.0)
	return to_global(Vector3(0.0, out.y, out.x + 0.35))


func inside() -> Vector3:
	return to_global(Vector3(0.0, 0.0, -0.75))


## The way in, from outside: up each step, then over the sill.
func way_in() -> PackedVector3Array:
	var way: PackedVector3Array = PackedVector3Array([outside()])
	if not steps.is_empty():
		way.append(to_global(Vector3(0.0, steps[0].y, steps[0].x)))
	way.append(inside())
	return way


## Opens it for one more person. Every [method open] wants its own [method shut].
func open() -> void:
	_using += 1
	if _using == 1:
		_turn(true)


## The last one through shuts it.
func shut() -> void:
	_using = maxi(_using - 1, 0)
	if _using == 0:
		_turn(false)


func is_open() -> bool:
	return _using > 0


## Shut at once, with nobody in it: a time jumped to.
func slam() -> void:
	_using = 0
	if _swing != null:
		_swing.kill()
	if _house != null:
		_house.call(&"swing_door", false)
	elif _leaf != null:
		_leaf.rotation.y = 0.0
		_leaf.hide()
		_room.hide()
		_spill.hide()
		_spill.light_energy = 0.0


func _turn(wide: bool) -> void:
	if _sound != null:
		_sound.pitch_scale = randf_range(0.94, 1.06)
		_sound.play()
	if _house != null:
		_house.call(&"swing_door", wide)
		return
	if _leaf == null:
		return
	if _swing != null:
		_swing.kill()
	_look.set_shader_parameter(&"lit", glow)
	_leaf.show()
	_room.show()
	_spill.show()
	_swing = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_swing.tween_property(_leaf, ^"rotation:y", -OPEN if wide else 0.0, SWING_SECONDS)
	_swing.parallel().tween_property(_spill, ^"light_energy", SPILL * glow if wide else 0.0,
			SWING_SECONDS)
	if not wide:
		_swing.tween_callback(_leaf.hide)
		_swing.tween_callback(_room.hide)
		_swing.tween_callback(_spill.hide)


func _paint_planks() -> void:
	for node: Node in _leaf.find_children("*", "MeshInstance3D", true, false):
		var part: MeshInstance3D = node as MeshInstance3D
		if _leaf.get_node(^"Ring").is_ancestor_of(part) \
				or _leaf.get_node(^"RingPlate").is_ancestor_of(part) or part.mesh == null:
			continue
		for i: int in part.mesh.get_surface_count():
			var wood: BaseMaterial3D = part.get_active_material(i) as BaseMaterial3D
			if wood != null:
				wood = wood.duplicate() as BaseMaterial3D
				wood.albedo_color *= paint
				part.material_override = null
				part.set_surface_override_material(i, wood)


# The stone steps are only a picture on the model, with the ground well below. This is what
# somebody going in stands on.
func _lay_steps() -> void:
	if steps.is_empty():
		return
	var line: PackedVector2Array = PackedVector2Array([Vector2(-1.6, 0.0)])
	line.append_array(steps)
	var faces: PackedVector3Array = PackedVector3Array()
	var half: float = opening.x * 0.62
	for i: int in line.size() - 1:
		var a: Vector2 = line[i]
		var b: Vector2 = line[i + 1]
		var corners: PackedVector3Array = PackedVector3Array([Vector3(-half, a.y, a.x),
				Vector3(half, a.y, a.x), Vector3(half, b.y, b.x), Vector3(-half, b.y, b.x)])
		for corner: int in [0, 1, 2, 0, 2, 3]:
			faces.append(corners[corner])
	var slope: ConcavePolygonShape3D = ConcavePolygonShape3D.new()
	slope.backface_collision = true
	slope.set_faces(faces)
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.shape = slope
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "Underfoot"
	body.collision_layer = STEPS_LAYER
	body.collision_mask = 0
	body.add_to_group(GroundWalker.WALKABLE)
	body.add_child(shape)
	add_child(body)
