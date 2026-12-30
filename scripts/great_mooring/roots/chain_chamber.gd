extends "res://scripts/great_mooring/spaces/space.gd"
## Lift the brass collar until the two jaws can hold it. The chain has no end in sight.
##
## The rock, the lights and the camera are in 13_chain_chamber.tscn, to be moved
## by hand. This script makes what the puzzle moves, and wakes the room.

const Voice = preload("res://scripts/great_mooring/roots/chain_voice.gd")
const OLD_IRON: Shader = preload("res://shaders/great_mooring/old_iron.gdshader")
## Clem holds the right lever. The left one is over the gap.
const LEFT: Vector3 = Vector3(-10.7, 0, 3)
const RIGHT: Vector3 = Vector3(3.5, 0, 3)
const WINCH: Vector3 = Vector3(0, 0, 2.8)
## The gap in the floor, and the rings that carry you over it and back.
const GAP: Vector2 = Vector2(-9, -4)
const FAR_RING: Vector3 = Vector3(-11.7, 2.7, 6)
const FAR_FOOT: Vector3 = Vector3(-10.4, 0, 6)
const NEAR_RING: Vector3 = Vector3(-2.2, 2.7, 7.5)
const NEAR_FOOT: Vector3 = Vector3(-2.9, 0, 7.5)
const STEPS: int = 3
## Where the chain hangs, and how much bigger it is than the forged pattern.
const CHAIN: Vector3 = Vector3(0, 0, -8)
const LINK: float = 2.3
const PITCH: float = 3.9 * LINK
## How far one turn of the windlass lifts it.
const RISE: float = 1.2
const GRIP: float = 2.6
const JAW: float = 1.45
const OPEN: float = 9.0
const SHUT: float = 6.8
const DEPTH: float = 17.0
## Beats after the jaws meet, in seconds: the hush, then the answer from below.
const HUSH: float = 1.5
const LAMP_GAP: float = 0.24

var _chain: Node3D
var _jaws: Array[Node3D] = []
var _handles: Array[Node3D] = []
var _height: int = 0
var _turn: Tween
## Clem has the right lever: 1 on the way, 2 holding it.
var _clem_hold: int = 0
var _looked: bool = false
var _capstan: Node3D
var _turning: bool = false
var _queued_turn: bool = false
var _teeth: Array[MeshInstance3D] = []
var _split_link: MeshInstance3D
var _split_fallback: Node3D
var _voice: Voice
## Every lantern in the room, cold until the chain answers.
var _lamps: Array[OmniLight3D] = []
var _panes: Dictionary[OmniLight3D, StandardMaterial3D] = {}
var _tilt: Tween
var _awake: bool = false

@onready var _shaft: SpotLight3D = $Light/Shaft
@onready var _spill: OmniLight3D = $Light/Spill
@onready var _warmth: OmniLight3D = $Light/Warmth
@onready var _hum: ChainHum = $Hum
@onready var _view: Camera3D = $Shots/Arrival
@onready var _answer: Camera3D = $Shots/Answer
@onready var _grit: GPUParticles3D = $Effects/Grit
@onready var _water: MeshInstance3D = $Water
@onready var _shaft_full: float = _shaft.light_energy
@onready var _spill_full: float = _spill.light_energy
@onready var _warmth_full: float = _warmth.light_energy


func _ready() -> void:
	super._ready()
	_voice = Voice.new()
	_voice.position = CHAIN + Vector3.UP * GRIP
	add_child(_voice)
	_stir(0.25)
	_warmth.light_energy = 0.0
	_dim_shaft()


func restore() -> void:
	if not done("chain"):
		return
	_height = STEPS
	_chain.position.y = _height * RISE
	for light: MeshInstance3D in _teeth:
		light.show()
	_seat_jaws(false)
	_wake(false)


func _process(_delta: float) -> void:
	# The iron shivers with the hum, just enough to see.
	var shiver: float = _hum.shake * 0.02
	var now: float = Time.get_ticks_msec() * 0.001
	_chain.position.x = CHAIN.x + sin(now * 41.0) * shiver
	_chain.position.z = CHAIN.z + sin(now * 33.0 + 1.0) * shiver


