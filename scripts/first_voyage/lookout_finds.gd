extends Node3D
## Dressing for the short way down. IslandFinds owns every pickup, including the
## lid state, so quitting with full hands can never use up the ledge treasure.

const CHEST = preload("res://scenes/prototype/props/treasure_chest.tscn")
const BRAMBLE = preload("res://assets/placeholder/households/blackberry_bush.glb")
const LEAVES = preload("res://assets/placeholder/households/bramble_leaves.tres")
const LEDGE: String = "ledge_chest"
## Off the centre of the third tread, clear of the landing and the way down.
const AT: Vector3 = Vector3(-17.4, 29.7, 57.14)

var _box: TreasureChest


func setup(stone: Node3D) -> void:
	_make_box()
	# The last step breaks the stream. Let a few motes rise above the ripples,
	# disappearing with the amber even when a voyage is loaded.
	var glints: CPUParticles3D = _box.get_node(^"Sparkles").duplicate() as CPUParticles3D
	glints.amount = 6
	glints.lifetime = 1.3
	glints.position = Vector3.UP * 0.07
	glints.emission_box_extents = Vector3(0.1, 0.01, 0.1)
	stone.add_child(glints)
	glints.emitting = true


func _make_box() -> void:
	_box = CHEST.instantiate() as TreasureChest
	# Use the lid and light only. A full-size scripted tool award would interrupt
	# the descent, and a collision shape here could block the next jump.
	_box.locked = true
	(_box.get_node(^"Solid/Shape") as CollisionShape3D).disabled = true
	_box.scale = Vector3.ONE * 0.53
	_box.rotation.y = 0.78
	add_child(_box)
	_box.global_position = AT


func open() -> void:
	_box.swing_open().finished.connect(_box.settle)


func restore_lid(taken: bool) -> void:
	if taken == _box.is_opened():
		return
	if taken:
		_box.swing_open(true)
		_box.settle(true)
	else:
		# An earlier save still has its treasure.
		_box.queue_free()
		_make_box()


func bramble(at: Vector3) -> Node3D:
	var bush: Node3D = BRAMBLE.instantiate() as Node3D
	bush.scale = Vector3.ONE * 0.68
	(bush.get_node(^"Leaves") as MeshInstance3D).material_override = LEAVES
	add_child(bush)
	bush.global_position = at
	return bush.get_node(^"Berries") as Node3D
