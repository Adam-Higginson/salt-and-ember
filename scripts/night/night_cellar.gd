extends Node3D
## The cellar under Nell's kitchen (#834): somewhere to go down to for the
## chocolate and the milk, with the kitchen floor for a ceiling. The way down is
## scripts/night/cellar_stairs.gd, through the cupboard doors. The room itself is
## modelled by tools/props/cellar.py and furnished with painted things we already
## have; this gives it its solid parts, its feet and its light.

const NightStage = preload("res://scripts/night/night_stage.gd")
const HangingThing = preload("res://scripts/night/hanging_thing.gd")
const PaintedProp = preload("res://scripts/art/painted_prop.gd")
const ROOM: PackedScene = preload("res://assets/placeholder/night/cellar.glb")
const TIN_MODEL: PackedScene = preload("res://assets/placeholder/night/chocolate_tin.glb")
const MILK_MODEL: PackedScene = preload("res://assets/placeholder/night/milk_bottle.glb")
const BARREL: PackedScene = preload("res://scenes/prototype/props/barrel.tscn")
const CRATE: PackedScene = preload("res://scenes/prototype/props/crate.tscn")
const GARLIC: PackedScene = preload("res://scenes/prototype/dressing/garlic_braid.tscn")
const HERBS: PackedScene = preload("res://scenes/prototype/dressing/hanging_herbs.tscn")
const LEEKS: PackedScene = preload("res://scenes/prototype/dressing/nells_carrots_leeks.tscn")
const TABLE: PackedScene = preload("res://scenes/prototype/dressing/nells_table.tscn")
const THUMP: AudioStream = preload("res://assets/audio/combat/cloth2.ogg")
const CREAK: AudioStream = preload("res://assets/audio/ui/wood.wav")
const LOGS: PackedScene = preload("res://scenes/prototype/dressing/log_basket.tscn")
const BOOKCASE: String = "res://assets/third_party/meshy/bookshelf_empty/model/model.glb"
const CROCKS: String = "res://assets/third_party/meshy/crock_shelf/model/model.glb"
const COIL: String = "res://assets/third_party/meshy/rope_coil/model/model.glb"
## The bookcases that make the pantry. tools/props/cellar.py stands the jars on
## their boards, so it has these numbers too.
const CASES: Array[float] = [-0.93, 0.2, 1.33]
const CASE_SIZE: Vector3 = Vector3(1.12, 2.05, 0.46)
## Down here for longer than the ones on deck, and damper.
const AGED: Color = Color(0.66, 0.68, 0.74)
const FLOOR_LIGHT: Shader = preload("res://shaders/floor_light.gdshader")
const STEP: AudioStream = preload("res://assets/audio/combat/footstep02.ogg")
const HEAVY: AudioStream = preload("res://assets/audio/combat/impactPunch_medium_001.ogg")

## Where its near wall's middle is in the cottage. It lies along the kitchen, its
## far end under the hearth.
const PLACE: Vector3 = Vector3(-2.3, -2.6, -1.3)
## Lamps upstairs that throw no shadows would shine straight through the floor, so
## what is down here is on a layer of its own that they leave out.
const LAYER: int = 1 << 15
## The doorway at the bottom of the stairs, from side to side.
const DOORWAY: Vector2 = Vector2(-1.8, -0.8)
const HALF_WIDTH: float = 2.4
const DEPTH: float = 7.2
const HEAD_ROOM: float = 2.35
const MILK: Vector3 = Vector3(-1.8, 0.69, -2.75)
const TIN: Vector3 = Vector3(0.3, 1.184, -6.75)
## Where the two upstairs are, along the gaps in the boards. The third comes in
## from the side the front door is on.
const CLEM_AT: float = 1.35
const OTIS_AT: float = 0.55
const THIRD_FROM: float = -2.6
const THIRD_AT: float = -1.0
## The ham hanging under where the third one stops. It swings, and nothing down
## here has touched it.
const HAM_BY_THE_THIRD: int = 4
## An old kitchen table, with room under it.
const TABLE_AT: Vector3 = Vector3(1.0, 0.0, -3.45)
## How wide somebody is, and how tall.
const SOMEBODY: Vector2 = Vector2(0.24, 1.42)

var _gaps: Array[ShaderMaterial] = []
var _feet: Vector3 = Vector3(CLEM_AT, OTIS_AT, -50.0)
## What there is to fetch.
var milk: Node3D
var tin: Node3D
var _room: Node3D
var _dust: CPUParticles3D
## Whoever may walk into what hangs down here.
var visitors: Array[Node3D] = []
var _hanging: Dictionary[Node3D, HangingThing] = {}
var _were: Dictionary[Node3D, Vector3] = {}
var _quiet: float = 0.0
var _time: float = 0.0
## The house's lamps that would light the cellar.
var _upstairs: Array[Light3D] = []


