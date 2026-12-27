extends Node3D
## The second button. There were always two: one each. The tin stands open with room for them,
## and the twins each wear theirs from now on.

const HutShelf = preload("res://scripts/first_voyage/home_shelf/hut_shelf.gd")
const MODEL: PackedScene = preload("res://scenes/prototype/first_voyage/finds/button.tscn")
## Where a button sits on a twin's chest, from the bone.
const ON_CHEST: Vector3 = Vector3(0.05, 0.06, 0.135)
const CHEST: String = "spine_03"

var _worn: Array[Node3D] = []


func setup(hut: HutShelf, _place: StringName) -> void:
	var world: Node = hut.player.get_parent()
	for who: Node in [hut.player, world.get_node_or_null(^"Islanders/Twin")]:
		if who == null:
			continue
		_pin_on(who.get_node_or_null(^"Model/Character") as CharacterModel)


func _exit_tree() -> void:
	for pin: Node3D in _worn:
		if is_instance_valid(pin):
			pin.queue_free()


func _pin_on(model: CharacterModel) -> void:
	if model == null or model.skeleton == null:
		return
	var chest: String = model.bone_name(CHEST)
	if model.skeleton.find_bone(chest) == -1:
		return
	var pin: BoneAttachment3D = BoneAttachment3D.new()
	pin.bone_name = chest
	model.skeleton.add_child(pin)
	var button: Node3D = MODEL.instantiate() as Node3D
	pin.add_child(button)
	button.position = ON_CHEST
	button.scale = Vector3.ONE * 0.62
	button.rotation.x = PI / 2.0
	_worn.append(pin)
