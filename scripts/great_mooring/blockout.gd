@tool
extends Node3D
## Batch static details by finish. Keep collision independent of the painted trim.

const Finish = preload("res://scripts/great_mooring/finish.gd")
const CURRENT: Shader = preload("res://shaders/great_mooring/current.gdshader")
const MODEL_SHUTTER: String = "res://assets/third_party/tripo/great_mooring/liftshutter.glb"
const MODEL_MAW: String = "res://assets/third_party/tripo/great_mooring/maw.glb"
const MODEL_BASALT: String = "res://assets/third_party/tripo/great_mooring/basalt.glb"
const MODEL_OAK: String = "res://assets/third_party/tripo/great_mooring/oak.glb"
## The same lantern as everywhere else on the island, without its cord.
const LANTERN: PackedScene = preload("res://scenes/prototype/props/hand_lamp.tscn")
## Its glass, glowing more than up above: down here it has to be seen from across a hall.
const LANTERN_GLASS: Material = preload("res://assets/placeholder/materials/deep_lantern_glass.tres")
const MODEL_VALVE: String = "res://assets/third_party/tripo/great_mooring/valve.glb"
const MODEL_PILLAR: String = "res://assets/third_party/tripo/great_mooring/pillar.glb"
const MODEL_HUB: String = "res://assets/third_party/tripo/great_mooring/hub.glb"
const MODEL_BUCKET: String = "res://assets/third_party/tripo/great_mooring/bucket.glb"
const MODEL_SPOKE: String = "res://assets/third_party/tripo/great_mooring/spoke.glb"
const MODEL_ARCH: String = "res://assets/third_party/tripo/great_mooring/arch.glb"
const MODEL_DECK: String = "res://assets/third_party/tripo/great_mooring/deck.glb"
const MODEL_RAIL: String = "res://assets/third_party/tripo/great_mooring/rail.glb"
const MODEL_SLUICE_LEAF: String = "res://assets/third_party/tripo/great_mooring/sluiceleaf.glb"
const MODEL_SLUICE_ROLLER: String = "res://assets/third_party/tripo/great_mooring/sluiceroll.glb"
const MODEL_SLUICE_HEADER: String = "res://assets/third_party/tripo/great_mooring/sluicebeam.glb"
const MODEL_SLUICE_STAND: String = "res://assets/third_party/tripo/great_mooring/sluicestand.glb"
const MODEL_GATE: String = "res://assets/third_party/tripo/great_mooring/gate.glb"
const MODEL_CROSS_PLANK: String = "res://assets/third_party/tripo/great_mooring/crossplank.glb"
const MODEL_POOL_RAIL: String = "res://assets/third_party/tripo/great_mooring/poolrail.glb"
const MODEL_POOL_GATE: String = "res://assets/third_party/tripo/great_mooring/poolgate.glb"
const MODEL_POOL_CLIFF: String = "res://assets/third_party/tripo/great_mooring/poolcliff.glb"
const MODEL_MOSS: String = "res://assets/third_party/tripo/great_mooring/crossmoss.glb"
const MODEL_WEIGHT: String = "res://assets/third_party/tripo/great_mooring/balancesinker.glb"
const MODEL_BALLAST: String = "res://assets/third_party/tripo/great_mooring/balancecase.glb"
const MODEL_PAN: String = "res://assets/third_party/tripo/great_mooring/balancepan.glb"
const MODEL_PULLEY: String = "res://assets/third_party/tripo/great_mooring/pulley.glb"
const MODEL_SLAB: String = "res://assets/third_party/tripo/great_mooring/slab.glb"
const MODEL_BENCH: String = "res://assets/third_party/tripo/great_mooring/bench.glb"
const MODEL_LINK: String = "res://assets/third_party/tripo/great_mooring/link.glb"
const MODEL_JAW: String = "res://assets/third_party/tripo/great_mooring/jaw.glb"
const MODEL_ROOT: String = "res://assets/third_party/tripo/great_mooring/root.glb"
const MODEL_WALL: String = "res://assets/third_party/tripo/great_mooring/wall.glb"
const MODEL_CAPSTAN: String = "res://assets/third_party/tripo/mooring_capstan/capstan.glb"
const MODEL_ANCHOR: String = "res://assets/third_party/tripo/mooring_anchor/anchor.glb"
const MODEL_CLASP: String = "res://assets/third_party/tripo/mooring_clasp/clasp.glb"
const MODEL_BLOCK: String = "res://assets/third_party/tripo/mooring_block/block.glb"
const MODEL_PLUG: String = "res://assets/third_party/tripo/mooring_plug/plug.glb"
const MODEL_RIB: String = "res://assets/third_party/tripo/mooring_arch/arch.glb"
const MODEL_RIB_OLD: String = "res://assets/third_party/tripo/mooring_broken/broken.glb"
const MODEL_NICHE: String = "res://assets/third_party/tripo/mooring_niche/niche.glb"
const MODEL_RUBBLE: String = "res://assets/third_party/tripo/mooring_rubble/rubble.glb"
const MODEL_BARREL: String = "res://assets/third_party/tripo/great_mooring/barrel.glb"
const MODEL_PLATE: String = "res://assets/third_party/tripo/great_mooring/plate.glb"
const MODEL_BASKET: String = "res://assets/third_party/tripo/great_mooring/basket.glb"
const MODEL_FISH: String = "res://assets/third_party/tripo/great_mooring/fish.glb"
const MODEL_BOWL: String = "res://assets/third_party/tripo/great_mooring/bowl.glb"
const MODEL_GRILLE: String = "res://assets/third_party/tripo/great_mooring/grille.glb"
const MODEL_SHELF: String = "res://assets/third_party/tripo/great_mooring/shelf.glb"
const OAK: Color = Color("a27252")
const END: Color = Color("6f4938")
const BOARD: Color = Color("cc9968")
const STONE: Color = Color("78818a")
const DARK: Color = Color("354354")
const EARTH: Color = Color("1d1f1a")
const IRON: Color = Color("3f3938")
const GOLD: Color = Color("e7a646")
const GLOW: Color = Color("ffb658")

