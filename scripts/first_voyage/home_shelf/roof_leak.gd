extends Node3D
## The leak in the hut roof: a drip into the bucket whenever it rains, till somebody seals it.
## Once it has held for a night Clem turns the bucket over, and there's a seat.

const PLINK: AudioStream = preload("res://assets/audio/ui/brass.wav")
const EVERY: float = 1.35
const FALL: float = 0.52

var _hut: Node3D
var _points: HutPoints
var _drop: MeshInstance3D
var _patch: MeshInstance3D
var _bucket: Node3D
var _bucket_home: Transform3D
var _sound: AudioStreamPlayer3D
var _clock: float = 0.0
var _rang: bool = false


func setup(hut: Node3D, bucket: Node3D) -> void:
	_hut = hut
	_points = hut.get(&"points")
	_bucket = bucket
	if bucket != null:
		_bucket_home = bucket.transform
	_drop = _ball(0.028, Color("bfe6f2"))
	_drop.scale.y = 1.7
	_patch = _ball(0.13, Color("a8622c"))
	_patch.scale = Vector3(1.0, 0.25, 0.8)
	_patch.global_position = _top()
	_sound = AudioStreamPlayer3D.new()
	_sound.stream = PLINK
	_sound.volume_db = -14.0
	_sound.unit_size = 3.0
	_sound.max_distance = 14.0
	add_child(_sound)
	_sound.global_position = _bottom()


func refresh() -> void:
	var sound: bool = _hut.call(&"roof_is_sound")
	_patch.visible = sound
	if _bucket != null:
		_bucket.transform = _bucket_home
		if _hut.call(&"roof_settled"):
			_bucket.rotate_object_local(Vector3.RIGHT, PI)
			_bucket.position += Vector3(0.45, 0.0, -0.25)


func is_dripping() -> bool:
	var days: Node = _hut.get(&"days")
	var raining: bool = days.call(&"is_raining")
	var sound: bool = _hut.call(&"roof_is_sound")
	return raining and not sound


func _process(delta: float) -> void:
	_drop.visible = is_dripping()
	if not _drop.visible:
		return
	_clock = fposmod(_clock + delta, EVERY)
	var fallen: float = clampf(_clock / FALL, 0.0, 1.0)
	_drop.global_position = _top().lerp(_bottom(), fallen * fallen)
	_drop.visible = fallen < 1.0
	if fallen < 1.0:
		_rang = false
	elif not _rang:
		_rang = true
		_sound.pitch_scale = randf_range(2.3, 2.7)
		_sound.play()


func _top() -> Vector3:
	return _points.point(&"RoofDrip").global_position


func _bottom() -> Vector3:
	return _points.point(&"Bucket").global_position + Vector3.UP * 0.2


func _ball(radius: float, colour: Color) -> MeshInstance3D:
	var ball: SphereMesh = SphereMesh.new()
	ball.radius = radius
	ball.height = radius * 2.0
	var paint: StandardMaterial3D = StandardMaterial3D.new()
	paint.albedo_color = colour
	paint.roughness = 0.2
	ball.material = paint
	var mesh: MeshInstance3D = MeshInstance3D.new()
	mesh.mesh = ball
	add_child(mesh)
	return mesh
