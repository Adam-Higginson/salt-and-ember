class_name GulletArena
extends Node3D
## The drowned cistern where the Gullet sleeps (#1180). You come in from +Z, and the mouth is
## across the dais at -Z. The trial scene and the Great Mooring both use this one.
## Two pillars with rings always stand, one each side, and two more that don't.

const GoldRing = preload("res://scripts/great_mooring/spaces/gold_ring.gd")
const DAIS: float = 9.0
const WATER: float = -0.6
const DROWNS: float = -2.3
const MOUTH: Vector3 = Vector3(0, 0, -12)
const ANCHOR: Vector3 = Vector3(13, 0, -4)
const COVER: Vector3 = Vector3(10, 0, 10)
const RING_HIGH: float = 4.5
## From the middle of an anchor to its ring, and the way the ring faces.
const RING_OUT: float = 1.25
const RING_WAY: Vector3 = Vector3(-1.0, 0, -0.35)
const SLIPS: float = 0.35
const WIDE: float = 65.0
const STONE: Color = Color("56636f")
const DARK: Color = Color("28323c")

## Left and right as you come in.
var anchors: Array[Grip] = []
var covers: Array[StaticBody3D] = []
var water: MeshInstance3D
var way_out: StaticBody3D
var gate: StaticBody3D


func _ready() -> void:
	_floor()
	_walls()
	for side: float in [-1.0, 1.0]:
		_anchor(side)
		_cover(side)
	_water()


## Where to put somebody who went into the water at [param at], in this arena's own space.
func safe_spot(at: Vector3) -> Vector3:
	var flat: Vector3 = Vector3(at.x, 0, at.z)
	return flat.limit_length(DAIS - 2.5) + Vector3.UP * 0.05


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
	var sinks: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).set_parallel()
	sinks.tween_property(cover, "position:y", -14.0, 2.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	sinks.tween_property(cover, "rotation:x", 0.35, 2.0)


func mend() -> void:
	for cover: StaticBody3D in covers:
		cover.position.y = 0.0
		cover.rotation.x = 0.0
	for ring: Grip in anchors:
		ring.position.y = RING_HIGH


func shut(closed: bool) -> void:
	gate.position.y = 0.0 if closed else -6.0


## The way on comes up out of the water.
func open_way(at_once: bool = false) -> void:
	if at_once:
		way_out.position.y = 0.0
		return
	create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).set_trans(Tween.TRANS_SINE) \
			.tween_property(way_out, "position:y", 0.0, 4.0)


func _floor() -> void:
	_disc(self, Vector3.ZERO, DAIS, 7.0, STONE)
	for side: float in [-1.0, 1.0]:
		_disc(self, Vector3(ANCHOR.x * side, 0, ANCHOR.z), 3.0, 7.0, STONE)
		_disc(self, Vector3(COVER.x * side, 0, COVER.z), 3.0, 7.0, STONE)
		_link(Vector3(ANCHOR.x * side, 0, ANCHOR.z), 3.0)
		_link(Vector3(COVER.x * side, 0, COVER.z), 3.0)
	_slab(self, Vector3(0, -3.5, 20), Vector3(4, 7, 26), STONE)
	way_out = StaticBody3D.new()
	way_out.position.y = -8.0
	add_child(way_out)
	_fill(way_out, Vector3(0, -3.5, -20), Vector3(4, 7, 26), STONE)
	gate = StaticBody3D.new()
	gate.position.y = -6.0
	add_child(gate)
	_fill(gate, Vector3(0, 2.0, 11.5), Vector3(4, 4, 0.5), DARK)


func _walls() -> void:
	for i: int in 24:
		var turn: float = TAU * (i + 0.5) / 24
		if absf(wrapf(turn - PI / 2, -PI, PI)) < 0.14:
			continue
		var wall: StaticBody3D = _slab(self, Vector3(cos(turn), 0, sin(turn)) * WIDE * 0.5 + Vector3.UP * 7,
				Vector3(9, 30, 1.5), DARK)
		wall.rotation.y = PI / 2 - turn


func _anchor(side: float) -> void:
	var at: Vector3 = Vector3(ANCHOR.x * side, 0, ANCHOR.z)
	_slab(self, at + Vector3.UP * 4.5, Vector3(1.7, 9, 1.7), STONE)
	var out: Vector3 = Vector3(RING_WAY.x * side, 0, RING_WAY.z).normalized()
	var ring: Grip = GoldRing.make(at + out * RING_OUT + Vector3.UP * RING_HIGH, at + out * 2.2, out, 4.0)
	ring.hangs = true
	add_child(ring)
	anchors.append(ring)


func _cover(side: float) -> void:
	var cover: StaticBody3D = StaticBody3D.new()
	add_child(cover)
	_fill(cover, Vector3(COVER.x * side, 3.0, COVER.z), Vector3(1.9, 7, 1.9), STONE.darkened(0.15))
	covers.append(cover)


func _link(to: Vector3, wide: float) -> void:
	var way: Vector3 = to.normalized()
	var from: float = DAIS - 1.0
	var until: float = to.length() - 2.0
	var link: StaticBody3D = _slab(self, way * (from + until) * 0.5 + Vector3.DOWN * 3.502,
			Vector3(wide, 7, until - from), STONE)
	link.rotation.y = atan2(way.x, way.z)


func _water() -> void:
	water = MeshInstance3D.new()
	var sheet: PlaneMesh = PlaneMesh.new()
	sheet.size = Vector2(WIDE, WIDE)
	water.mesh = sheet
	var look: StandardMaterial3D = StandardMaterial3D.new()
	look.albedo_color = Color("07141d")
	look.roughness = 0.12
	water.material_override = look
	water.position.y = WATER
	add_child(water)


func _disc(parent: Node3D, at: Vector3, radius: float, deep: float, tint: Color) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.position = at + Vector3.DOWN * deep * 0.5
	body.set_meta(&"step_surface", "stone")
	parent.add_child(body)
	var shape: CollisionShape3D = CollisionShape3D.new()
	var drum: CylinderShape3D = CylinderShape3D.new()
	drum.radius = radius
	drum.height = deep
	shape.shape = drum
	body.add_child(shape)
	var view: MeshInstance3D = MeshInstance3D.new()
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = deep
	view.mesh = mesh
	view.material_override = _coat(tint)
	body.add_child(view)


func _slab(parent: Node3D, at: Vector3, size: Vector3, tint: Color) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.position = at
	body.set_meta(&"step_surface", "stone")
	parent.add_child(body)
	_fill(body, Vector3.ZERO, size, tint)
	return body


func _fill(body: Node3D, at: Vector3, size: Vector3, tint: Color) -> void:
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = at
	body.add_child(shape)
	var view: MeshInstance3D = MeshInstance3D.new()
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	view.mesh = mesh
	view.position = at
	view.material_override = _coat(tint)
	body.add_child(view)


func _coat(tint: Color) -> StandardMaterial3D:
	var coat: StandardMaterial3D = StandardMaterial3D.new()
	coat.albedo_color = tint
	coat.roughness = 0.75
	return coat