## What the cut stone is washed with: warm near the daylight, violet at the roots.
var masonry: Color = Color("c9a9c8")
var _groups: Dictionary[Color, Array] = {}
var _wet_surfaces: Dictionary[String, StandardMaterial3D] = {}
var _kit: Dictionary[String, PackedScene] = {}
var _solid: StaticBody3D
var _built: bool = false


func _ready() -> void:
	build()
	_built = true
	if _solid:
		add_child(_solid)
	for color: Color in _groups:
		var surface: Material = coating(color)
		var cube: BoxMesh = BoxMesh.new()
		cube.material = surface
		var batch: MultiMesh = MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = cube
		batch.instance_count = _groups[color].size()
		for i: int in batch.instance_count:
			var pose: Transform3D = _groups[color][i]
			batch.set_instance_transform(i, pose)
		var view: MultiMeshInstance3D = MultiMeshInstance3D.new()
		if surface is ShaderMaterial and (surface as ShaderMaterial).shader == CURRENT:
			view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		view.multimesh = batch
		add_child(view)
	_groups.clear()


func build() -> void:
	pass


func block(at: Vector3, size: Vector3, color: Color, axes: Basis = Basis.IDENTITY,
		solid: bool = false) -> void:
	if not _groups.has(color):
		_groups[color] = []
	_groups[color].append(Transform3D(axes.scaled_local(size), at))
	if solid:
		barrier(at, size, axes)


func barrier(at: Vector3, size: Vector3, axes: Basis = Basis.IDENTITY) -> void:
	if not _solid:
		_solid = StaticBody3D.new()
		# Joins the room once it is whole: every shape added to a body already in the
		# world makes the physics rebuild all of it.
		if _built:
			add_child(_solid)
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = size
	var collision: CollisionShape3D = CollisionShape3D.new()
	collision.shape = shape
	collision.transform = Transform3D(axes, at)
	_solid.add_child(collision)


func span(a: Vector3, b: Vector3, width: float, depth: float, color: Color) -> void:
	var axis: Vector3 = (b - a).normalized()
	var up: Vector3 = Vector3.UP if absf(axis.y) < 0.999 else Vector3.RIGHT
	block((a + b) * 0.5, Vector3(width, depth, a.distance_to(b)), color,
			Basis.looking_at(axis, up))