func _init() -> void:
	_room = PaintedProp.make(ROOM)
	add_child(_room)
	milk = PaintedProp.make(MILK_MODEL)
	add_child(milk)
	milk.position = MILK
	tin = PaintedProp.make(TIN_MODEL)
	add_child(tin)
	tin.position = TIN
	_furnish()
	var middle: float = -DEPTH * 0.5
	_solid(Vector3(0, -0.1, middle + 0.8), Vector3(5.2, 0.2, DEPTH + 1.8))
	for side: float in [-1.0, 1.0]:
		_solid(Vector3(side * (HALF_WIDTH + 0.12), 1.17, middle), Vector3(0.3, 2.34, DEPTH))
	_solid(Vector3(0, 1.17, -DEPTH), Vector3(5.2, 2.34, 0.3))
	_solid(Vector3(0, HEAD_ROOM + 0.06, middle), Vector3(5.2, 0.1, DEPTH))
	# The wall the stairs come through, either side of the doorway and over it.
	_solid(Vector3((DOORWAY.x - 2.6) * 0.5, 1.17, 0.15), Vector3(DOORWAY.x + 2.6, 2.34, 0.3))
	_solid(Vector3((DOORWAY.y + 2.6) * 0.5, 1.17, 0.15), Vector3(2.6 - DOORWAY.y, 2.34, 0.3))
	_solid(Vector3((DOORWAY.x + DOORWAY.y) * 0.5, 2.17, 0.15), Vector3(1.0, 0.34, 0.3))
	# What stands along the walls, in as few boxes as will keep you out of it.
	_solid(Vector3(-2.0, 0.45, -2.9), Vector3(0.95, 0.9, 1.4))
	_solid(Vector3(0.2, 1.0, -6.82), Vector3(3.8, 2.0, 0.6))
	_solid(Vector3(-2.0, 0.6, -5.0), Vector3(1.0, 1.2, 2.0))
	_solid(Vector3(2.0, 0.6, -5.0), Vector3(0.9, 1.2, 1.5))
	_solid(Vector3(1.95, 0.6, -1.5), Vector3(1.0, 1.2, 2.4))
	_solid(TABLE_AT + Vector3(0, 0.37, 0), Vector3(1.8, 0.74, 0.86))
	for z: float in [-5.75, -6.2]:
		_gaps.append(_gap(z))
		_shine_through(z)
	_dust = CPUParticles3D.new()
	_dust.emitting = false
	_dust.one_shot = true
	_dust.amount = 26
	_dust.lifetime = 2.4
	_dust.explosiveness = 0.55
	_dust.direction = Vector3.DOWN
	_dust.spread = 14.0
	_dust.gravity = Vector3(0, -0.55, 0)
	_dust.initial_velocity_max = 0.2
	_dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_dust.emission_box_extents = Vector3(0.14, 0.01, 0.2)
	var mote: SphereMesh = SphereMesh.new()
	mote.radius = 0.006
	mote.height = 0.012
	mote.radial_segments = 6
	mote.rings = 3
	mote.material = NightStage.paint(Color("cbb48c"), 0.5)
	_dust.mesh = mote
	add_child(_dust)


