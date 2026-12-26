class_name Driftseed
extends Node3D
## A shy cone at the edge of a woodland path. Its nest and lookout are
## authored on the same bank, so its escape never crosses the walking line.

signal startled

const MODEL: String = "res://assets/third_party/tripo/driftseed/Driftseed_Leaf.glb"
const SHELL: Mesh = preload("res://assets/placeholder/shrine_wood/driftseed.res")
const WING: Mesh = preload("res://assets/placeholder/shrine_wood/seed_wing.res")
const LEAF: Mesh = preload("res://assets/placeholder/shrine_wood/copper_leaf.res")
# Local tip of the copper stem. The carrier lands facing back towards the camera.
const STEM: Vector3 = Vector3(0.207, -0.058, 0.0)
const TOE: Vector3 = Vector3(0.078, 0.002, 0.04)
const REST_YAW: float = -0.15
const WAKE: float = 8.25
const STARTLE: float = 2.75
const APPROACH: float = 1.65
const RESET: float = 11.0
const STILL_TIME: float = 2.4

## Local offset along the ground. The node itself is the lookout.
@export var shelter: Vector3 = Vector3(2.0, 0.0, 0.0)
@export var carries_leaf: bool = false
## Extra seconds of caution before venturing back.
@export_range(0.0, 2.0) var phase: float = 0.0

var _ground: Terrain3D
var _player: Node3D
var _body: MeshInstance3D
var _wings: Array[MeshInstance3D] = []
var _leaf: MeshInstance3D
var _wing_rest: Array[Basis] = []
var _leaf_rest: Transform3D
var _time: float = 0.0
var _alert: float = 0.0
var _retreat: float = 0.0
var _shy: bool = false
var _quiet: float = 0.0
var _last_visitor: Vector3
var _yaw: float = PI
var _landed: bool = false


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_ground = GroundSnap.terrain_in(get_tree())
	visible = false
	if ResourceLoader.exists(MODEL) and _use_model(load(MODEL) as PackedScene):
		return
	_body = _part(SHELL, self)
	for side: int in [-1, 1]:
		var wing: MeshInstance3D = _part(WING, _body)
		wing.position = Vector3(0.034 * side, 0.28, -0.015)
		_wings.append(wing)
	if carries_leaf:
		_leaf = _part(LEAF, self)
		_leaf_rest = Transform3D(Basis.from_euler(Vector3(-0.4, -0.9, 0.28)),
				Vector3(0, 0.37, 0))


## The last point of the falling shot is also the first point of the pickup.
static func leaf_perch(bark: Vector3, turn: float = 0.0) -> Transform3D:
	var flat: Basis = Basis(Vector3.UP, REST_YAW + turn)
	return Transform3D(flat, bark + TOE.rotated(Vector3.UP, PI + turn) - flat * STEM)


## The same leaf settles on the bark before its owner peeks over the rim.
func drift_to(spot: Vector3, fall: float, sway: float, turn: float = 0.0) -> void:
	visible = true
	_body.hide()
	global_position = spot
	var angles: Vector3 = Vector3(0.55 * sway * sin(fall * TAU * 2.0),
			REST_YAW + turn + (fall - 1.0) * TAU, 0.42 * (1.0 - fall) + 0.73 * sway * cos(fall * TAU * 2.5))
	_leaf.global_transform = Transform3D(Basis.from_euler(angles), spot)


## During the ambush the little carrier can use its leaf as a shield.
func shelter_behind_leaf(t: float, shield: float, flutter: float, bark: Vector3,
		turn: float = 0.0) -> void:
	set_process(false)
	visible = true
	_body.show()
	var wind: float = smoothstep(0.69, 0.95, t) - smoothstep(0.95, 1.07, t)
	var beat: float = smoothstep(0.95, 1.07, t) - smoothstep(1.07, 1.31, t)
	var duck: float = smoothstep(1.07, 1.32, t) - smoothstep(1.32, 1.58, t)
	var nod: float = smoothstep(1.55, 1.63, t) - smoothstep(1.63, 1.79, t)
	var shake: float = smoothstep(1.86, 2.24, t)
	var wag: float = sin(shake * TAU) * sin(shake * PI)
	var roll: float = 0.08 * sin(t * 4.0) + 0.03 * flutter * sin(t * 51.0)
	roll += -0.17 * wind + 0.14 * beat + 0.2 * duck - 0.26 * wag
	_body.basis = Basis.from_euler(Vector3(0.25 * shield + 0.15 * nod, 0.45 * wag, roll))
	_body.scale = Vector3(1, 1 - 0.16 * wind + 0.06 * beat - 0.21 * duck - 0.12 * nod, 1)
	var plant: float = smoothstep(0.69, 0.86, t) - smoothstep(1.05, 1.2, t)
	_body.position = (TOE - _body.basis * TOE) * plant
	var flap: float = 0.09 * sin(t * 5.0) + flutter * 0.6 * sin(t * 45.0)
	flap += -0.46 * wind + 0.74 * beat
	for i: int in _wings.size():
		var side: float = 1.0 if i == 0 else -1.0
		var rest: Basis = Basis(Vector3.BACK, side * 0.54) if _wing_rest.is_empty() else _wing_rest[i]
		_wings[i].basis = Basis(Vector3.BACK, side * flap) * rest
	var cover: Transform3D = Transform3D(Basis(Vector3.RIGHT, 1.25), Vector3(0, 0.067, 0.16))
	_leaf.transform = _flick(t, bark, turn).interpolate_with(cover, shield)