func drum(at: Vector3, radius: float, length: float, color: Color,
		axis: Vector3 = Vector3.UP, holder: Node3D = self) -> void:
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.radial_segments = 24
	mesh.height = length
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.material = Finish.surface(color, false)
	var view: MeshInstance3D = MeshInstance3D.new()
	view.mesh = mesh
	view.transform = Transform3D(Basis(Quaternion(Vector3.UP, axis)), at)
	holder.add_child(view)


func ring(at: Vector3, radius: float, normal: Vector3, holder: Node3D = self) -> void:
	var mesh: TorusMesh = TorusMesh.new()
	mesh.outer_radius = radius
	mesh.inner_radius = radius * 0.68
	mesh.rings = 24
	mesh.ring_segments = 8
	mesh.material = Finish.surface(GOLD, false)
	var view: MeshInstance3D = MeshInstance3D.new()
	view.mesh = mesh
	view.transform = Transform3D(Basis(Quaternion(Vector3.UP, normal)), at)
	holder.add_child(view)


# Mill Hall fittings share the hook centres and clearances of the plain rings.
func forged_ring(at: Vector3, radius: float, normal: Vector3) -> void:
	var mesh: TorusMesh = TorusMesh.new()
	mesh.inner_radius = 0.68
	mesh.outer_radius = 1.0
	mesh.rings = 64
	mesh.ring_segments = 12
	var brass: ShaderMaterial = ShaderMaterial.new()
	brass.shader = preload("res://shaders/great_mooring/forged_brass.gdshader")
	var base: ShaderMaterial = Finish.surface(GOLD, false) as ShaderMaterial
	brass.set_shader_parameter(&"wash", base.get_shader_parameter(&"brush"))
	brass.set_shader_parameter(&"phase", at.dot(Vector3(2.4, 1.8, 0.7)))
	mesh.material = brass
	var view: MeshInstance3D = MeshInstance3D.new()
	view.mesh = mesh
	view.transform = Transform3D(Basis(Quaternion(Vector3.UP, normal)) * radius, at)
	add_child(view)


## The island's own lantern, [param size] metres tall, with its middle at the holder's
## origin and burning. The room has its own lights, so the lantern's stays off.
func lantern_view(holder: Node3D, size: float) -> Node3D:
	var view: Node3D = LANTERN.instantiate() as Node3D
	# The scene hangs from its ring: its body is 0.5 m tall and its middle 0.53 m down.
	view.scale = Vector3.ONE * size * 2.0
	view.position.y = 0.53 * size * 2.0
	(view.get_node(^"Glass") as GeometryInstance3D).material_override = LANTERN_GLASS
	view.ready.connect(_settle_lantern.bind(view), CONNECT_ONE_SHOT)
	holder.add_child(view)
	return view


## Brings a lantern's flame up or down, 0 (cold) to 1, without the light in its scene.
func burn_lantern(view: Node3D, amount: float) -> void:
	var lantern: Lantern = view as Lantern
	if lantern:
		lantern.set_glow(amount)
	(view.get_node(^"Light") as Node3D).hide()


func _settle_lantern(view: Node3D) -> void:
	# A place puts all of its own lanterns out or on together. Not these.
	if view.is_in_group(Lantern.GROUP):
		view.remove_from_group(Lantern.GROUP)
	view.set_physics_process(false)
	burn_lantern(view, 1.0)


func _lamp(at: Vector3, reach: float, size: float = 0.9) -> void:
	lantern_view(self, size).position += at + Vector3.UP * 0.09
	var light: OmniLight3D = OmniLight3D.new()
	light.position = at
	light.light_color = Color("ffae56")
	light.light_energy = 3.1
	light.light_specular = 0.2
	light.omni_range = reach
	add_child(light)


func coating(color: Color) -> Material:
	if color not in [Color("56aba8"), Color("11889d"), Color("128e96"), Color("0c445b"), Color("0d394c"),
			Color("17778d"), Color("57c8df"), Color("86dae3")]:
		return Finish.surface(color)
	var water: ShaderMaterial = ShaderMaterial.new()
	water.shader = CURRENT
	water.set_shader_parameter(&"body", color)
	water.set_shader_parameter(&"cascade", color == Color("57c8df"))
	var base: ShaderMaterial = Finish.surface(BOARD) as ShaderMaterial
	water.set_shader_parameter(&"wash", base.get_shader_parameter(&"brush"))
	return water