func _furnish() -> void:
	for x: float in CASES:
		_model(BOOKCASE, Vector3(x, 0.0, -6.78), CASE_SIZE, 0.0)
	_model(CROCKS, Vector3(-2.18, 1.12, -2.9), Vector3(1.0, 0.65, 0.34), PI * 0.5)
	_model(COIL, Vector3(-1.5, 0.0, -3.75), Vector3(0.5, 0.13, 0.5), 0.4)
	_model(COIL, Vector3(-1.95, 0.47, -1.98), Vector3(0.38, 0.1, 0.38), 2.0)
	_put(BARREL, Vector3(-2.0, 0.0, -4.35), 0.9, 1.0)
	_put(BARREL, Vector3(-2.06, 0.0, -5.05), 0.78, 2.4)
	_put(BARREL, Vector3(1.98, 0.0, -4.6), 0.92, 3.1)
	_put(BARREL, Vector3(2.04, 0.0, -5.3), 0.82, 4.4)
	_put(BARREL, Vector3(1.98, 0.0, -2.25), 0.88, 5.2)
	_put(CRATE, Vector3(1.98, 0.0, -1.15), 0.84, 0.12)
	_put(CRATE, Vector3(2.0, 0.51, -1.13), 0.62, -0.2)
	_put(CRATE, Vector3(-1.95, 0.0, -1.98), 0.76, 0.1)
	_put(CRATE, Vector3(-1.5, 0.0, -5.5), 0.62, 0.55)
	_put(LEEKS, Vector3(1.98, 0.89, -1.13), 0.85, 1.3)
	_put(LOGS, Vector3(-1.98, 0.0, -0.75), 1.0, 0.7)
	_put(TABLE, TABLE_AT, 0.95, PI)
	_hang(GARLIC, Vector3(-2.14, 1.9, -1.85), 1.15, 0.6, 0.0)
	_hang(GARLIC, Vector3(-2.14, 1.84, -1.62), 0.95, 2.2, 0.0)
	_hang(HERBS, Vector3(-2.08, 1.82, -1.2), 1.0, PI * 0.5, 0.0)
	_hang(HERBS, Vector3(-2.08, 1.84, -4.6), 1.05, PI * 0.5, 0.0)
	# From the beams, where you have to duck past them.
	_hang(GARLIC, Vector3(0.15, 2.3, -1.75), 1.2, 1.1, 0.42)
	_hang(GARLIC, Vector3(0.32, 2.3, -1.85), 1.0, 2.7, 0.3)
	_hang(HERBS, Vector3(-0.75, 2.3, -2.7), 1.0, 0.5, 0.36)
	for i: int in 5:
		var ham: Node3D = _room.get_node_or_null("Ham%d" % (i + 1)) as Node3D
		if ham != null:
			_hanging[ham] = HangingThing.new(0.86, 0.17)


# On a cord [param cord] long from [param hook], and free to swing.
func _hang(scene: PackedScene, hook: Vector3, size: float, turn: float, cord: float) -> void:
	var from: Node3D = Node3D.new()
	from.position = hook
	add_child(from)
	var tall: float = (0.63 if scene == GARLIC else 0.6) * size
	var thing: Node3D = scene.instantiate() as Node3D
	thing.transform = Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * size),
			Vector3.DOWN * (cord + tall))
	from.add_child(thing)
	if cord > 0.0:
		var string: MeshInstance3D = MeshInstance3D.new()
		var line: CylinderMesh = CylinderMesh.new()
		line.top_radius = 0.006
		line.bottom_radius = 0.006
		line.height = cord + 0.03
		line.radial_segments = 6
		line.material = NightStage.paint(Color("8a6a42"))
		string.mesh = line
		string.position.y = -cord * 0.5
		from.add_child(string)
	var swings: HangingThing = HangingThing.new(cord + tall * 0.6,
			0.07 if scene == GARLIC else 0.15, 0.8)
	# You brush through the ends of it long before you reach the middle.
	swings.reach = cord + tall
	if hook.x < 0.4 - HALF_WIDTH:
		swings.wall = Vector2.RIGHT
	_hanging[from] = swings


func _put(scene: PackedScene, at: Vector3, size: float, turn: float) -> void:
	var thing: Node3D = scene.instantiate() as Node3D
	thing.transform = Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * size), at)
	if scene == BARREL or scene == CRATE:
		for model: Node in thing.find_children("*", "ThirdPartyModel", true, false):
			(model as ThirdPartyModel).tint = AGED
	add_child(thing)


# One of our painted models, stretched to [param size].
func _model(path: String, at: Vector3, size: Vector3, turn: float) -> void:
	var thing: ThirdPartyModel = ThirdPartyModel.new()
	thing.path = path
	thing.fit_size = size
	thing.stretch = true
	thing.tint = AGED
	thing.position = at
	thing.rotation.y = turn
	add_child(thing)


## Puts it under [param house]. The lamps are put right when the night is over.
func fit(house: Node3D) -> void:
	for lamp: Node in house.find_children("*", "Light3D", true, false):
		if (lamp as Light3D).light_cull_mask & LAYER:
			_upstairs.append(lamp as Light3D)
	shut_out_lamps()
	add_to_group(PictureDetail.MINDS_LAMPS_GROUP)
	house.add_child(self)
	position = PLACE
	rotation.y = -PI * 0.5
	for part: Node in find_children("*", "VisualInstance3D", true, false):
		if not part is Light3D:
			(part as VisualInstance3D).layers = LAYER


func _exit_tree() -> void:
	for light: Light3D in _upstairs:
		if is_instance_valid(light):
			light.light_cull_mask |= LAYER
	_upstairs.clear()


## Leaves the cellar out of every lamp upstairs that throws no shadow now, and
## gives it back to those that do: the floor stops those by itself. Asked again
## whenever the player changes the lamp shadows (#928).
func shut_out_lamps() -> void:
	for light: Light3D in _upstairs:
		if not is_instance_valid(light):
			continue
		if light.shadow_enabled:
			light.light_cull_mask |= LAYER
		else:
			light.light_cull_mask &= ~LAYER