func build() -> void:
	_floor()
	_parapet()
	barrier(Vector3(-12.4, 5, DEPTH * 0.5), Vector3(1, 12, DEPTH + 1))
	# The root passage comes in at the end of the right wall.
	barrier(Vector3(12.4, 5, 6.7), Vector3(1, 12, 14.4))
	add_child(GoldRing.make(FAR_RING, FAR_FOOT, Vector3.RIGHT, 4.0))
	add_child(GoldRing.make(NEAR_RING, NEAR_FOOT, Vector3.LEFT, 4.0))
	for ring: Vector3 in [FAR_RING, NEAR_RING]:
		var foot: Vector3 = Vector3(ring.x + signf(ring.x + 5) * 0.35, 0, ring.z)
		block(foot + Vector3.UP * 1.75, Vector3(0.3, 3.5, 0.3), END, Basis.IDENTITY, true)
	barrier(Vector3(0, 5, DEPTH + 0.4), Vector3(26, 12, 1))
	barrier(Vector3(0, 5, -0.4), Vector3(26, 12, 0.3))
	for i: int in 2:
		var side: float = -1 if i == 0 else 1
		var jaw: Node3D = Node3D.new()
		add_child(jaw)
		jaw.position = Vector3(OPEN * side, GRIP, CHAIN.z)
		jaw.scale = Vector3.ONE * JAW
		_jaw_casting(jaw, side)
		_jaws.append(jaw)
		_lever(LEFT if i == 0 else RIGHT, side)
	_windlass()
	_make_chain()
	for place: Node in $Lamps.get_children():
		_lamp((place as Node3D).position, 9, 1.9)


# Old paving, each stone settled its own way over one flat collision plane.
func _floor() -> void:
	var near_side: float = 12.0 - GAP.y
	barrier(Vector3(12.0 - near_side * 0.5, -0.6, DEPTH * 0.5), Vector3(near_side, 1.2, DEPTH))
	var far_side: float = GAP.x + 12.0
	barrier(Vector3(far_side * 0.5 - 12.0, -0.6, DEPTH * 0.5), Vector3(far_side, 1.2, DEPTH))
	for edge: float in [GAP.x, GAP.y]:
		var out: float = -0.2 if edge == GAP.x else 0.2
		block(Vector3(edge + out, -0.8, DEPTH * 0.5), Vector3(0.4, 1.4, DEPTH), DARK)
	var row: int = 0
	var z: float = 0.0
	while z < DEPTH:
		var deep: float = 1.45 + 0.35 * sin(row * 4.1)
		var x: float = -12.0 - 1.1 * (row % 2)
		var col: int = 0
		while x < 12.0:
			var wide: float = 2.15 + 0.55 * sin(row * 2.7 + col * 3.9)
			var turn: Basis = Basis(Vector3.UP, 0.022 * sin(row * 7.0 + col * 5.0)
					+ PI * ((row + col) % 2))
			var sunk: float = 0.03 * absf(sin(row * 3.3 + col * 8.1))
			var middle: float = x + wide * 0.5
			var over: bool = x + wide > GAP.x + 0.2 and x < GAP.y - 0.2
			if not over and not fit(MODEL_SLAB, Vector3(middle, -0.09 - sunk, z + deep * 0.5),
					Vector3(wide - 0.05, 0.2, deep - 0.05), turn):
				block(Vector3(middle, -0.1, z + deep * 0.5), Vector3(wide - 0.05, 0.2, deep - 0.05),
						STONE)
			x += wide
			col += 1
		z += deep
		row += 1


# A low broken kerb, so nothing hides the drop or the foot of the chain.
func _parapet() -> void:
	for i: int in 13:
		var x: float = -11.0 + i * 1.84
		if x > GAP.x and x < GAP.y:
			continue
		var height: float = 0.5 - 0.16 * absf(sin(i * 2.3))
		var at: Vector3 = Vector3(x, height * 0.5, 0.05 + 0.06 * sin(i * 5.1))
		var turn: Basis = Basis(Vector3.UP, 0.07 * sin(i * 3.7))
		if not fit(MODEL_SLAB, at, Vector3(1.8, height, 0.62), turn):
			block(at, Vector3(1.8, height, 0.62), DARK, turn)


