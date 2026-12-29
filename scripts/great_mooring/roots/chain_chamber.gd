extends "res://scripts/great_mooring/roots/grotto.gd"
## Lift the brass collar until the two jaws can hold it. The chain vanishes below.

const Route = preload("res://scripts/great_mooring/route.gd")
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
	haze(Vector3(0, 1.4, -9), Vector2(23, 19), 0.96)
	haze(Vector3(0, -2.3, -2.24), Vector2(16, 11), 0.62)
	_arcades()
	arch(LIFT)
	landing(Vector3(0, -0.6, 6.5), Vector3(24, 1.2, 13), STONE)
	block(Vector3(0, 0.3, 0), Vector3(24, 0.6, 0.45), DARK, Basis.IDENTITY, true)
	lamp(Vector3(0, 8, -2), Color("9bd7e2"), 21, 3)
	lamp(Vector3(0, 0.82, -4), VEIN, 12, 5)
	lamp(Vector3(0, 4, 5), Color("ffa657"), 10, 4.5)
	lamp(Vector3(-2, 4, -7.8), Color("87bfd5"), 14, 6)
	for i: int in 2:
		var side: float = -1 if i == 0 else 1
		var base: Vector3 = Vector3(7 * side, 0, -5)
		prop(MODEL_BASALT, Vector3(11.5 * side, 0, 8.5), Vector3(3.5, 3.7, 4.2), side)
		prop(MODEL_FERN, Vector3(10.41 * side, 0.62, 9.33), Vector3.ONE * 1.6, side)
		if not _buttress(base):
			block(base, Vector3(3.4, 38, 3.4), SLATE)
			for j: int in 5:
				var plinth: Vector3 = base + Vector3.UP * (0.51 + 0.5 * j)
				var w: float = 4.32 - 0.14 * j
				block(plinth, Vector3(w, 0.48, w), DARK)
			for s: float in [-1, 1]:
				block(base + Vector3(s * 1.38, 9.8, 1.67), Vector3(0.42, 14.1, 0.41), STONE)
			moss(base + Vector3(side, 3.12, 2.04), 1.26, 0.91)
		var jaw: Node3D = Node3D.new()
		add_child(jaw)
		jaw.position = Vector3(4.6 * side, 1.5, -5)
		_jaw_casting(jaw, side)
		_jaws.append(jaw)
		var lever: Vector3 = LEFT if i == 0 else RIGHT
		var plinth_at: Vector3 = lever + Vector3.UP * 0.4
		var plinth_size: Vector3 = Vector3.ONE * 0.8
		barrier(plinth_at, plinth_size)
		if not fit(MODEL_SLAB, plinth_at, plinth_size):
			block(plinth_at, plinth_size, DARK)
		block(lever + Vector3.UP * 0.8, Vector3(0.87, 0.07, 0.87), PATINA)
		for s: float in [-1, 1]:
			block(lever + Vector3(0.33 * s, 0.4, 0.39), Vector3(0.11, 0.78, 0.09), IRON)
			drum(lever + Vector3(0.33 * s, 0.68, 0.46), 0.045, 0.075, GOLD, Vector3.BACK)
		moss(lever + Vector3(0.25, 0.17, 0.44), 0.4, 0.15)
		var handle: Node3D = Node3D.new()
		add_child(handle)
		handle.position = lever + Vector3.UP
		var shaft_size: Vector3 = Vector3(0.14, 1.2, 0.14)
		if not fit(MODEL_SPOKE, Vector3.ZERO, shaft_size, Basis.IDENTITY, handle):
			chunk(handle, Vector3.ZERO, shaft_size, IRON)
		chunk(handle, Vector3.UP * 0.6, Vector3(0.55, 0.21, 0.21), GOLD)
		handle.rotation.x = -0.55
		_handles.append(handle)
		pile(lever + Vector3(side * 1.5, 0.61, -2), Vector3(0.29, 1.23, 0.29))
		_lamp(lever + Vector3(side * 1.5, 1.64, -2), 8)
	if not fit(MODEL_BARREL, WINCH + Vector3.UP * 0.62, Vector3(0.95, 1.25, 0.95)):
		drum(WINCH + Vector3.UP * 0.62, 0.45, 1.25, END)
	for y: float in [0.11, 1.03]:
		drum(WINCH + Vector3.UP * y, 0.49, 0.14, PATINA)
		for j: int in 10:
			var axes: Basis = Basis(Vector3.UP, TAU * j / 10.0)
			block(WINCH + axes.z * 0.495 + Vector3.UP * y, Vector3.ONE * 0.062, GOLD, axes)
	hoop(WINCH + Vector3.UP * 1.25, 0.73, 0.117, GOLD)
	drum(WINCH + Vector3.UP * 1.36, 0.16, 0.18, PATINA)
	_capstan = Node3D.new()
	add_child(_capstan)
	_capstan.position = WINCH + Vector3.UP * 1.25
	for i: int in 6:
		var spoke: Vector3 = Vector3.BACK.rotated(Vector3.UP, PI * i / 3)
		var axes: Basis = Basis(Vector3.UP, PI * i / 3) * Basis(Vector3.RIGHT, PI / 2)
		if not fit(MODEL_SPOKE, spoke * 0.46, Vector3(0.11, 0.92, 0.14), axes, _capstan):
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
	var tapped: bool = _height < STEPS and use(WINCH, "Turn windlass Ãƒâ€šÃ‚Â· hold or tap")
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
	var iron: ArrayMesh
	for i: int in range(-4, 6):
		var link: Node3D = Node3D.new()
		_chain.add_child(link)
		# The forged mesh has thicker crowns than the fallback. At 5.77 m the
		# crossing inner faces touch at the same 3.9 m pitch in both orientations.
		var forged: Node3D = fit(MODEL_LINK, Vector3.ZERO, Vector3(3.2, 5.77, 0.8),
				Basis.IDENTITY, link)
		if not forged:
			if not iron:
				iron = _forged_link()
			var fallback: MeshInstance3D = MeshInstance3D.new()
			fallback.mesh = iron
			link.add_child(fallback)
		link.position.y = -1.5 + i * 3.9
		link.rotation.y = deg_to_rad(25.0) + (PI / 2 if i % 2 != 0 else 0.0)
		if i == 0:
			var centre: float = 1.08 if forged else 1.2
			var radius: float = 0.64 if forged else 0.53
			for side: float in [-1.0, 1.0]:
				drum(Vector3.RIGHT * side * centre, radius, 0.34, GOLD, Vector3.UP, link)
			_fracture = Node3D.new()
			link.add_child(_fracture)
			_fracture.hide()
			for j: int in 3:
				var at: Vector3 = Vector3(0.98 + 0.22 * j, 0.76 + 0.09 * (j % 2), 0.387)
				var crack: Node3D = chunk(_fracture, at, Vector3(0.38, 0.1, 0.09), COLD)
				crack.rotation.z = -0.6 if j == 1 else 0.6