## Clusters drape over the local front edge. Leaves share the static room batches.
func moss(at: Vector3, width: float, drop: float, axes: Basis = Basis.IDENTITY) -> void:
	if fit(MODEL_ROOT, at - Vector3.UP * drop * 0.37,
			Vector3(width, drop, clampf(width * 0.29, 0.17, 0.57)), axes):
		return
	var leaf: Color = Color("7d933b")
	var shade: Color = Color("4b6229")
	var count: int = maxi(3, ceili(width * 8))
	for i: int in count:
		var phase: float = i * 7.72 + at.x * 6.9 + at.z * 3.22
		var x: float = width * ((i + 0.5) / count - 0.5)
		var start: Vector3 = at + axes.x * x + axes.z * 0.024
		var length: float = drop * (0.22 + 0.77 * pow(absf(sin(phase)), 6))
		block(start - axes.z * 0.065, Vector3(0.17, 0.055, 0.24), shade, axes)
		for j: int in maxi(2, ceili(length * 9)):
			var side: float = -1.0 if j % 2 == 0 else 1.0
			var point: Vector3 = start + axes * Vector3(0.046 * side, -j * 0.103, 0.04)
			var tilt: Basis = Basis(Vector3.BACK, side * 0.61) * Basis(Vector3.RIGHT, -0.37)
			var tint: Color = leaf if sin(phase + j) > 0 else shade
			block(point, Vector3(0.075, 0.158, 0.022), tint, axes * tilt)


func haze(at: Vector3, size: Vector2, density: float, axes: Basis = Basis.IDENTITY) -> void:
	var mist: ShaderMaterial = ShaderMaterial.new()
	mist.shader = preload("res://shaders/great_mooring/shaft_mist.gdshader")
	mist.set_shader_parameter(&"density", density)
	var paint: ShaderMaterial = Finish.surface(STONE) as ShaderMaterial
	mist.set_shader_parameter(&"brush", paint.get_shader_parameter(&"brush"))
	var plane: QuadMesh = QuadMesh.new()
	plane.size = size
	plane.material = mist
	var view: MeshInstance3D = MeshInstance3D.new()
	view.mesh = plane
	view.position = at
	view.basis = axes
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(view)


## Studio meshes are centred on the origin and normalized to a metre.
## All puzzle bodies, targets and the fallback art work without the private pack.
func prop(path: String, at: Vector3, dimensions: Vector3, yaw: float = 0.0,
		parent: Node3D = self) -> Node3D:
	if not ResourceLoader.exists(path):
		return null
	var scene: PackedScene = load(path) as PackedScene
	if not scene:
		return null
	var model: Node3D = scene.instantiate() as Node3D
	model.transform = Transform3D(Basis(Vector3.UP, yaw).scaled_local(dimensions), at)
	if path == MODEL_VALVE:
		# The underground mill has no sky reflection for polished metal.
		for child: Node in model.find_children("*", "MeshInstance3D", true, false):
			var mesh: MeshInstance3D = child as MeshInstance3D
			var metal: StandardMaterial3D = mesh.get_active_material(0) as StandardMaterial3D
			if metal:
				metal = metal.duplicate() as StandardMaterial3D
				metal.metallic = 0.23
				metal.emission_enabled = true
				metal.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
				metal.emission_texture = metal.albedo_texture
				metal.emission = Color("ffd499")
				metal.emission_energy_multiplier = 0.58
				mesh.material_override = metal
	parent.add_child(model)
	return model