func _lever(at: Vector3, side: float) -> void:
	var plinth_at: Vector3 = at + Vector3.UP * 0.4
	var plinth_size: Vector3 = Vector3.ONE * 0.8
	barrier(plinth_at, plinth_size)
	if not fit(MODEL_PILLAR, plinth_at, Vector3(0.84, 0.8, 0.84)):
		block(plinth_at, plinth_size, DARK)
	var handle: Node3D = Node3D.new()
	add_child(handle)
	handle.position = at + Vector3.UP
	var shaft_size: Vector3 = Vector3(0.14, 1.2, 0.14)
	if not fit(MODEL_SPOKE, Vector3.ZERO, shaft_size, Basis.IDENTITY, handle):
		chunk(handle, Vector3.ZERO, shaft_size, IRON)
	drum(Vector3.UP * 0.6, 0.085, 0.5, PATINA, Vector3.RIGHT, handle)
	handle.rotation.x = -0.55
	_handles.append(handle)
	pile(at + Vector3(side * 0.9, 0.61, -2), Vector3(0.29, 1.23, 0.29))
	_lamp(at + Vector3(side * 0.9, 1.64, -2), 8)


func _windlass() -> void:
	if not fit(MODEL_BARREL, WINCH + Vector3.UP * 0.62, Vector3(0.95, 1.25, 0.95)):
		drum(WINCH + Vector3.UP * 0.62, 0.45, 1.25, END)
	for y: float in [0.11, 1.03]:
		drum(WINCH + Vector3.UP * y, 0.49, 0.14, PATINA)
	hoop(WINCH + Vector3.UP * 1.25, 0.73, 0.117, PATINA)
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
		drum(spoke * 0.92, 0.075, 0.3, PATINA, Vector3.UP, _capstan)
	for i: int in STEPS:
		var light: MeshInstance3D = chunk(self, Vector3(-0.16 + i * 0.16, 0.8, 3.3),
				Vector3(0.09, 0.09, 0.05), GLOW)
		light.hide()
		_teeth.append(light)


func arrived() -> void:
	if _looked or done("clem_back"):
		return
	_looked = true
	# Low, so the chain stands over the player from the first step.
	player.camera_rig.pitch = deg_to_rad(3.0)
	_look_up()


## The first sight of the chain. The player keeps control: any move or press
## takes the camera straight back, and still does what it was for.
func _look_up() -> void:
	var rig: CameraRig = player.camera_rig
	var settled: Vector3 = _view.rotation
	_view.rotation.x = settled.x + deg_to_rad(29.0)
	rig.hold_shot(_view, true)
	_tilt = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_tilt.tween_interval(0.5)
	_tilt.tween_property(_view, "rotation:x", settled.x, 2.9) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tilt.tween_interval(0.25)
	_tilt.tween_callback(_end_look)


func _end_look() -> void:
	if _tilt:
		_tilt.kill()
		_tilt = null
	if _is_looking():
		player.camera_rig.release_shot()


## Steps back while the lanterns climb, with the same way out as the arrival.
func _look_round(seconds: float) -> void:
	_end_look()
	player.camera_rig.hold_shot(_answer)
	_tilt = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_tilt.tween_property(_answer, "rotation:x", _answer.rotation.x + deg_to_rad(11.0), seconds) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tilt.tween_interval(0.7)
	_tilt.tween_callback(_end_look)


func _is_looking() -> bool:
	return player.camera_rig.held_shot() in [_view, _answer]


func _exit_tree() -> void:
	if is_instance_valid(player) and _is_looking():
		player.camera_rig.release_shot(true)


func _wants_control() -> bool:
	if Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down").length() > 0.2:
		return true
	return player.camera_rig.is_steered() \
			or Input.is_action_just_pressed(&"interact") \
			or Input.is_action_just_pressed(&"ui_accept")


