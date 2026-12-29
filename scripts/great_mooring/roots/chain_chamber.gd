extends "res://scripts/great_mooring/roots/grotto.gd"
## Lift the brass collar until the two jaws can hold it. The chain vanishes below.

const LEFT: Vector3 = Vector3(-3.5, 0, 3)
const RIGHT: Vector3 = Vector3(3.5, 0, 3)
const WINCH: Vector3 = Vector3(0, 0, 2.8)
const LIFT: Vector3 = Vector3(10, 0, 1)
const STEPS: int = 3

var _chain: Node3D
var _jaws: Array[Node3D] = []
var _handles: Array[Node3D] = []
var _height: int = 0
var _turn: Tween
var _clem_side: int = -1
var _travelling: bool = false
var _capstan: Node3D
var _turning: bool = false
var _queued_turn: bool = false
var _teeth: Array[MeshInstance3D] = []
var _fracture: Node3D
var _lift_light: OmniLight3D


func build() -> void:
	grotto(16, 15, -7)
	arch(LIFT)
	block(Vector3(0, -0.6, 6.5), Vector3(24, 1.2, 13), STONE, Basis.IDENTITY, true)
	block(Vector3(0, 0.3, 0), Vector3(24, 0.6, 0.45), DARK, Basis.IDENTITY, true)
	lamp(Vector3(0, 8, -2), VEIN, 21, 3)
	lamp(Vector3(0, -4, -4), VEIN, 15, 4)
	for i: int in 2:
		var side: float = -1 if i == 0 else 1
		var base: Vector3 = Vector3(7 * side, 0, -5)
		block(base, Vector3(3, 32, 3), STONE)
		block(base + Vector3.UP * 1.5, Vector3(4, 3, 4), DARK)
		block(base + Vector3.UP * 1.5, Vector3(4.1, 0.23, 4.1), GOLD)
		var jaw: Node3D = chunk(self, Vector3(4.6 * side, 1.5, -5), Vector3(4, 1, 2), IRON)
		chunk(jaw, Vector3(0, 0, 1), Vector3(4, 0.2, 0.15), GOLD)
		_jaws.append(jaw)
		var lever: Vector3 = LEFT if i == 0 else RIGHT
		block(lever + Vector3.UP * 0.4, Vector3(0.8, 0.8, 0.8), END, Basis.IDENTITY, true)
		var handle: Node3D = chunk(self, lever + Vector3.UP, Vector3(0.14, 1.2, 0.14), IRON)
		chunk(handle, Vector3.UP * 0.6, Vector3(0.55, 0.21, 0.21), GOLD)
		handle.rotation.x = -0.55
		_handles.append(handle)
		_lamp(lever + Vector3(side * 1.5, 2, -2), 9)
	drum(WINCH + Vector3.UP * 0.62, 0.45, 1.25, END)
	ring(WINCH + Vector3.UP * 1.25, 0.65, Vector3.UP)
	_capstan = Node3D.new()
	add_child(_capstan)
	_capstan.position = WINCH + Vector3.UP * 1.25
	for i: int in 6:
		var spoke: Vector3 = Vector3.BACK.rotated(Vector3.UP, PI * i / 3)
		var arm: Node3D = chunk(_capstan, spoke * 0.46, Vector3(0.11, 0.14, 0.92), END)
		arm.rotation.y = PI * i / 3
		chunk(_capstan, spoke * 0.92, Vector3(0.15, 0.32, 0.15), GOLD)
	for i: int in STEPS:
		var light: MeshInstance3D = chunk(self, Vector3(-0.36 + i * 0.36, 0.86, 3.33),
				Vector3(0.24, 0.19, 0.08), GLOW)
		light.visible = done("restored")
		_teeth.append(light)
	_lift_light = OmniLight3D.new()
	_lift_light.position = LIFT + Vector3(0, 2.5, 1.3)
	_lift_light.omni_range = 7
	_lift_light.light_color = GLOW
	_lift_light.light_energy = 0
	add_child(_lift_light)
	_make_chain()
	if done("restored"):
		_height = STEPS
		_chain.position.y = _height
		_seat_jaws(false)


func arrived() -> void:
	if not done("restored"):
		say("Clem made it! The collar is below the brass lines on the jaws.", 5)
	else:
		say("The jaws are locked. The lift leads back to Mill Hall.")


