extends Node3D
## Dress the sides of the painted jetty or build the whole timber deck in
## its absence. The original piles remain the gulls' reference points.

const FENDERS: PackedScene = preload("res://assets/placeholder/households/harbour_fenders.glb")
const DECK: PackedScene = preload("res://assets/placeholder/households/harbour_planks.glb")
const TIMBER: Shader = preload("res://shaders/keepers_stair.gdshader")
const CEDAR: Texture2D = preload("res://assets/placeholder/households/cedar.jpg")

var _joinery: Node3D

@onready var _model: ThirdPartyModel = $Model


func _ready() -> void:
	set_meta(&"step_surface", "wood")
	set_meta(HookAim.NOT_FOR_HOOKS, true)
	_model.dressed.connect(_fit_timber)
	_fit_timber(_model.model != null)


func _fit_timber(painted: bool) -> void:
	if _joinery != null:
		_joinery.queue_free()
	for block: VisualInstance3D in _model.stand_ins:
		block.hide()
	var source: PackedScene = FENDERS if painted else DECK
	_joinery = source.instantiate() as Node3D
	var finish: ShaderMaterial = ShaderMaterial.new()
	finish.shader = TIMBER
	finish.set_shader_parameter(&"cedar", CEDAR)
	PaintedCrop.paint(_joinery, finish)
	add_child(_joinery)