## Sweep one round bar around two semicircles. The gap between their centres
## leaves 3.9 m inside the link, the pitch of the hanging chain.
func _forged_link() -> ArrayMesh:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_material(Finish.surface(IRON, false))
	var steps: int = 18
	var sides: int = 16
	var count: int = 2 * (steps + 1)
	for i: int in count:
		var upper: bool = i <= steps
		var angle: float = PI * (i % (steps + 1)) / steps + (0.0 if upper else PI)
		var outward: Vector3 = Vector3(cos(angle), sin(angle), 0)
		var centre: Vector3 = outward * 1.2 + Vector3.UP * (1.15 if upper else -1.15)
		for j: int in sides:
			var theta: float = TAU * j / sides
			var normal: Vector3 = outward * cos(theta) + Vector3.BACK * sin(theta)
			tool.set_normal(normal)
			tool.add_vertex(centre + normal * 0.4)
	for i: int in count:
		var next: int = (i + 1) % count
		for j: int in sides:
			var k: int = (j + 1) % sides
			for n: int in [i * sides + j, i * sides + k, next * sides + j,
					next * sides + j, i * sides + k, next * sides + k]:
				tool.add_index(n)
	return tool.commit()


func _buttress(base: Vector3) -> bool:
	if not fit(MODEL_PILLAR, base + Vector3.DOWN * 2, Vector3(4.4, 10, 4.4)):
		return false
	for tier: int in 4:
		var at: Vector3 = base + Vector3.UP * (4.9 + 4.0 * tier)
		if not fit(MODEL_WALL, at, Vector3(3.4, 4.1, 3.4)):
			block(at, Vector3(3.4, 4.1, 3.4), SLATE)
	return true