func _flick(t: float, bark: Vector3, turn: float) -> Transform3D:
	if t < 0.95:
		return global_transform.affine_inverse() * leaf_perch(bark, turn)
	# Lever the blade up around the planted toe before the wingbeat releases it.
	var tip: float = smoothstep(0.95, 1.05, t)
	var blade: Basis = Basis(Vector3.BACK, 0.92 * tip) * Basis(Vector3.UP, PI + REST_YAW)
	var loose: Transform3D = Transform3D(blade, TOE - blade * STEM)
	if t < 1.05:
		return loose
	# Catch it low over one eye. The brim trails the shake, then springs back.
	var tilt: float = 1.0 - smoothstep(1.95, 2.1, t)
	tilt -= 0.2 * sin(PI * smoothstep(2.1, 2.28, t))
	var hat: Transform3D = _leaf_rest
	hat.basis = Basis(Vector3.BACK, -0.75 * tilt) * hat.basis
	hat.origin += Vector3(0.035, -0.024, 0.052) * tilt
	if t >= 1.55:
		return _body.transform * hat
	# Keep the blade clear of the face until the carrier ducks underneath.
	var air: float = (t - 1.05) / 0.5
	var arc: float = 4.0 * air * (1.0 - air)
	var catch_pose: Transform3D = hat.interpolate_with(_body.transform * hat,
			smoothstep(1.49, 1.55, t))
	var flight: Transform3D = loose.interpolate_with(catch_pose, air)
	flight.origin += Vector3(0.074, 0.168, 0.09) * arc
	return flight


