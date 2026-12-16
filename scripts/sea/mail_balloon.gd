extends Node3D
## The scene places the envelope centre. Integrate from spawn so time spent
## in the title menu never moves the mail flight out of the opening frame.

const BALLOON: PackedScene = preload("res://assets/placeholder/sky/mail_balloon.glb")
const CLOTH: Shader = preload("res://shaders/mail_balloon.gdshader")

@export var speed: float = 0.85
## Led by ochre rather than burgundy, so two balloons aren't twins.
@export var ochre_led: bool = false

var _flight: Node3D
var _age: float = 0.0


func _ready() -> void:
	add_to_group(FarShip.DRIFTING)
	_flight = BALLOON.instantiate() as Node3D
	add_child(_flight)
	_age = fposmod(position.x, 19.0)
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = CLOTH
	material.set_shader_parameter(&"ochre_led", ochre_led)
	material.set_shader_parameter(&"offset", _age)
	for part: Node in _flight.find_children("*", "MeshInstance3D", true, false):
		(part as MeshInstance3D).material_override = material


func _process(delta: float) -> void:
	advance(delta)


## Drifts on by [param delta] seconds of the wind as it is now.
func advance(delta: float) -> void:
	_age += delta
	var drift: Vector2 = WindModel.shared.velocity() * speed * delta
	position += Vector3(drift.x, 0.0, drift.y)
	_flight.position.y = 2.1 * sin(_age * 0.16) + 0.42 * sin(_age * 0.33)
	_flight.rotation.z = 0.028 * sin(_age * 0.42) * WindModel.shared.push()