func tick(_delta: float) -> void:
	if _tilt and _wants_control():
		_end_look()
	# Clem keeps to the near side: the gap is the player's to cross.
	follow = done("clem_back") and _clem_hold == 0 and here().x > GAP.y
	if not Input.is_action_pressed(&"interact") or not near(WINCH):
		_turning = false
	if not near(WINCH):
		_queued_turn = false
	if done("chain"):
		return
	if _height < STEPS:
		_wind()
		return
	if _clem_hold == 0 and not (_turn and _turn.is_running()):
		_clem_hold = 1
		send_clem([to_global(RIGHT + Vector3.BACK * 0.85)], 4.2)
	elif _clem_hold == 1 and clem_got_there(to_global(RIGHT)):
		_clem_hold = 2
		throw_lever(_handles[1])
		knock(Grapple.MISS_SOUND, RIGHT, 0.0, 0.7)
		create_tween().tween_callback(func() -> void:
			clem.face_towards(to_global(LEFT))).set_delay(0.9)
	if use(LEFT + Vector3.BACK * 0.6, "Pull"):
		if _clem_hold < 2:
			return
		_seat_jaws(true)
		mark("chain")


func _wind() -> void:
	var tapped: bool = use(WINCH, "Turn")
	if tapped and not done("clem_back"):
		# Too heavy for one.
		var slip: Tween = create_tween()
		slip.tween_property(_capstan, "rotation:y", 0.12, 0.16)
		slip.tween_property(_capstan, "rotation:y", 0.0, 0.3).set_trans(Tween.TRANS_BOUNCE)
		knock(Grapple.MISS_SOUND, WINCH, -4.0, 0.8)
		return
	if _turn and _turn.is_running():
		if tapped and _turn.get_total_elapsed_time() >= 0.45:
			_queued_turn = true
		return
	if not tapped and not _turning and not _queued_turn:
		return
	_queued_turn = false
	_turning = true
	_height += 1
	_voice.haul(_height)
	_loosen()
	_turn = create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	_turn.tween_property(_chain, "position:y", _height * RISE, 0.55)
	_turn.tween_property(_capstan, "rotation:y", _height * PI / 3, 0.55)
	_turn.chain().tween_callback(_click)
	# On its own, so the slower light never holds up the next turn or the levers.
	var brighten: Tween = create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	brighten.tween_property(_shaft, "light_energy", _shaft_at(_height), 0.9)
	brighten.tween_property(_spill, "light_energy", _spill_full * _share(_height), 0.9)
	if _height == STEPS:
		_turning = false


func _click() -> void:
	_teeth[_height - 1].show()
	_voice.catch_tooth()
	player.camera_rig.shake(0.025 + 0.012 * _height, Vector3.UP)


# Rust and grit shaken off the links as they take the load.
func _loosen() -> void:
	_grit.restart()


func _share(turns: int) -> float:
	return 0.55 + 0.45 * float(turns) / STEPS


func _shaft_at(turns: int) -> float:
	return _shaft_full * _share(turns)


func _dim_shaft() -> void:
	_shaft.light_energy = _shaft_at(0)
	_spill.light_energy = _spill_full * _share(0)


func _seat_jaws(animate: bool) -> void:
	for i: int in 2:
		_handles[i].rotation.x = 0.55
		var end: float = -SHUT if i == 0 else SHUT
		if animate:
			create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN) \
					.tween_property(_jaws[i], "position:x", end, 0.5)
		else:
			_jaws[i].position.x = end
	if not animate:
		return
	_voice.close_jaws()
	var tug: Tween = create_tween()
	tug.tween_interval(0.5)
	tug.tween_callback(_jaw_contact)
	tug.tween_interval(HUSH)
	tug.tween_callback(_pull_from_below)
	tug.tween_property(_chain, "position:y", STEPS * RISE, 0.7).set_trans(Tween.TRANS_BACK) \
			.set_ease(Tween.EASE_OUT)
	tug.tween_interval(0.35)
	tug.tween_callback(_wake.bind(true))