## Fit a static mesh in the caller's local frame. Studio exports face +X.
## Use the imported bounds so changing texture or mesh detail keeps joints aligned.
func fit(path: String, at: Vector3, size: Vector3, axes: Basis = Basis.IDENTITY,
		parent: Node3D = self) -> Node3D:
	var scene: PackedScene = _kit[path] if _kit.has(path) else null
	if not scene:
		if not ResourceLoader.exists(path):
			return null
		scene = load(path) as PackedScene
		if not scene:
			return null
		_kit[path] = scene
	var model: Node3D = scene.instantiate() as Node3D
	var frame: Basis = Basis.IDENTITY
	if path in [MODEL_HUB, MODEL_BUCKET, MODEL_ARCH, MODEL_RAIL, MODEL_GATE, MODEL_PULLEY,
			MODEL_SLAB, MODEL_BENCH, MODEL_LINK, MODEL_JAW, MODEL_ROOT, MODEL_WALL,
			MODEL_PLATE, MODEL_BASKET, MODEL_FISH, MODEL_GRILLE, MODEL_SHELF,
			MODEL_SLUICE_LEAF, MODEL_SLUICE_HEADER, MODEL_SLUICE_ROLLER, MODEL_SLUICE_STAND,
			MODEL_WEIGHT, MODEL_BALLAST, MODEL_PAN, MODEL_MOSS, MODEL_CROSS_PLANK,
			MODEL_POOL_RAIL, MODEL_POOL_GATE, MODEL_POOL_CLIFF, MODEL_SHUTTER,
			MODEL_CAPSTAN, MODEL_ANCHOR, MODEL_CLASP, MODEL_BLOCK, MODEL_PLUG,
			MODEL_RIB, MODEL_RIB_OLD, MODEL_NICHE, MODEL_RUBBLE]:
		frame = Basis(Vector3.UP, -PI / 2.0)
	var bounds: AABB = AABB()
	var first: bool = true
	for child: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = child as MeshInstance3D
		if path in [MODEL_WALL, MODEL_DECK, MODEL_SLAB, MODEL_ARCH, MODEL_SLUICE_HEADER, MODEL_SLUICE_LEAF, MODEL_CROSS_PLANK]:
			_dampen(mesh, path)
		var pose: Transform3D = mesh.transform
		var ancestor: Node = mesh.get_parent()
		while ancestor != model:
			if ancestor is Node3D:
				pose = (ancestor as Node3D).transform * pose
			ancestor = ancestor.get_parent()
		var box: AABB = Transform3D(frame, Vector3.ZERO) * pose * mesh.get_aabb()
		bounds = box if first else bounds.merge(box)
		first = false
	if bounds.size[bounds.size.min_axis_index()] < 0.0001:
		model.free()
		return null
	var stretch: Basis = axes.scaled_local(size / bounds.size)
	model.transform = Transform3D(stretch * frame, at - stretch * bounds.get_center())
	parent.add_child(model)
	return model


## Stones that stand in the air are paler than the same stones trodden on a wet floor.
func _air_dry(stone: Node3D) -> void:
	if stone == null:
		return
	for child: Node in stone.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = child as MeshInstance3D
		var key: String = "dry"
		if not _wet_surfaces.has(key):
			var wet: StandardMaterial3D = mesh.material_override as StandardMaterial3D
			if wet == null:
				continue
			var dry: StandardMaterial3D = wet.duplicate() as StandardMaterial3D
			dry.albedo_color = Color(0.98, 0.84, 0.8).lerp(masonry, 0.5)
			dry.albedo_color.a = 1.0
			dry.roughness = 0.88
			_wet_surfaces[key] = dry
		mesh.material_override = _wet_surfaces[key]


## One wet finish per surface in each room, shared across repeated panels.
func _dampen(mesh: MeshInstance3D, path: String) -> void:
	var key: String = path + masonry.to_html() if path == MODEL_WALL else path
	if not _wet_surfaces.has(key):
		var dry: StandardMaterial3D = mesh.get_active_material(0) as StandardMaterial3D
		if not dry:
			return
		var wet: StandardMaterial3D = dry.duplicate() as StandardMaterial3D
		wet.albedo_color = Color("a6b7cf") if path == MODEL_DECK else Color("b39c8c")
		wet.roughness = 0.68 if path == MODEL_DECK else 0.62
		if path in [MODEL_SLUICE_HEADER, MODEL_SLUICE_LEAF]:
			wet.albedo_color = Color("8595a1")
			wet.roughness = 0.85
		if path == MODEL_WALL:
			wet.albedo_color = masonry
			wet.roughness = 0.82
		if path.begins_with(MODEL_ARCH):
			# Its paint is very blue: warmed to the rock it stands in.
			wet.albedo_color = Color("d9a27c")
			wet.roughness = 0.8
		if path in [MODEL_WALL, MODEL_RIB, MODEL_RIB_OLD, MODEL_RUBBLE]:
			# Gone before it can fill the lens.
			wet.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
			wet.distance_fade_min_distance = 0.3
			wet.distance_fade_max_distance = 0.7
		_wet_surfaces[key] = wet
	mesh.material_override = _wet_surfaces[key]
