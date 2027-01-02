class_name GulletArena
extends Node3D
## The drowned cistern where the Gullet sleeps (#1180). You come in from +Z, and the mouth is
## across the dais at -Z. The trial scene and the Great Mooring both use this one.
## Two pillars with rings always stand, one each side, and two more that don't.

const CISTERN: String = "res://assets/placeholder/gullet/cistern.glb"
const CHAIN: String = "res://assets/placeholder/reef/chain_giant.glb"
const PILLAR: String = "res://assets/third_party/tripo/gullet/pillar.glb"
const Mill = preload("res://scripts/great_mooring/mill_pool.gd")
const GoldRing = preload("res://scripts/great_mooring/spaces/gold_ring.gd")
const DAIS: float = 9.0
const WATER: float = -0.1
## The middle stands dry, and the rest of the dais lies just under the water.
const DRY: float = 5.6
const SHELF: float = -0.24
const DROWNS: float = -2.3
const MOUTH: Vector3 = Vector3(0, 0, -12)
const ANCHOR: Vector3 = Vector3(13, 0, -4)
const COVER: Vector3 = Vector3(10, 0, 10)
const RING_HIGH: float = 4.5
## From the middle of an anchor to its ring, and the way the ring faces.
const RING_OUT: float = 1.25
const RING_WAY: Vector3 = Vector3(-1.0, 0, -0.35)
## Where the lowest link of a ring's chain is above the middle of it, how far apart they are, and
## how high up the roof is.
const TOP: float = 0.56
const LINK: float = 0.25
const CEILING: float = 33.0
const SLIPS: float = 0.35
const WIDE: float = 65.0
## How far down the bars lie while the way is open, in metres.
const SUNK: float = -5.4
## How much foam there is round the foot of a pillar.
const LAPS: float = 0.3

## Left and right as you come in.
var anchors: Array[Grip] = []
var covers: Array[StaticBody3D] = []
## What each of [member anchors] is on.
var posts: Array[StaticBody3D] = []
var water: Sea
var gate: StaticBody3D
var _laps: Array[MeshInstance3D] = []
var _bars: MeshInstance3D
var _stone: ShaderMaterial
var _parts: Node3D


## How high its water stands at [param at], or -INF away from it, for what it wets (#1210).
func level_at(at: Vector3) -> float:
	var here: Vector3 = to_local(at)
	if Vector2(here.x, here.z).length() > 33.0 or here.y > 1.0 or here.y < WATER - 9.0:
		return -INF
	return to_global(Vector3(0, WATER, 0)).y


func _ready() -> void:
	add_to_group(Traces.WATERS)
	GulletLook.water = global_position.y + WATER
	_stone = GulletLook.stone()
	_parts = (load(CISTERN) as PackedScene).instantiate() as Node3D
	add_child(_parts)
	var floor_stone: ShaderMaterial = GulletLook.stone()
	floor_stone.set_shader_parameter(&"pale", Color("4c5258"))
	floor_stone.set_shader_parameter(&"wet", 0.45)
	floor_stone.set_shader_parameter(&"least_rough", 0.45)
	(_parts.get_node(^"Dais") as MeshInstance3D).material_override = floor_stone
	(_parts.get_node(^"Column") as Node3D).hide()
	_floor()
	_walls()
	for side: float in [-1.0, 1.0]:
		_anchor(side)
		_cover(side)
	_water()
	_columns()
	_light()


## Where to put somebody who went into the water at [param at], in this arena's own space.
func safe_spot(at: Vector3) -> Vector3:
	if not is_shut() and at.z > DAIS:
		return Vector3(0, 0.05, clampf(at.z, DAIS, 31.0))
	var flat: Vector3 = Vector3(at.x, 0, at.z)
	return flat.limit_length(DAIS - 2.5) + Vector3.UP * 0.05


