extends "res://scripts/great_mooring/roots/grotto.gd"
## Use the game's real boat and stroke. A reload afloat starts back on the dry jetty.

const BOAT: PackedScene = preload("res://scenes/prototype/intro/rowboat.tscn")
const ROCKS: Array[Vector2] = [
	Vector2(-7, 10), Vector2(5, 12), Vector2(1, 0),
	Vector2(-9, -4), Vector2(9, -5), Vector2(-4, -13)
]
const SHORE: Vector3 = Vector3(0, 0, -23)
const MOORING: Vector3 = Vector3(0, 0, 21)

var _boat: Rowboat
var _riding: bool = false
var _controls: int
var _old_camera: Camera3D
var _wake: Node3D
var _passing: float = -1.0


func build() -> void:
	follow = false
	grotto(19, 29, -0.57)
	spawn = Vector3(0, 0.05, 24)
	arch(Vector3(0, 0, -26))
	for s: float in [-1.0, 1.0]:
		block(Vector3(0, -0.4, 25 * s), Vector3(7, 0.8, 8), OAK, Basis.IDENTITY, true)
		for side: float in [-1.0, 1.0]:
			var post: Vector3 = Vector3(side * 3, 0, s * 21.5)
			drum(post, 0.22, 3, END)
			_lamp(post + Vector3.UP * 1.8, 10)
	for point: Vector2 in ROCKS:
		var column: Vector3 = Vector3(point.x, 0, point.y)
		drum(column, 1.65, 40, DARK)
		drum(column, 2, 0.6, STONE)
		drum(column + Vector3.UP * 3, 1.85, 0.35, GOLD)
		lamp(column + Vector3(0, 1, 2), VEIN, 7, 1.5)
	_boat = BOAT.instantiate() as Rowboat
	_boat.controls_enabled = false
	_boat.position = Vector3(0, -0.22, 18.6)
	_boat.turn_speed = 77.0
	_boat.turn_response = 5.0
	_boat.stroke_power = 7.0
	add_child(_boat)
	(_boat.get_node(^"Rower") as Node3D).hide()
	_wake = Node3D.new()
	add_child(_wake)
	_wake.hide()
	for i: int in 13:
		var scale_z: float = 0.4 + 0.18 * mini(i, 12 - i)
		chunk(_wake, Vector3(i - 6, 0, 0), Vector3(1, 0.06, scale_z), Color("041823"))


func tick(delta: float) -> void:
	if _riding:
		_steer(delta)
		return
	if player.position.y < -0.8:
		player.position = spawn
		player.reset_motion()
	if use(MOORING, "Take the oars", 2.5):
		_controls = player.take_controls()
		player.reset_motion()
		_old_camera = get_viewport().get_camera_3d()
		player.hide()
		(_boat.get_node(^"Rower") as Node3D).show()
		var camera: FollowCamera = FollowCamera.new()
		camera.target = _boat
		camera.height = 3.65
		add_child(camera)
		camera.make_current()
		_boat.controls_enabled = true
		_riding = true
		say("Row forward. Steer between the pillars to the two amber lamps.", 5.0)


func _steer(delta: float) -> void:
	var point: Vector2 = Vector2(_boat.position.x, _boat.position.z)
	point = point.clamp(Vector2(-14, -19), Vector2(14, 19))
	for rock: Vector2 in ROCKS:
		var offset: Vector2 = point - rock
		if offset.length() < 3.7:
			var outward: Vector2 = offset.normalized()
			point = rock + outward * 3.7
			_boat.velocity -= minf(_boat.velocity.dot(outward), 0) * outward
	_boat.position.x = point.x
	_boat.position.z = point.y
	if _passing < 0 and point.y < 9:
		_passing = 0
		_wake.show()
	if _passing >= 0:
		_passing += delta
		_wake.position = Vector3(-22 + 10 * _passing, -0.49, 4)
		if _passing > 4.5:
			_wake.hide()
	if point.y < SHORE.z + 5.0 and absf(point.x) <= 3.8:
		_disembark()
		go(12)


func _disembark() -> void:
	_riding = false
	_boat.controls_enabled = false
	player.give_back_controls(_controls)
	player.show()
	_old_camera.make_current()


func _exit_tree() -> void:
	if _riding and is_instance_valid(player) and player.is_inside_tree():
		player.give_back_controls(_controls)
		player.show()
		if is_instance_valid(_old_camera) and _old_camera.is_inside_tree():
			_old_camera.make_current()
