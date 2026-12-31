extends RefCounted
## The call is a cutaway to the foot of the oak. No second village actor survives the shot.

const Departure = preload("res://scripts/first_voyage/nest_departure.gd")

var shot: Camera3D
var caller: CharacterModel
var _box: DialogueBox


func begin(world: Node, player: Player3D, talk: Conversation) -> void:
	var nest := world.get_node(^"TwinsDen/CrowsNest") as Node3D
	shot = Camera3D.new()
	nest.add_child(shot)
	shot.position = Departure.EYE
	caller = Departure.make_caller(nest, Departure.Nest.START - Departure.Nest.DECK, shot)
	Audio.play_sound(&"nell_hey")
	if caller == null:
		return
	shot.look_at(caller.global_position + Vector3.UP * 0.98)
	shot.near = 8.3
	shot.fov = 11.0
	shot.make_current()
	talk.choices_offered.connect(finish.bind(player), CONNECT_ONE_SHOT)
	caller.direct(&"Oak_Call", &"hold", 0.0, 0.16)
	_box = talk.box
	if _box != null:
		_box.letter_typed.connect(_letter)


func _letter(letter: String) -> void:
	var face := caller.get_node_or_null(^"Face") as ShapeFace
	if face != null:
		face.speak_letter(letter)


func finish(player: Player3D) -> void:
	if not is_instance_valid(shot) or shot.is_queued_for_deletion():
		return
	if _box != null:
		_box.letter_typed.disconnect(_letter)
	if caller != null:
		player.camera_rig.camera.make_current()
		player.camera_rig.reframe()
		caller.queue_free()
	shot.queue_free()
