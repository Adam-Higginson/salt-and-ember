class_name WorkProps
extends Node3D
## Puts what somebody is working with in their hand, and back where it lies, in time with the clip:
## the spoon and its bowl, the crate, the netting needle. A child of a [Crewmate] with a [code]Model/Character[/code].
## What there is and when comes from a [WorkPropSet], made with the clips.
##
## Nothing here is gameplay. Without the clips (a clone with no art) nothing ever shows.

const PaintedProp := preload("res://scripts/art/painted_prop.gd")
## How long something takes to appear where it lies, or to go, in seconds: it isn't seen popping in.
const FADE: float = 0.45
const NEVER_MIND: float = 40.0

@export var props: WorkPropSet


## One thing, made the first time it's wanted.
class Thing:
	var is_made: bool = false
	var hand: BoneAttachment3D
	var in_hand: Node3D
	var lying: Node3D
	var seen: float = 0.0
	## Where they stood when it was put down.
	var laid: Transform3D


var _things: Array[Thing] = []
var _skeleton: Skeleton3D

@onready var _character: CharacterModel = get_node_or_null(^"../Model/Character") as CharacterModel


func _ready() -> void:
	process_priority = 1
	if _character == null or props == null:
		set_process(false)
		return
	_character.dressed.connect(func(_shown: bool) -> void: _start_again())
	_start_again()


func _process(delta: float) -> void:
	var clip: StringName = _character.current_clip()
	# Between one clip and the next there is a frame with neither: the body holds still, and so does
	# what's in its hands.
	if clip == &"":
		return
	var seconds: float = _character.clip_time()
	for i: int in props.things.size():
		var prop: WorkProp = props.things[i]
		var thing: Thing = _things[i]
		var holds: bool = prop.is_held(clip, seconds)
		var lies: bool = prop.is_lying(clip, seconds)
		if not thing.is_made:
			if not holds and not lies:
				continue
			_make(thing, prop)
		if thing.in_hand != null:
			thing.in_hand.visible = holds
		if holds or (lies and thing.in_hand != null and thing.seen >= 1.0):
			thing.seen = 1.0
		else:
			thing.seen = move_toward(thing.seen, 1.0 if lies else 0.0, delta / FADE)
		if thing.lying != null:
			if lies and not thing.lying.visible:
				_lay(thing)
			if lies:
				thing.lying.global_transform = thing.laid * prop.lies_now(clip, seconds)
			thing.lying.visible = not holds and thing.seen > 0.0
			_fade(thing.lying, 1.0 - thing.seen)


## The things in somebody's hands now, for a test.
func in_hand() -> Array[String]:
	var found: Array[String] = []
	for i: int in _things.size():
		if _things[i].in_hand != null and _things[i].in_hand.visible:
			found.append(props.things[i].model)
	return found


func _start_again() -> void:
	for thing: Thing in _things:
		# Variant: a typed freed node kills a release build (#1063).
		for part: Variant in [thing.hand, thing.lying]:
			if is_instance_valid(part):
				var made: Node = part
				made.queue_free()
	_things.clear()
	for prop: WorkProp in props.things:
		_things.append(Thing.new())
	_skeleton = _character.skeleton
	set_process(_skeleton != null)


func _make(thing: Thing, prop: WorkProp) -> void:
	thing.is_made = true
	if not ResourceLoader.exists(prop.model) or not is_instance_valid(_skeleton):
		return
	if not prop.held.is_empty():
		thing.hand = BoneAttachment3D.new()
		_skeleton.add_child(thing.hand)
		thing.hand.bone_name = prop.bone
		thing.in_hand = _copy(prop.model)
		thing.hand.add_child(thing.in_hand)
		# The skeleton may be drawn at another size than it was made.
		var size: float = _skeleton.global_basis.get_scale().x
		thing.in_hand.transform = Transform3D(prop.held_at.basis.scaled(Vector3.ONE / size),
				prop.held_at.origin / size)
	if not prop.lies.is_empty():
		thing.lying = _copy(prop.model)
		add_child(thing.lying)
		thing.lying.top_level = true
		thing.lying.hide()


func _copy(model: String) -> Node3D:
	var copy: Node3D = (load(model) as PackedScene).instantiate() as Node3D
	if model.begins_with("res://assets/placeholder/"):
		PaintedProp.dress(copy)
	for part: Node in copy.find_children("*", "GeometryInstance3D", true, false):
		(part as GeometryInstance3D).visibility_range_end = NEVER_MIND
	copy.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	return copy


# It stays where it was put, whatever they do next.
func _lay(thing: Thing) -> void:
	thing.laid = (get_parent() as Node3D).global_transform


func _fade(what: Node3D, gone: float) -> void:
	if what is GeometryInstance3D:
		(what as GeometryInstance3D).transparency = gone
	for part: Node in what.find_children("*", "GeometryInstance3D", true, false):
		(part as GeometryInstance3D).transparency = gone