## Where [param place] in the cellar is in the house.
func up(place: Vector3) -> Vector3:
	return transform * place


func _process(delta: float) -> void:
	_time += delta
	var i: int = 0
	for hook: Node3D in _hanging:
		i += 1
		_hanging[hook].advance(delta)
		# Never quite still: there is always a draught.
		var lean: Vector2 = _hanging[hook].lean()
		hook.rotation.x = lean.x + cos(_time * 1.6 + i * 1.3) * 0.008
		hook.rotation.z = lean.y + sin(_time * 1.9 + i * 2.1) * 0.012


# Walk into one and it swings.
func _physics_process(delta: float) -> void:
	_quiet -= delta
	for who: Node3D in visitors:
		if not is_instance_valid(who):
			continue
		var feet: Vector3 = to_local(who.global_position)
		var pace: Vector3 = (feet - _were[who]) / delta if _were.has(who) else Vector3.ZERO
		_were[who] = feet
		# Somebody put there by a cut didn't walk there.
		if feet.y > 0.6 or pace.length() > 12.0:
			continue
		for hook: Node3D in _hanging:
			var thing: HangingThing = _hanging[hook]
			# Over their heads.
			if hook.position.y - thing.reach > feet.y + SOMEBODY.y:
				continue
			var hit: float = thing.meet(Vector2(feet.x - hook.position.x, feet.z - hook.position.z),
					SOMEBODY.x, Vector2(pace.x, pace.z))
			if hit > 0.5 and _quiet <= 0.0:
				_quiet = 0.5
				_sound(THUMP, hook.position + Vector3.DOWN * thing.drop, -10.0, 0.6)
				_sound(CREAK, hook.position, -12.0, randf_range(0.7, 0.9))


# Each its own body: a camera whose arm starts inside one of a body's shapes
# passes through all the others.
func _solid(at: Vector3, size: Vector3) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.add_to_group(&"walkable")
	add_child(body)
	var shape: CollisionShape3D = CollisionShape3D.new()
	var solid: BoxShape3D = BoxShape3D.new()
	solid.size = size
	shape.shape = solid
	shape.position = at
	body.add_child(shape)


# The kitchen's warmth leaning in through a gap, just enough to find the shelf by.
func _shine_through(z: float) -> void:
	for x: float in [-0.75, 0.55]:
		var beam: SpotLight3D = SpotLight3D.new()
		beam.light_color = Color("ffb566")
		beam.light_energy = 1.6
		beam.spot_range = 3.0
		beam.spot_angle = 24.0
		beam.light_volumetric_fog_energy = 2.0
		add_child(beam)
		beam.position = Vector3(x, HEAD_ROOM - 0.02, z)
		beam.rotation = Vector3(-PI * 0.5 - 0.22, 0, 0)


func _gap(z: float) -> ShaderMaterial:
	var light: ShaderMaterial = ShaderMaterial.new()
	light.shader = FLOOR_LIGHT
	light.set_shader_parameter(&"feet", _feet)
	var strip: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(HALF_WIDTH * 2.0 - 0.3, 0.01, 0.022)
	box.material = light
	strip.mesh = box
	strip.position = Vector3(0, HEAD_ROOM + 0.012, z)
	add_child(strip)
	return light


## Moves one pair of feet (0 Clem, 1 Otis, 2 the third) along the boards.
func tread(who: int, to: float, heavy: bool = false) -> void:
	_feet[who] = to
	for light: ShaderMaterial in _gaps:
		light.set_shader_parameter(&"feet", _feet)
	_sound(HEAVY if heavy else STEP, Vector3(to, HEAD_ROOM, -5.9), 0.0 if heavy else -11.0,
			0.62 if heavy else 1.25)


func _sound(clip: AudioStream, at: Vector3, db: float, pitch: float) -> void:
	var spot: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	add_child(spot)
	spot.position = at
	spot.stream = clip
	spot.pitch_scale = pitch
	spot.volume_db = db
	spot.unit_size = 5.0
	spot.finished.connect(spot.queue_free)
	spot.play()


func dust(at: float) -> void:
	_dust.position = Vector3(at, HEAD_ROOM - 0.02, -5.95)
	_dust.restart()
	var ham: Node3D = _room.get_node_or_null("Ham%d" % (HAM_BY_THE_THIRD + 1)) as Node3D
	if ham != null:
		_hanging[ham].speed = Vector2(0.34, 0.12)
