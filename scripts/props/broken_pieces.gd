class_name BrokenPieces
extends Node3D
## The pieces of something smashed (#1209), thrown about by the physics engine as it
## happens, so no two breaks look the same. They land, settle, shrink away and are gone.
## Nothing can trip on them: they feel the ground, and nothing feels them.

const PUFF: Shader = preload("res://scripts/combat/briar_puff.gdshader")
## How long clay and wood lie there, how much later the last piece starts to go than the
## first, and how long each takes, in seconds. Wood is bigger, and hides what fell out.
const LASTS: float = 2.0
const WOOD_LASTS: float = 1.2
const STRAGGLE: float = 0.5
const GOES: float = 0.45
## The most pieces about at once. Past it, the oldest go early.
const MOST: int = 72
## The fastest a piece is thrown, in metres a second.
const FASTEST: float = 5.0
## How far the blow shoves it all, and opens the cracks, on the tick it lands: what hangs
## there through the freeze.
const SHOVE: float = 0.035
const CRACK: float = 0.012
## Longer in game time than any freeze lasts, in seconds.
const DUST_AFTER: float = 0.02
const CLAY_DUST: Color = Color("bd8455")
const WOOD_DUST: Color = Color("b08a58")

# Each model's pieces, worked out once: their shapes take a moment.
static var _cut: Dictionary[String, Cut] = {}
static var _about: Array[BrokenPieces] = []

var _bodies: Array[RigidBody3D] = []
var _going: bool = false


## One piece: what it looks like, where it sits in the whole, and its solid shape.
class Piece:
	extends RefCounted
	var mesh: Mesh
	var at: Transform3D
	var shape: Shape3D


## Everything one model breaks into.
class Cut:
	extends RefCounted
	var pieces: Array[Piece] = []


## Works out the pieces of [param path] ahead of time, so the first break doesn't hitch.
static func prepare(path: String) -> Array[Piece]:
	if _cut.has(path):
		return _cut[path].pieces
	var pieces: Array[Piece] = []
	if path != "" and ResourceLoader.exists(path):
		var all: Node = (load(path) as PackedScene).instantiate()
		for node: Node in all.find_children("Piece_*", "MeshInstance3D", true, false):
			var part: MeshInstance3D = node as MeshInstance3D
			var piece: Piece = Piece.new()
			piece.mesh = part.mesh
			piece.at = part.transform
			piece.shape = part.mesh.create_convex_shape(true, true)
			pieces.append(piece)
		all.free()
	if pieces.is_empty():
		pieces = _plain_pieces()
	_cut[path] = Cut.new()
	_cut[path].pieces = pieces
	return pieces


## Throws the pieces of [param prop] away from a blow that came from [param from].
static func burst(prop: Breakable, path: String, stuff: Breakable.Stuff,
		from: Vector3) -> BrokenPieces:
	var pieces: BrokenPieces = BrokenPieces.new()
	prop.get_parent().add_child(pieces)
	pieces.global_transform = prop.global_transform.orthonormalized()
	pieces._throw(prop, prepare(path), stuff, from)
	BreakSounds.smash(prop.get_tree(), prop.global_position, stuff)
	return pieces


## How many pieces are lying about.
static func count() -> int:
	var total: int = 0
	for each: BrokenPieces in _about:
		total += 0 if each._going else each._bodies.size()
	return total


func _exit_tree() -> void:
	_about.erase(self)


func _throw(prop: Breakable, pieces: Array[Piece], stuff: Breakable.Stuff, from: Vector3) -> void:
	while not _about.is_empty() and count() + pieces.size() > MOST:
		if not _let_oldest_go():
			break
	_about.append(self)
	var skin: PhysicsMaterial = PhysicsMaterial.new()
	skin.friction = 0.75
	skin.bounce = 0.28 if stuff == Breakable.Stuff.CLAY else 0.16
	var away: Vector3 = Duellist.flat_direction(from, global_position)
	var wood: bool = stuff == Breakable.Stuff.WOOD
	for piece: Piece in pieces:
		var body: RigidBody3D = RigidBody3D.new()
		body.collision_layer = 0
		body.collision_mask = 1 | IslandPiece.SOLID_LAYER
		body.mass = 0.3
		body.physics_material_override = skin
		body.gravity_scale = 1.6 if wood else 1.35
		body.angular_damp = 1.2
		var look: MeshInstance3D = MeshInstance3D.new()
		look.mesh = piece.mesh
		body.add_child(look)
		var solid: CollisionShape3D = CollisionShape3D.new()
		solid.shape = piece.shape
		body.add_child(solid)
		body.transform = piece.at
		add_child(body)
		body.add_collision_exception_with(prop)
		_spare_people(body)
		_bodies.append(body)
		var out: Vector3 = global_basis * Vector3(piece.at.origin.x, 0.0, piece.at.origin.z)
		body.global_position += away * SHOVE + out.normalized() * CRACK
		var speed: Vector3 = _speed(piece.at.origin.y, out.normalized(), away, wood)
		body.linear_velocity = speed.limit_length(FASTEST)
		var spin: float = 5.0 if wood else 9.0
		body.angular_velocity = Vector3(randf_range(-spin, spin),
				randf_range(-spin, spin) * 0.6, randf_range(-spin, spin))
	_dust(CLAY_DUST if stuff == Breakable.Stuff.CLAY else WOOD_DUST)
	# Timers and tweens run on game time, so a hitstop holds all of it.
	get_tree().create_timer(WOOD_LASTS if wood else LASTS, false).timeout.connect(_go)