func tick(_delta: float) -> void:
	if player.position.y < -1:
		player.position = spawn
		player.reset_motion()
	if use(LIFT, "Ride to Mill Hall" if done("restored") else "Inspect lift", 2.7):
		if done("restored"):
			go(2)
		else:
			say("A safety catch holds the lift until both jaws close.")
		return
	if not Input.is_action_pressed(&"interact") or not near(WINCH):
		_turning = false
	if not near(WINCH):
		_queued_turn = false
	if done("restored"):
		return
	var tapped: bool = _height < STEPS and use(WINCH, "Turn windlass · hold or tap")
	if _turn and _turn.is_running():
		if tapped and _turn.get_total_elapsed_time() >= 0.45:
			_queued_turn = true
		return
	if _travelling and not (clem.get_node(^"Walker") as GroundWalker).is_walking:
		(clem.get_node(^"Animator") as CrewAnimator).release_pose()
		_travelling = false
		_handles[_clem_side].rotation.x = 0.55
		say("Clem has one lever. Pull the other.")
	if _height < STEPS and (tapped or _turning or _queued_turn):
		_queued_turn = false
		_turning = true
		_height += 1
		_turn = create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
		_turn.tween_property(_chain, "position:y", float(_height), 0.55)
		_turn.tween_property(_capstan, "rotation:y", _height * PI / 3, 0.55)
		_turn.chain().tween_callback(_click)
		if _height == STEPS:
			_turning = false
			say("The brass lines meet. Each jaw needs a hand.")
		elif _height == 1:
			say("The collar rises towards the stripes.")
		return
	for i: int in 2:
		var at: Vector3 = LEFT if i == 0 else RIGHT
		if use(at, "Call Clem to this lever" if _clem_side < 0 else "Pull lever"):
			_try_lever(i)


func _try_lever(side: int) -> void:
	if _height < STEPS:
		say("The jaw misses. Raise the brass collar with the centre wheel.")
	elif _clem_side < 0:
		follow = false
		_clem_side = side
		_travelling = true
		var walker: GroundWalker = clem.get_node(^"Walker") as GroundWalker
		walker.stop()
		walker.speed = 4.2
		var point: Vector3 = LEFT if side == 0 else RIGHT
		walker.walk_to_point(point + Vector3.BACK * 0.85, Vector3.FORWARD)
		(clem.get_node(^"Animator") as CrewAnimator).direct(&"Jog_Fwd", &"loop")
	elif _travelling or side == _clem_side:
		say("Clem can hold this one. Take the other.")
	else:
		_seat_jaws(true)
		follow = true
		mark("restored")
		say("The chain holds. A split runs through the link above. The lift rattles awake.", 6)


func _click() -> void:
	_teeth[_height - 1].show()
	player.camera_rig.shake(0.025, Vector3.UP)


func _seat_jaws(animate: bool) -> void:
	for i: int in 2:
		_handles[i].rotation.x = 0.55
		var end: float = -3.6 if i == 0 else 3.6
		if animate:
			create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN) \
					.tween_property(_jaws[i], "position:x", end, 0.36)
		else:
			_jaws[i].position.x = end
	if not animate:
		_lift_light.light_energy = 6
		_fracture.show()
		return
	var tug: Tween = create_tween()
	tug.tween_interval(0.36)
	tug.tween_callback(_jaw_contact)
	tug.tween_interval(0.73)
	tug.tween_callback(_pull_from_below)
	tug.tween_property(_chain, "position:y", float(STEPS), 0.38).set_trans(Tween.TRANS_SINE)
	tug.tween_property(_lift_light, "light_energy", 6.0, 0.4)


func _jaw_contact() -> void:
	_fracture.show()
	player.camera_rig.shake(0.07, Vector3.UP)


func _pull_from_below() -> void:
	_chain.position.y -= 0.13
	player.camera_rig.shake(0.16, Vector3.UP)


func _make_chain() -> void:
	_chain = Node3D.new()
	add_child(_chain)
	_chain.position = Vector3(0, 0, -5)
	for i: int in range(-3, 5):
		var link: Node3D = Node3D.new()
		_chain.add_child(link)
		link.position.y = -1.5 + i * 3.9
		link.rotation.y = PI / 2 if i % 2 != 0 else 0.0
		for side: float in [-1.0, 1.0]:
			chunk(link, Vector3.RIGHT * side * 1.2, Vector3(0.63, 2.8, 0.63), STONE)
			chunk(link, Vector3.UP * side * 2.35, Vector3(0.74, 0.63, 0.63), STONE)
			for end: float in [-1.0, 1.0]:
				var corner: Vector3 = Vector3(side * 0.7, end * 1.85, 0)
				var bar: Node3D = chunk(link, corner, Vector3(0.63, 1.42, 0.63), STONE)
				bar.rotation.z = side * end * PI / 4
			if i == 0:
				chunk(link, Vector3.RIGHT * side * 1.2, Vector3(0.78, 0.32, 0.78), GOLD)
		if i == 0:
			_fracture = Node3D.new()
			link.add_child(_fracture)
			_fracture.hide()
			for j: int in 3:
				var at: Vector3 = Vector3(0.95 + 0.25 * j, 0.76 + 0.09 * (j % 2), 0.32)
				var crack: Node3D = chunk(_fracture, at, Vector3(0.38, 0.1, 0.09), COLD)
				crack.rotation.z = -0.6 if j == 1 else 0.6
