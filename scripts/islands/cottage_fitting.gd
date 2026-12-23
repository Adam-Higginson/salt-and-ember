@tool
extends Node3D
## Fit the cottage joinery to the stone walls or stand-in. Local +Z faces out.
## The stand-in's plain facade sits further forward than the stonework.

const PAINT: Material = preload("res://assets/placeholder/households/pigment.tres")

## Distance to the same wall on the stand-in, in metres.
@export var fallback_depth: float = 0.0

## Linings inside the stone model are redundant on the solid stand-in.
@export var stonework_only: bool = false

@onready var _cottage: ThirdPartyModel = $"../Model"
@onready var _shown: Node3D = get_child(0) as Node3D
@onready var _frame: StaticBody3D = get_node_or_null(^"Frame") as StaticBody3D


func _ready() -> void:
	# A PaintedModel brings its own paint.
	var mesh: MeshInstance3D = _shown as MeshInstance3D
	if mesh != null:
		mesh.material_override = PAINT
	_cottage.dressed.connect(_fit)
	_fit(_cottage.model != null)


func _fit(painted: bool) -> void:
	if stonework_only:
		visible = painted
		return
	_shown.position.z = 0.0 if painted else fallback_depth
	# Keep a projecting frame aligned with its mesh when the wall changes.
	if _frame != null:
		_frame.position.z = _shown.position.z