func _jaw_contact() -> void:
	_voice.slam()
	_loosen()
	player.camera_rig.shake(0.09, Vector3.UP)


func _pull_from_below() -> void:
	_chain.position.y -= 0.34
	_voice.answer()
	_loosen()
	_set_split(0.0)
	create_tween().tween_method(_set_split, 0.0, 1.0, 0.8)
	create_tween().tween_method(_stir, 0.25, 1.0, 1.2)
	player.camera_rig.shake(0.2, Vector3.UP)
	_look_round(1.6 + LAMP_GAP * _lamps.size())


## The hum from the summit, and the lanterns catching from the levers upwards.
func _wake(animate: bool) -> void:
	if _awake:
		return
	_awake = true
	_hum.start_humming()
	_voice.settle()
	_shaft.light_energy = _shaft_full
	_spill.light_energy = _spill_full
	if not animate:
		_set_split(1.0)
		_stir(1.0)
		_warmth.light_energy = _warmth_full
		for light: OmniLight3D in _lamps:
			_kindle(light, 1.0)
		return
	_clem_hold = 0
	var order: Array[OmniLight3D] = _lamps.duplicate()
	order.sort_custom(func(a: OmniLight3D, b: OmniLight3D) -> bool:
		return a.position.y < b.position.y)
	var rising: Tween = create_tween()
	rising.tween_interval(0.5)
	for light: OmniLight3D in order:
		rising.tween_callback(_catch_lamp.bind(light))
		rising.tween_interval(LAMP_GAP)
	create_tween().tween_property(_warmth, "light_energy", _warmth_full,
			0.5 + LAMP_GAP * order.size()).set_trans(Tween.TRANS_SINE)


func _catch_lamp(light: OmniLight3D) -> void:
	_voice.catch_flame(light.global_position)
	# Flares past its settled glow, the way a wick does.
	var flare: Tween = create_tween()
	flare.tween_method(func(amount: float) -> void: _kindle(light, amount), 0.0, 1.5, 0.16)
	flare.tween_method(func(amount: float) -> void: _kindle(light, amount), 1.5, 1.0, 0.5)


func _kindle(light: OmniLight3D, amount: float) -> void:
	light.light_energy = 3.6 * amount
	if _panes.has(light):
		_panes[light].emission_energy_multiplier = 1.65 * amount


# Every lantern here starts cold, the lift's included. See _wake.
func _lamp(at: Vector3, reach: float, size: float = 0.9) -> void:
	super._lamp(at, reach, size)
	var light: OmniLight3D = get_child(-1) as OmniLight3D
	light.light_volumetric_fog_energy = 0.4
	_lamps.append(light)
	var model: Node = get_child(-2)
	for child: Node in model.find_children("*", "MeshInstance3D", true, false):
		var glass: StandardMaterial3D = \
				(child as MeshInstance3D).material_override as StandardMaterial3D
		if glass and glass.emission_enabled:
			_panes[light] = glass
	_kindle(light, 0.0)


func _set_split(amount: float) -> void:
	if _split_link:
		_split_link.set_instance_shader_parameter(&"split", amount)
	if _split_fallback:
		_split_fallback.visible = amount > 0.0


# How hard the rings run out over the water.
func _stir(amount: float) -> void:
	var water: ShaderMaterial = _water.mesh.surface_get_material(0) as ShaderMaterial
	water.set_shader_parameter(&"stir", amount)


