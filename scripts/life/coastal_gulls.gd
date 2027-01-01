extends Marker3D
## A loose flock around this point. Gull steers in world space and samples the
## ground underneath each loop, even when the flock marker is turned or moved.

@export_range(1, 8) var birds: int = 5
@export var seed_value: int = 708
@export var height: float = 9.0
@export var call_range: float = 85.0
@export var first_call: float = 7.0

var _flock: Array[Gull] = []
var _random: RandomNumberGenerator = RandomNumberGenerator.new()
var _call_in: float

@onready var _call: AudioStreamPlayer3D = $Call


func _ready() -> void:
	Seeding.apply(_random, self, &"coastal_gulls")
	_call.max_distance = call_range
	_call_in = first_call
	for index: int in birds:
		var gull: Gull = _hatch()
		gull.seed_value = seed_value + index * 3
		gull.top_level = true
		add_child(gull)
		var offset: float = (index - (birds - 1) * 0.5) * 4.0
		var middle: Vector3 = to_global(Vector3.RIGHT * offset)
		var centre: Vector2 = Vector2(middle.x, middle.z)
		gull.circle(centre, 7.0 + index, height + index * 0.55, index * 2.4)
		gull.look_at(gull.global_position + gull.velocity)
		_flock.append(gull)
	_call.reparent(_flock[0], false)


# What kind of gull this flock is of.
func _hatch() -> Gull:
	return Gull.new()


# Who they keep an eye on. With no perch and nothing to steal, these never mind anybody.
func _wary_of() -> Vector3:
	return Vector3.ZERO


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	for gull: Gull in _flock:
		gull.live(delta, _wary_of(), WindModel.shared)
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null or camera.global_position.distance_to(_call.global_position) > call_range:
		return
	_call_in -= delta
	if _call_in <= 0.0:
		_call_in = _random.randf_range(19.0, 36.0)
		_call.pitch_scale = _random.randf_range(0.93, 1.08)
		_call.play()
