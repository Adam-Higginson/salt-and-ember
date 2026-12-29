extends "res://scripts/great_mooring/upper/works.gd"
## The far pier remains intact under Clem. Only the span in between gives way.

const FAR_PIER: Vector3 = Vector3(0.6, 0, -8.2)

var _boards: Array[MeshInstance3D] = []
var _deck: StaticBody3D
var _broken: bool = false
var _clear: bool = false
var _strained: bool = false
var _drop_time: float = 0.0
var _press: MeshInstance3D
var _brake: StaticBody3D


func build() -> void:
	shell()
	spawn.z = 8.5
	portal(11)
	portal(-11)
	block(Vector3.DOWN * 5.8, Vector3(22, 0.4, 24), WATER)
	lamp(Vector3(0, -3.2, 0), SPLASH, 15.0, 4.2)
	for side: float in [-1.0, 1.0]:
		block(Vector3(0, -3, side * 9.1), Vector3(22, 6, 6.2), STONE, Basis.IDENTITY, true)
		for j: int in 4:
			var z: float = (2 * j - 3) * 1.8
			block(Vector3(9.8 * side, 1, z), Vector3(1.8, 14, 2.2), WATER)
			block(Vector3(9.8 * side, -5.2, z), Vector3(3.8, 0.6, 2.9), SPLASH)
		for i: int in 5:
			var post: Vector3 = Vector3(side * 1.91, 0, -6 + 3 * i)
			if i == 0 or i == 4:
				block(post + Vector3.UP * 0.5, Vector3(0.24, 1.5, 0.24), END)
				_lamp(post + Vector3.UP * 1.6, 7.0)
			if i != 4:
				var height: float = 1.2 - sin(i * PI * 0.25) * 0.56
				var next: float = 1.2 - sin((i + 1) * PI * 0.25) * 0.56
				span(post + Vector3.UP * height, post + Vector3(0, next, 3), 0.09, 0.09, BOARD)
		barrier(Vector3(6.48 * side, 1, 0), Vector3(9.18, 8, 12.3))
		for x: float in [-6.35, 6.35]:
			block(Vector3(x, 0.45, side * 6.15), Vector3(8.9, 0.18, 0.18), END)
			block(Vector3(x, 0.93, side * 6.15), Vector3(8.9, 0.14, 0.18), OAK)
	_safety_bar()
	_deck = StaticBody3D.new()
	var surface: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(4, 0.3, 12.2)
	surface.shape = box
	surface.position.y = -0.15
	_deck.add_child(surface)
	add_child(_deck)
	for i: int in 24:
		var z: float = (i - 11.5) * 0.5
		var plank: MeshInstance3D = piece(Vector3(0, -0.12, z),
				Vector3(4.0 + sin(i) * 0.14, 0.24, 0.465), BOARD if i % 3 else OAK)
		_boards.append(plank)


func _safety_bar() -> void:
	_brake = StaticBody3D.new()
	add_child(_brake)
	var bar: MeshInstance3D = piece(Vector3(0, 0.94, 6.32), Vector3(4, 0.2, 0.26), GOLD)
	bar.reparent(_brake, false)
	var surface: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(4, 3, 0.25)
	surface.position = Vector3(0, 1.5, 6.32)
	surface.shape = box
	_brake.add_child(surface)
	_press = piece(FAR_PIER, Vector3(2.4, 0.14, 1.6), GOLD)
	for side: float in [-1.0, 1.0]:
		block(FAR_PIER + Vector3.RIGHT * side * 0.94, Vector3(0.09, 0.16, 1.5), IRON)


func arrived() -> void:
	# Clem starts just over the threshold and steps on the far brake for us.
	clem.global_position = Vector3(-0.6, 0, 5.55)
	clem.reset_physics_interpolation()
	send_clem(FAR_PIER)


func tick(delta: float) -> void:
	check_clem()
	if _broken:
		_drop_time += delta
		# A jump from the breaking span can reach a lip or snag the rail.
		if player.global_position.y < -4 or _drop_time > 1.6:
			mark("separated")
			go(6)
		return
	if not _clear and clem.global_position.z < -7.45:
		_clear = true
		create_tween().tween_property(_press, "position:y", -0.05, 0.2)
		_brake.collision_layer = 0
		_brake.collision_mask = 0
		create_tween().tween_property(_brake, "position:y", -1.3, 0.3)
	if not _clear:
		return
	if not _walking:
		clem.face_towards(player.global_position)
	if not _strained and player.global_position.z < 4.5:
		_strained = true
		player.camera_rig.shake(0.06, Vector3.RIGHT)
		for i: int in [8, 12, 15]:
			create_tween().tween_property(_boards[i], "rotation:z", 0.09, 0.2)
	if player.global_position.z < 1.15:
		_break_span()
	elif use(HALL, "Back to the waterworks", 2.4):
		go(4 if previous == 4 else 3)


func _break_span() -> void:
	_broken = true
	player.camera_rig.shake(0.16, Vector3.UP)
	_deck.collision_layer = 0
	_deck.collision_mask = 0
	for plank: MeshInstance3D in _boards:
		var delay: float = absf(plank.position.z) * 0.045
		var twist: float = sin(plank.position.z * 7.0)
		var tumble: Tween = create_tween().set_parallel()
		tumble.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tumble.tween_property(plank, "position:y", -6.1, 0.65).set_delay(delay)
		tumble.tween_property(plank, "rotation:z", twist * 2.0, 0.62).set_delay(delay)
