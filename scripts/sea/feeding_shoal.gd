extends SeaShoal
## A few fish from one shoal chase prey across the surface.
## Between runs they swim with the rest of the shoal, below the troughs.

const RING_SHADER: Shader = preload("res://shaders/splash_ring.gdshader")
const DIP: AudioStream = preload("res://assets/audio/water/pot_dip.wav")
const FLIGHT: float = 1.0
const GAP: float = 0.29

@export var spray: SeaSplashes
## Along the shore, so the line of leaps reads broadside from the path.
@export_range(-180.0, 180.0) var run_angle: float = 0.0

var _feeding: RandomNumberGenerator = RandomNumberGenerator.new()
var _age: float = -3.0
var _school: int = 0
var _number: int = 0
var _way: Vector3
var _start: Vector3


func _ready() -> void:
	super()
	Seeding.apply(_feeding, self, &"feeding_shoal")


func _process(delta: float) -> void:
	super(delta)
	var ocean: Sea = _sea as Sea
	var camera: Camera3D = get_viewport().get_camera_3d()
	if ocean == null or not is_visible_in_tree() or camera == null:
		return
	var previous: float = _age
	_age += delta
	if _age < 0.0:
		return
	if previous < 0.0:
		var talk: Conversation = Conversation.find(self)
		if talk != null and talk.is_active():
			# Not over somebody's words.
			_age = -2.0
			return
		var nearby: Array[int] = []
		for index: int in shoals:
			if camera.global_position.distance_to(centre(index)) < 100.0:
				nearby.append(index)
		if nearby.is_empty():
			_age = -1.0
			return
		_school = nearby[_feeding.randi_range(0, nearby.size() - 1)]
		_number = mini(fish_per_shoal, _feeding.randi_range(4, 7))
		var angle: float = deg_to_rad(run_angle) + _feeding.randf_range(-0.45, 0.45)
		_way = Vector3.RIGHT.rotated(Vector3.UP, angle)
		if _feeding.randf() < 0.5:
			_way = -_way
		_start = centre(_school) - _way * 3.0
	for fish: int in _number:
		var elapsed: float = _age - GAP * fish
		if elapsed < 0.0 or elapsed - delta > FLIGHT + 0.16:
			continue
		_leap(ocean, fish, elapsed, delta)
	if _age > GAP * _number + FLIGHT:
		_age = -_feeding.randf_range(8.0, 19.0)


func _leap(ocean: Sea, fish: int, elapsed: float, delta: float) -> void:
	var start: Vector3 = _start + _way * (fish * 0.96)
	start += _way.cross(Vector3.UP) * sin(fish * 2.4) * 0.8
	var speed: float = 3.5 + 0.45 * cos(fish * 1.7)
	var spot: Vector3 = start + _way * (elapsed * speed)
	spot.y = ocean.global_position.y + ocean.height_at(Vector2(spot.x, spot.z))
	if elapsed < delta:
		_splash(spot, false)
	if elapsed >= FLIGHT and elapsed - delta < FLIGHT:
		_splash(spot, true)
	# Ballistic arc above the moving surface. Follow its tangent on re-entry.
	spot.y += 4.9 * elapsed * (FLIGHT - elapsed)
	var tangent: Vector3 = _way * speed + Vector3.UP * (4.9 * (FLIGHT - 2.0 * elapsed))
	var facing: Basis = Basis.looking_at(tangent.normalized(), Vector3.UP)
	facing = facing.rotated(facing.z, sin(elapsed * 6.0) * 0.55)
	var pose: Transform3D = Transform3D(facing.scaled(Vector3.ONE * fish_length), spot)
	multimesh.set_instance_transform(_school * fish_per_shoal + fish, pose)


func _splash(spot: Vector3, landing: bool) -> void:
	if spray != null:
		spray.splash(spot, SeaSplashes.Shape.CROWN, Vector2(_way.x, _way.z),
				0.45 if landing else 0.15, 1.45 if landing else 0.8)
	if not landing:
		return
	var ring: SplashRing = SplashRing.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(3.4, 3.4)
	ring.mesh = plane
	var foam: ShaderMaterial = ShaderMaterial.new()
	foam.shader = RING_SHADER
	foam.render_priority = 3
	ring.material_override = foam
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)
	ring.global_position = spot
	var sound: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	sound.stream = DIP
	sound.pitch_scale = _feeding.randf_range(1.25, 1.65)
	sound.unit_size = 13.0
	sound.max_distance = 74.0
	sound.volume_db = -7.0
	ring.add_child(sound)
	sound.play()
	var ripple: Tween = ring.create_tween()
	ripple.tween_method(_spread.bind(ring), 0.0, 1.0, 1.8)
	ripple.tween_callback(ring.queue_free)


func _spread(progress: float, ring: SplashRing) -> void:
	var ocean: Sea = _sea as Sea
	if ocean == null:
		return
	var p: Vector3 = ring.global_position
	p.y = ocean.global_position.y + ocean.height_at(Vector2(p.x, p.z)) + 0.045
	ring.global_position = p
	ring.spread = progress
