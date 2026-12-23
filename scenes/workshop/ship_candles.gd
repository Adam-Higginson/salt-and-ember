@tool
class_name ShipCandles
extends Node3D
## The flames on one cluster of candles aboard the Salt and Ember, each a little
## out of step with the rest and leaning as she rolls. For the workshop only.

const _FLAME: Shader = preload("res://shaders/candle_flame.gdshader")
## Where the flame's foot is on its picture, up from the middle.
const _FOOT: float = 0.3

## Where each wick is, from here.
@export var wicks: PackedVector3Array = []
## How big one flame's picture is, in metres: the flame is under half of it.
@export var size: float = 0.2
@export var ship: ShipState = null

## How well they burn, 0 to 1.
var burning: float = 0.0:
	set(value):
		burning = value
		visible = value > 0.0
		for paint: ShaderMaterial in _paints:
			paint.set_shader_parameter(&"strength", value)

var _paints: Array[ShaderMaterial] = []


func _ready() -> void:
	for i: int in wicks.size():
		var flame: MeshInstance3D = MeshInstance3D.new()
		var quad: QuadMesh = QuadMesh.new()
		quad.size = Vector2.ONE * size * (1.0 + 0.12 * sin(i * 2.4))
		flame.mesh = quad
		flame.position = wicks[i] + Vector3(0.0, quad.size.y * _FOOT, 0.0)
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var paint: ShaderMaterial = ShaderMaterial.new()
		paint.shader = _FLAME
		paint.set_shader_parameter(&"seed", float(i) * 1.7)
		flame.material_override = paint
		_paints.append(paint)
		add_child(flame)
	burning = burning


func _process(_delta: float) -> void:
	if burning > 0.0 and ship != null:
		for paint: ShaderMaterial in _paints:
			paint.set_shader_parameter(&"lean", 0.05 * ship.lean())