func _jaw_casting(jaw: Node3D, side: float) -> void:
	# Preserve the two brass sight lines and the inner contact plane in either skin.
	var extent: Vector3 = Vector3(6.6, 2.44, 4.52)
	var centre: Vector3 = Vector3.RIGHT * side * 1.3
	var facing: Basis = Basis.IDENTITY.scaled(Vector3(side, 1, 1))
	if fit(MODEL_JAW, centre, extent, facing, jaw):
		chunk(jaw, centre + Vector3.BACK * 2.1, Vector3(6.6, 0.28, 0.4), GOLD)
		chunk(jaw, Vector3(-side * 1.87, 0, 0), Vector3(0.32, 0.28, 4.6), GOLD)
		return
	chunk(jaw, Vector3.ZERO, Vector3(4, 1, 2), IRON)
	relief(Vector3(0, 0, 2.27), [Vector2(side * 4.6, -1.22), Vector2(side * 0.1, -1.22),
			Vector2(-side * 0.72, -0.88), Vector2(-side * 2, -0.74),
			Vector2(-side * 2, 0.79), Vector2(-side * 0.78, 0.98),
			Vector2(-side * 0.18, 1.22), Vector2(side * 4.6, 1.22)], 4.52, DARK, jaw)
	chunk(jaw, Vector3(side * 1.3, 0, 2.28), Vector3(6.6, 0.28, 0.12), GOLD)
	chunk(jaw, Vector3(-side * 2, 0, 0), Vector3(0.066, 0.28, 4.6), GOLD)
	for offset: float in [0.79, 3.81]:
		chunk(jaw, Vector3(offset * side, 0, 2.35), Vector3(0.49, 2.4, 0.26), IRON)
		for y: float in [-0.82, 0.0, 0.82]:
			drum(Vector3(offset * side, y, 2.51), 0.128, 0.16, PATINA, Vector3.BACK, jaw)


func _arcades() -> void:
	var aperture: ArrayMesh = Route.arch_stones(1.28, 0.38, 0.88, 11)
	for side: float in [-1.0, 1.0]:
		var turn: Basis = Basis(Vector3.UP, -side * PI / 2)
		for tier: float in [0.0, 6.4]:
			for i: int in 8:
				var origin: Vector3 = Vector3(side * 11.99, tier, -12.3 + i * 3.47)
				var middle: Vector3 = origin + Vector3.UP * 2.82
				if not fit(MODEL_ARCH, middle, Vector3(3.52, 5.7, 0.96), turn):
					var archway: MeshInstance3D = MeshInstance3D.new()
					archway.mesh = aperture
					archway.transform = Transform3D(turn, origin + Vector3.UP * 3.8)
					add_child(archway)
				var pier: Vector3 = origin + turn.x * 1.735
				block(pier, Vector3(0.88, 10, 0.9), SLATE, turn)
				block(pier + Vector3.UP * 3.71, Vector3(1.04, 0.36, 1.05), STONE, turn)
				block(origin + Vector3.UP * 5.88, Vector3(3.49, 1.51, 0.91), DARK, turn)
				block(origin + Vector3.UP * 6.4, Vector3(3.5, 0.23, 1.22), SLATE, turn)
				if i % 2 == 0:
					_lamp(pier + Vector3.UP * 2.27 + turn.z * 0.66, 7)
				if tier == 0.0:
					moss(pier + turn.z * 0.52 + Vector3.UP * 3.87, 0.71, 0.61, turn)