# Wood is heavy: it bursts, drops and clatters. Nothing comes back at whoever hit it.
static func _speed(height: float, out: Vector3, away: Vector3, wood: bool) -> Vector3:
	var speed: Vector3
	if wood:
		speed = out * randf_range(0.6, 1.4) + away * randf_range(0.5, 1.2) \
				+ Vector3.UP * (randf_range(0.5, 1.2) + height * 1.4)
	else:
		speed = out * randf_range(1.1, 2.3) + away * randf_range(0.7, 1.9) \
				+ Vector3.UP * (randf_range(0.8, 1.8) + height * 2.4)
	return speed - away * minf(speed.dot(away), 0.0) * 1.3


# They pass through the player and everybody else, or a piece would jitter at their feet.
func _spare_people(body: RigidBody3D) -> void:
	for group: StringName in [Player3D.GROUP, Onlooker.GROUP]:
		for node: Node in get_tree().get_nodes_in_group(group):
			var who: Node = node if node is PhysicsBody3D else node.get_parent()
			if who is PhysicsBody3D:
				body.add_collision_exception_with(who)


static func _let_oldest_go() -> bool:
	for each: BrokenPieces in _about:
		if not each._going:
			each._go()
			return true
	return false


func _go() -> void:
	if _going or not is_inside_tree():
		return
	_going = true
	var shrink: Tween = create_tween().set_parallel(true)
	for body: RigidBody3D in _bodies:
		shrink.tween_property(body.get_child(0), ^"scale", Vector3.ONE * 0.01,
				GOES * randf_range(0.6, 1.0)).set_trans(Tween.TRANS_QUAD) \
				.set_ease(Tween.EASE_IN).set_delay(randf_range(0.0, STRAGGLE))
	shrink.chain().tween_callback(queue_free)


func _dust(colour: Color) -> void:
	var cloud: CPUParticles3D = CPUParticles3D.new()
	cloud.amount = 8
	cloud.lifetime = 0.45
	cloud.one_shot = true
	cloud.explosiveness = 0.95
	cloud.lifetime_randomness = 0.35
	cloud.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	cloud.emission_sphere_radius = 0.16
	cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var veil: ShaderMaterial = ShaderMaterial.new()
	veil.shader = PUFF
	veil.set_shader_parameter(&"soft", 0.14)
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE * 0.42
	quad.material = veil
	cloud.mesh = quad
	cloud.direction = Vector3.UP
	cloud.spread = 90.0
	cloud.gravity = Vector3(0.0, -1.5, 0.0)
	cloud.initial_velocity_min = 0.9
	cloud.initial_velocity_max = 2.4
	cloud.damping_min = 2.4
	cloud.damping_max = 4.0
	cloud.color = colour
	var fade: Gradient = Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.65))
	fade.set_color(1, Color(1, 1, 1, 0))
	cloud.color_ramp = fade
	cloud.position = Vector3.UP * 0.2
	cloud.emitting = false
	add_child(cloud)
	# It waits for the freeze to let go, or it would hang there like paper in the cracks.
	get_tree().create_timer(DUST_AFTER, false).timeout.connect(cloud.set_emitting.bind(true))


# Without the real art (CI, a fresh clone): eight plain lumps.
static func _plain_pieces() -> Array[Piece]:
	var pieces: Array[Piece] = []
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(0.16, 0.2, 0.07)
	box.material = preload("res://assets/placeholder/materials/greybox_wood.tres")
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = box.size
	for index: int in 8:
		var piece: Piece = Piece.new()
		piece.mesh = box
		piece.shape = shape
		var turn: Basis = Basis(Vector3.UP, TAU * index / 4.0)
		piece.at = Transform3D(turn, turn * Vector3(0.0, 0.14 + 0.24 * (index >> 2), 0.17))
		pieces.append(piece)
	return pieces