func _process(delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null or camera.global_position.distance_to(global_position) > 24.0:
		visible = false
		return
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group(Player3D.GROUP) as Node3D
	if not is_instance_valid(_player) or not _player.is_visible_in_tree():
		visible = false
		return
	if not visible:
		visible = true
		_quiet = 0.0
	_time += delta
	var visitor: Vector3 = _nearest_visitor()
	var distance: float = visitor.distance_to(global_position)
	if visitor.distance_to(_last_visitor) > 0.10:
		_last_visitor = visitor
		_quiet = 0.0
	else:
		_quiet += delta
	var retreating: bool = should_hide(_shy, distance, _quiet, phase)
	if retreating and not _shy:
		startled.emit()
	_shy = retreating
	var waking: bool = distance < WAKE or (_alert > 0.0 and (not _landed or distance < RESET))
	_alert = move_toward(_alert, 1.0 if waking else 0.0, delta * 0.52)
	if _alert >= 0.49:
		_landed = true
	if _shy and _retreat >= 1.0:
		return
	var previous: float = _retreat
	_retreat = move_toward(_retreat, 1.0 if _shy else 0.0, delta * (1.38 if _shy else 0.52))
	_pose(delta, visitor, previous)


# Whoever is closest: you, or anybody else walking the path, Clem above all (#1063).
func _nearest_visitor() -> Vector3:
	var nearest: Vector3 = _player.global_position
	for node: Node in get_tree().get_nodes_in_group(Crewmate.GROUP):
		var other: Node3D = node as Node3D
		if other != null and other.is_visible_in_tree() \
				and other.global_position.distance_squared_to(global_position) \
				< nearest.distance_squared_to(global_position):
			nearest = other.global_position
	return nearest


## A moving visitor sends them under cover. They venture back for someone
## waiting quietly, provided that person is not standing on the lookout.
static func should_hide(hiding: bool, distance: float, quiet: float, delay: float) -> bool:
	if distance > RESET:
		return false
	if distance < APPROACH:
		return true
	if quiet > STILL_TIME + delay:
		return false
	return hiding or distance < STARTLE + delay * 0.55


## Share the same meshes and texture across the group. Keep the leaf independent
## of the body so it can land before its carrier appears.
func _use_model(scene: PackedScene) -> bool:
	if scene == null:
		return false
	var model: Node = scene.instantiate()
	var body: MeshInstance3D = model.get_node_or_null("Driftseed") as MeshInstance3D
	var right: MeshInstance3D = model.get_node_or_null("Driftseed/Wing_R") as MeshInstance3D
	var left: MeshInstance3D = model.get_node_or_null("Driftseed/Wing_L") as MeshInstance3D
	var leaf: MeshInstance3D = model.get_node_or_null("Driftseed/CopperLeaf") as MeshInstance3D
	if body == null or left == null or right == null or leaf == null or body.mesh == null \
			or left.mesh == null or right.mesh == null or leaf.mesh == null:
		model.free()
		return false
	_body = _part(body.mesh, self)
	_body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for source: MeshInstance3D in [right, left]:
		var wing: MeshInstance3D = _part(source.mesh, _body)
		wing.transform = source.transform
		_wing_rest.append(source.basis)
		_wings.append(wing)
	if carries_leaf:
		_leaf = _part(leaf.mesh, self)
		_leaf_rest = leaf.transform
	model.free()
	return true


func _part(mesh: Mesh, parent: Node3D) -> MeshInstance3D:
	var part: MeshInstance3D = MeshInstance3D.new()
	part.mesh = mesh
	part.layers = 2
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part


func _pose(delta: float, visitor: Vector3, previous: float) -> void:
	var uncover: float = smoothstep(0.57, 0.91, _alert)
	var dash: float = smoothstep(0.0, 1.0, _retreat)
	var hop: float = absf(sin(PI * _retreat * 3.0))
	var lift: float = 0.145 * hop
	var offset: Vector3 = shelter * dash
	offset.z += 0.14 * sin(_retreat * TAU)
	var at: Vector3 = to_global(offset)
	if is_instance_valid(_ground):
		at.y = GroundSnap.height_or_sea(_ground, at.x, at.z)
	var facing: Vector3 = visitor - at
	if not is_equal_approx(_retreat, previous):
		facing = global_basis * shelter * signf(_retreat - previous)
	_yaw = lerp_angle(_yaw, atan2(facing.x, facing.z), 1.0 - exp(-delta * 11.0))
	var beat: float = sin(_time * 3.0 + phase * 7.0)
	var out: float = 1.0 - smoothstep(0.74, 1.0, _retreat)
	var size: float = (1.12 if carries_leaf else 0.94) * out
	_body.visible = size > 0.01
	_body.global_position = at + Vector3.UP * lift
	_body.global_rotation = Vector3(-0.2 * hop, _yaw, 0.075 * beat)
	# The model stands on two small feet. Follow the bank under them on landing.
	if not _wing_rest.is_empty() and is_instance_valid(_ground):
		var normal: Vector3 = _ground.data.get_normal(at)
		if normal.is_finite() and normal.y > 0.2:
			var tilt: Quaternion = Quaternion(Vector3.UP, normal.normalized())
			_body.global_basis = Basis(tilt.slerp(Quaternion.IDENTITY, hop)) * _body.global_basis
	var stretch: float = 0.96 + 0.04 * beat + hop * 0.1
	if carries_leaf:
		stretch *= lerpf(0.14, 1.0, uncover)
		_body.visible = _body.visible and (_landed or _alert >= 0.47)
	_body.scale = Vector3(1.0, stretch, 1.0) * maxf(size, 0.01)
	for i: int in 2:
		var side: float = -1.0 if i == 0 else 1.0
		if not _wing_rest.is_empty():
			var twitch: float = 0.09 * sin(4.1 * _time + phase + side * 0.8)
			var fold: float = (1.0 - uncover) * 0.65 + twitch
			_wings[i].basis = Basis(Vector3.RIGHT, -0.76 * hop) \
					* Basis(Vector3.BACK, -side * fold) * _wing_rest[i]
			continue
		var spread: float = lerpf(1.4, 0.54, uncover) + 0.13 * beat
		_wings[i].rotation = Vector3(-0.34 - hop * 0.9, 0.0, -side * spread)
	if carries_leaf:
		_carry(at, lift, size, uncover, beat, hop)


func _carry(at: Vector3, lift: float, size: float, uncover: float, beat: float, hop: float) -> void:
	# The first time through, a leaf falls, rests and then walks away.
	# Later visits find the same leaf. Never fly it back up the tree.
	var drop: float = 0.0 if _landed else 1.0 - smoothstep(0.0, 0.49, _alert)
	var flutter: Vector3 = Vector3(sin(drop * TAU), drop * 2.5, 0.4 * sin(drop * PI))
	_leaf.visible = size > 0.01 and drop < 1.0
	var reveal: float = 1.0 - smoothstep(0.84, 1.0, drop)
	if not _wing_rest.is_empty():
		var rest: Transform3D = _body.global_transform * _leaf_rest
		var turn: float = -0.9 + drop * 4.0
		var landing: Basis = Basis.from_euler(Vector3(0.0, turn, 0.73 * sin(drop * TAU)))
		var air: Transform3D = Transform3D(landing * maxf(0.01, size * reveal),
				at + flutter + Vector3.UP * (lift + size * 0.06))
		_leaf.global_transform = air.interpolate_with(rest, uncover)
		return
	_leaf.global_position = at + flutter + Vector3.UP * (lift + size * lerpf(0.08, 0.43, uncover))
	_leaf.global_rotation = Vector3(-0.40 * uncover, -0.9 + 0.18 * beat + drop * 4.0,
			(0.28 + 0.13 * beat + 0.22 * hop) * uncover + 0.73 * sin(drop * TAU))
	_leaf.scale = Vector3(1.28, 1.0, 1.0) * maxf(0.01, 0.6 * size * reveal)
