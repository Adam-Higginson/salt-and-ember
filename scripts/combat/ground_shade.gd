class_name GroundShade
extends MeshInstance3D
## The soft dark under a creature's belly, lying on whatever slope it stands on. Without
## it, a creature standing in the shade looks as if it hovers.
##
## Give it a flat mesh and put it straight under the creature's [CharacterBody3D].

## How far off the ground it lies, so the sand's ripples don't swallow it, in metres.
@export var lift: float = 0.07

@onready var _creature: CharacterBody3D = get_parent() as CharacterBody3D


func _physics_process(_delta: float) -> void:
	visible = _creature.is_on_floor()
	if not visible:
		return
	var up: Vector3 = _creature.get_floor_normal()
	var ahead: Vector3 = (-_creature.global_basis.z).slide(up).normalized()
	global_basis = Basis.looking_at(ahead, up)
	global_position = _creature.global_position + up * lift