## Thins the pillar [param which] out, all but gone at 1, to see whoever hangs from it.
func thin_out(which: int, much: float) -> void:
	for node: Node in posts[which].find_children("*", "MeshInstance3D", true, false):
		var look: ShaderMaterial = (node as MeshInstance3D).material_override as ShaderMaterial
		if look != null:
			look.set_shader_parameter(&"gone", much)
	(_laps[which].material_override as ShaderMaterial).set_shader_parameter(&"much", LAPS * (1.0 - much * 0.8))


## The ring gives a little and holds again.
func slip(which: int) -> void:
	var ring: Grip = anchors[which]
	if ring.position.y < RING_HIGH - SLIPS * 1.5:
		return
	create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).set_trans(Tween.TRANS_BOUNCE) \
			.set_ease(Tween.EASE_OUT).tween_property(ring, "position:y", ring.position.y - SLIPS, 0.5)


## Takes one of the two lesser pillars down into the water.
func pull_under(which: int, at_once: bool = false) -> void:
	var cover: StaticBody3D = covers[which]
	if at_once:
		cover.position.y = -14.0
		return
	var sinks: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	# It is shaken first, for as long as it takes to look round.
	for i: int in 6:
		sinks.tween_property(cover, "position:x", 0.09 if i % 2 == 0 else -0.09, 0.09)
	sinks.tween_property(cover, "position:y", -14.0, 1.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


## Where the foot of that lesser pillar is, whether or not it still stands.
func foot_of(which: int) -> Vector3:
	return to_global(Vector3(COVER.x * (-1.0 if which == 0 else 1.0), 0, COVER.z))


## Whether that lesser pillar is still there to be pulled down.
func stands(which: int) -> bool:
	return covers[which].position.y > -1.0


func mend() -> void:
	for cover: StaticBody3D in covers:
		cover.position = Vector3.ZERO
	for ring: Grip in anchors:
		ring.position.y = RING_HIGH


## Bars come up out of the water across the causeway, or go down again. Returns whether they moved.
func shut(closed: bool) -> bool:
	if closed == is_shut():
		return false
	gate.position.y = 0.0 if closed else -6.0
	var moves: Tween = create_tween().set_trans(Tween.TRANS_BACK if closed else Tween.TRANS_QUAD) \
			.set_ease(Tween.EASE_OUT if closed else Tween.EASE_IN)
	moves.tween_property(_bars, "position:y", 0.0 if closed else SUNK, 1.1 if closed else 2.4)
	return true


func is_shut() -> bool:
	return gate.position.y > -1.0


## The middle of the way in, which is the way home.
func way_home() -> Vector3:
	return to_global(Vector3(0, 2.4, 13.0))


func _floor() -> void:
	_disc(self, Vector3(0, SHELF, 0), DAIS, 7.0)
	_disc(self, Vector3.ZERO, DRY, 0.3, 0.9)
	for side: float in [-1.0, 1.0]:
		_disc(self, Vector3(ANCHOR.x * side, 0, ANCHOR.z), 3.0, 0.3, 0.9)
		_disc(self, Vector3(ANCHOR.x * side, SHELF, ANCHOR.z), 3.3, 7.0)
		_disc(self, Vector3(COVER.x * side, 0, COVER.z), 3.0, 0.3, 0.9)
		_disc(self, Vector3(COVER.x * side, SHELF, COVER.z), 3.3, 7.0)
		_link(Vector3(ANCHOR.x * side, 0, ANCHOR.z), 3.0)
		_link(Vector3(COVER.x * side, 0, COVER.z), 3.0)
	_slab(self, Vector3(0, -3.5, 20), Vector3(4, 7, 26))
	# Its near end slopes down into the shallows, or its edge stops whoever walks home.
	var rise: StaticBody3D = _slab(self, Vector3(0, SHELF * 0.5, 6.5), Vector3(4, 0.4, 1.5))
	rise.rotation.x = atan2(SHELF, 1.0)
	rise.position += rise.basis.y * -0.2
	gate = StaticBody3D.new()
	gate.position.y = -6.0
	add_child(gate)
	_fill(gate, Vector3(0, 2.0, 11.5), Vector3(4, 4, 0.5))
	_bars = _parts.get_node(^"Bars") as MeshInstance3D
	_bars.material_override = _iron()
	_bars.position.y = SUNK
	(_parts.get_node(^"GatePosts") as MeshInstance3D).material_override = _stone
	for side: float in [-1.0, 1.0]:
		_slab(self, Vector3(2.42 * side, 1.5, 11.5), Vector3(0.84, 7, 0.84))


func _walls() -> void:
	# A roof, far up, so that looking up is dark stone in mist and not the end of the world.
	var roof: MeshInstance3D = MeshInstance3D.new()
	var disc: CylinderMesh = CylinderMesh.new()
	disc.top_radius = WIDE * 0.6
	disc.bottom_radius = WIDE * 0.6
	disc.height = 1.0
	roof.mesh = disc
	roof.material_override = _stone
	roof.position.y = CEILING
	add_child(roof)
	var lining: MeshInstance3D = _parts.get_node(^"Wall") as MeshInstance3D
	lining.hide()
	(_parts.get_node(^"Doorway") as MeshInstance3D).material_override = _stone
	for spare: NodePath in [^"Well", ^"WellFoot"]:
		(_parts.get_node(spare) as Node3D).hide()
	for i: int in 24:
		var turn: float = TAU * (i + 0.5) / 24
		if absf(wrapf(turn - PI / 2, -PI, PI)) < 0.14:
			continue
		var wall: StaticBody3D = _slab(self, Vector3(cos(turn), 0, sin(turn)) * WIDE * 0.5 + Vector3.UP * 7,
				Vector3(9, 60, 1.5), true)
		wall.rotation.y = PI / 2 - turn
		var blocks: MeshInstance3D = MeshInstance3D.new()
		blocks.mesh = lining.mesh
		blocks.material_override = _stone
		blocks.position = Vector3(0, -7.0, -0.75)
		wall.add_child(blocks)
	# The way in: a doorway at the foot of the wall, and dark beyond it.
	_slab(self, Vector3(0, 21.5, WIDE * 0.5), Vector3(18, 32, 1.5), true)
	for side: float in [-1.0, 1.0]:
		_slab(self, Vector3(5.8 * side, -9, WIDE * 0.5), Vector3(7, 29, 1.5), true)


func _anchor(side: float) -> void:
	var at: Vector3 = Vector3(ANCHOR.x * side, 0, ANCHOR.z)
	var post: StaticBody3D = _slab(self, at + Vector3.UP * 4.5, Vector3(1.9, 9, 1.9))
	_dress_pillar(post, Vector3.DOWN * 4.5, 1.14)
	_laps.append(_ring_of_foam(at))
	var out: Vector3 = Vector3(RING_WAY.x * side, 0, RING_WAY.z).normalized()
	var ring: Grip = GoldRing.make(at + out * RING_OUT + Vector3.UP * RING_HIGH, at + out * 2.2, out, 4.0)
	ring.hangs = true
	add_child(ring)
	_hang_up(ring)
	anchors.append(ring)
	posts.append(post)


# What a ring hangs from: a chain down out of the dark. It stays when the pillar is thinned out,
# or whoever hangs there hangs from nothing.
func _hang_up(ring: Grip) -> void:
	var link: TorusMesh = TorusMesh.new()
	link.inner_radius = 0.062
	link.outer_radius = 0.118
	link.rings = 14
	link.ring_segments = 8
	var links: MultiMesh = MultiMesh.new()
	links.transform_format = MultiMesh.TRANSFORM_3D
	links.mesh = link
	links.instance_count = ceili((CEILING - RING_HIGH) / LINK)
	# Stood on edge and drawn out long, each across the one before.
	var stood: Basis = Basis.from_scale(Vector3(1.0, 1.55, 1.0)) * Basis(Vector3.RIGHT, PI / 2)
	for i: int in links.instance_count:
		links.set_instance_transform(i, Transform3D(
				Basis(Vector3.UP, PI / 2 * ((i + 1) % 2)) * stood, Vector3.UP * (TOP + LINK * i)))
	var chain: MultiMeshInstance3D = MultiMeshInstance3D.new()
	chain.multimesh = links
	chain.material_override = _iron()
	chain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.add_child(chain)


func _cover(side: float) -> void:
	var cover: StaticBody3D = StaticBody3D.new()
	add_child(cover)
	_fill(cover, Vector3(COVER.x * side, 3.0, COVER.z), Vector3(1.9, 7, 1.9))
	_dress_pillar(cover, Vector3(COVER.x * side, -0.1, COVER.z), 0.86)
	covers.append(cover)
	_ring_of_foam(Vector3(COVER.x * side, 0, COVER.z))


# A thin line of it where the water laps the foot of each island.
func _ring_of_foam(at: Vector3) -> MeshInstance3D:
	var foam: MeshInstance3D = GulletLook.foam(Vector2(9.6, 9.6), 0.7)
	(foam.material_override as ShaderMaterial).set_shader_parameter(&"much", LAPS)
	foam.position = Vector3(at.x, WATER + 0.05, at.z)
	add_child(foam)
	return foam


func _link(to: Vector3, wide: float) -> void:
	var way: Vector3 = to.normalized()
	var from: float = DAIS - 1.0
	var until: float = to.length() - 2.0
	var link: StaticBody3D = _slab(self, way * (from + until) * 0.5 + Vector3.DOWN * (3.502 - SHELF),
			Vector3(wide, 7, until - from))
	link.rotation.y = atan2(way.x, way.z)


func _dress_pillar(body: Node3D, at: Vector3, big: float) -> void:
	if not ResourceLoader.exists(PILLAR):
		var grey: MeshInstance3D = MeshInstance3D.new()
		var box: BoxMesh = BoxMesh.new()
		box.size = Vector3(1.9, 8, 1.9) * big
		grey.mesh = box
		grey.material_override = GulletLook.thin_stone()
		grey.position = at + Vector3.UP * 4.0 * big
		body.add_child(grey)
		return
	var model: Node3D = (load(PILLAR) as PackedScene).instantiate() as Node3D
	model.position = at
	model.scale = Vector3(big * 0.86, big, big * 0.86)
	model.rotation.y = PI / 8
	body.add_child(model)
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		var part: MeshInstance3D = node as MeshInstance3D
		part.material_override = GulletLook.thin_stone(part.mesh.surface_get_material(0) as BaseMaterial3D)


# The piers of the drowned hall, going back into the mist, and the great chain coming down.
func _columns() -> void:
	var lit: ShaderMaterial = GulletLook.stone()
	lit.set_shader_parameter(&"veins", 2.4)
	var pier: MeshInstance3D = _parts.get_node(^"Column") as MeshInstance3D
	for spot: Vector3 in [Vector3(-19.5, 0, -14), Vector3(-13, 0, -27), Vector3(13.5, 0, -28), Vector3(24, 0, -19),
			Vector3(-27, 0, -2), Vector3(27, 0, 0), Vector3(-22, 0, 15), Vector3(22, 0, 15), Vector3(-9, 0, 27),
			Vector3(9, 0, 27), Vector3(-25, 0, -23), Vector3(6, 0, -31)]:
		var stands: MeshInstance3D = MeshInstance3D.new()
		stands.mesh = pier.mesh
		stands.material_override = lit
		stands.position = spot
		stands.rotation.y = spot.x * 1.3
		add_child(stands)
	var iron: ShaderMaterial = _iron()
	for i: int in 7:
		var chain: Node3D = (load(CHAIN) as PackedScene).instantiate() as Node3D
		chain.position = Vector3(15.5, -0.6 + i * 4.88, -15.0)
		chain.rotation.y = 0.5
		chain.scale = Vector3.ONE * 0.4
		add_child(chain)
		for node: Node in chain.find_children("*", "MeshInstance3D", true, false):
			(node as MeshInstance3D).material_override = iron
			(node as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if chain is MeshInstance3D:
			(chain as MeshInstance3D).material_override = iron
			(chain as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _iron() -> ShaderMaterial:
	var iron: ShaderMaterial = GulletLook.stone()
	iron.set_shader_parameter(&"dark", Color("0d0b0b"))
	iron.set_shader_parameter(&"pale", Color("8a7361"))
	iron.set_shader_parameter(&"rust", Color("94552a"))
	iron.set_shader_parameter(&"veins", 0.35)
	return iron


# Cold light from high behind it, so its back and the arch are drawn against the dark, and a little
# down the near side to see by. The lantern does the rest.
func _light() -> void:
	var back: SpotLight3D = SpotLight3D.new()
	back.light_color = Color("6fb9cc")
	back.light_energy = 13.0
	# Any more and it lies across the wet stone as one pale sheet, over the warmth of the lantern.
	back.light_specular = 0.18
	back.light_volumetric_fog_energy = 0.35
	back.spot_range = 62.0
	back.spot_angle = 48.0
	back.spot_attenuation = 0.7
	back.shadow_enabled = true
	add_child(back)
	_point(back, Vector3(-9, 27, -29), Vector3(1, 0, -4))
	var front: SpotLight3D = SpotLight3D.new()
	front.light_color = Color("94b4c8")
	front.light_energy = 44.0
	front.light_volumetric_fog_energy = 0.1
	front.spot_range = 48.0
	front.spot_angle = 37.0
	front.spot_attenuation = 0.8
	front.shadow_enabled = true
	add_child(front)
	_point(front, Vector3(2.5, 23, 18), Vector3(-1, 8, -12))
	var mist: GPUParticles3D = GulletLook.spume(56, 14.0, Vector3(30, 5.0, 8), Vector2(0.05, 0.2), 0.0,
			Vector2(10, 19), Color(0.15, 0.31, 0.39, 0.42), 0.0)
	mist.position = Vector3(0, 6.0, -26)
	mist.preprocess = 14.0
	add_child(mist)


func _point(light: Light3D, from: Vector3, at: Vector3) -> void:
	light.transform = Transform3D(Basis.looking_at(at - from), from)


func _water() -> void:
	water = Mill.sheet(self, Vector2(WIDE, WIDE), 255, WATER)
	water.name = "Water"


## [param foot]: how much wider it is at the bottom, so that its edge can be walked up.
func _disc(parent: Node3D, at: Vector3, radius: float, deep: float, foot: float = 0.0) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.position = at + Vector3.DOWN * deep * 0.5
	body.set_meta(&"step_surface", "stone")
	parent.add_child(body)
	var shape: CollisionShape3D = CollisionShape3D.new()
	if foot > 0.0:
		var ramp: ConvexPolygonShape3D = ConvexPolygonShape3D.new()
		var points: PackedVector3Array = PackedVector3Array()
		for i: int in 40:
			var out: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 40)
			points.append(out * radius + Vector3.UP * deep * 0.5)
			points.append(out * (radius + foot) + Vector3.DOWN * deep * 0.5)
		ramp.points = points
		shape.shape = ramp
	else:
		var drum: CylinderShape3D = CylinderShape3D.new()
		drum.radius = radius
		drum.height = deep
		shape.shape = drum
	body.add_child(shape)


func _slab(parent: Node3D, at: Vector3, size: Vector3, seen: bool = false) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.position = at
	body.set_meta(&"step_surface", "stone")
	parent.add_child(body)
	_fill(body, Vector3.ZERO, size, seen)
	return body


func _fill(body: Node3D, at: Vector3, size: Vector3, seen: bool = false) -> void:
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = at
	body.add_child(shape)
	if not seen:
		return
	var view: MeshInstance3D = MeshInstance3D.new()
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	view.mesh = mesh
	view.position = at
	view.material_override = _stone
	body.add_child(view)