func _make_chain() -> void:
	_chain = Node3D.new()
	add_child(_chain)
	_chain.position = CHAIN
	var rust: ShaderMaterial = null
	var iron: ArrayMesh
	for i: int in range(-3, 7):
		var link: Node3D = Node3D.new()
		_chain.add_child(link)
		link.scale = Vector3.ONE * LINK
		# The forged mesh has thicker crowns than the fallback. At 5.77 m the
		# crossing inner faces touch at the same 3.9 m pitch in both orientations.
		var forged: Node3D = fit(MODEL_LINK, Vector3.ZERO, Vector3(3.2, 5.77, 1.03),
				Basis.IDENTITY, link)
		if forged:
			for child: Node in forged.find_children("*", "MeshInstance3D", true, false):
				var mesh: MeshInstance3D = child as MeshInstance3D
				if not rust:
					rust = _rusted(mesh)
				mesh.material_override = rust
				mesh.set_instance_shader_parameter(&"seed", i * 0.317)
				if i == 1:
					_split_link = mesh
		else:
			if not iron:
				iron = _forged_link()
			var fallback: MeshInstance3D = MeshInstance3D.new()
			fallback.mesh = iron
			link.add_child(fallback)
		link.position.y = GRIP - STEPS * RISE + i * PITCH
		link.rotation.y = deg_to_rad(25.0) + (PI / 2 if i % 2 != 0 else 0.0)
		if i == 0:
			var centre: float = 1.08 if forged else 1.2
			var radius: float = 0.64 if forged else 0.53
			_collar(link, centre + radius)
		elif i == 1 and not forged:
			_split_fallback = Node3D.new()
			link.add_child(_split_fallback)
			_split_fallback.hide()
			chunk(_split_fallback, Vector3(1.2, 0.2, 0.4), Vector3(0.8, 0.1, 0.09), GLOW)


# One brass band round both sides of the link, riveted, to sit in the jaws.
func _collar(link: Node3D, reach: float) -> void:
	var band: CylinderMesh = CylinderMesh.new()
	band.radial_segments = 48
	band.top_radius = reach
	band.bottom_radius = reach
	band.height = 0.5
	band.material = Finish.surface(GOLD, false)
	var view: MeshInstance3D = MeshInstance3D.new()
	view.mesh = band
	link.add_child(view)
	for y: float in [-0.25, 0.25]:
		hoop(Vector3.UP * y, reach + 0.05, 0.16, GOLD, Vector3.UP, link)
	for i: int in 16:
		var out: Vector3 = Vector3.BACK.rotated(Vector3.UP, TAU * i / 16.0)
		drum(out * reach, 0.065, 0.09, PATINA, out, link)


# Dry and warm underfoot. The shared slabs are lacquered for the wet rooms.
func _dampen(mesh: MeshInstance3D, path: String) -> void:
	super._dampen(mesh, path)
	if _wet_surfaces.has(path):
		_wet_surfaces[path].albedo_color = Color(0.86, 0.68, 0.66)
		_wet_surfaces[path].roughness = 0.93
		_wet_surfaces[path].metallic_specular = 0.2
		_wet_surfaces[path].normal_scale = 0.4


# The shared masonry is painted blue for the flooded rooms. This rock is violet.
func fit(path: String, at: Vector3, size: Vector3, axes: Basis = Basis.IDENTITY,
		parent: Node3D = self) -> Node3D:
	var model: Node3D = super.fit(path, at, size, axes, parent)
	if model and path == MODEL_ARCH:
		for child: Node in model.find_children("*", "MeshInstance3D", true, false):
			var mesh: MeshInstance3D = child as MeshInstance3D
			var plain: StandardMaterial3D = mesh.get_active_material(0) as StandardMaterial3D
			if plain:
				plain = plain.duplicate() as StandardMaterial3D
				plain.albedo_color = Color(1.05, 0.83, 0.74)
				plain.roughness = 0.93
				mesh.material_override = plain
	return model


func _rusted(mesh: MeshInstance3D) -> ShaderMaterial:
	var plain: StandardMaterial3D = mesh.get_active_material(0) as StandardMaterial3D
	var rust: ShaderMaterial = ShaderMaterial.new()
	rust.shader = OLD_IRON
	if plain:
		rust.set_shader_parameter(&"albedo_texture", plain.albedo_texture)
		rust.set_shader_parameter(&"normal_texture", plain.normal_texture)
	var paint: ShaderMaterial = Finish.surface(STONE) as ShaderMaterial
	rust.set_shader_parameter(&"brush", paint.get_shader_parameter(&"brush"))
	return rust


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
