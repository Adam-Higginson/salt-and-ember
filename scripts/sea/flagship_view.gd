extends Node3D
## Stage the Returners in the glass without moving their quest-controlled hulls.

const Storm = preload("res://scripts/sea/spyglass_storm.gd")
const Vessel = preload("res://scripts/sea/spyglass_vessel.gd")
const BRIG: PackedScene = preload("res://assets/placeholder/fleet/escort.glb")
const CUTTER: PackedScene = preload("res://assets/placeholder/fleet/cutter.glb")
const BASE_FOV: float = 14.0
const CENTRE: Vector3 = Vector3(0, 0.343, -0.16)
const ARM: Vector3 = Vector3(-0.54, 0.04, -0.84)

var _storm: Storm
var _ship: FarShip
var _flag: MeshInstance3D


func build(lead: FarShip) -> void:
	_ship = lead
	_storm = Storm.new()
	add_child(_storm)
	_storm.build(lead.hull_length)
	var flagship: Vessel = Vessel.new()
	add_child(flagship)
	flagship.build(lead, null, 0.0, _storm)
	_flag = flagship.flag
	_escort(^"../ShipLeft", BRIG, -0.993, 5.32, 2.25)
	_escort(^"../ShipTiny", CUTTER, 0.848, 3.45, 4.45)


## Pan in screen heights from the arch on the blue pennant.
func aim(camera: Camera3D, offset: Vector2, opening: bool = false) -> Vector2:
	var centre: Vector3 = to_global(CENTRE * _ship.hull_length)
	camera.global_position = to_global((CENTRE + ARM.normalized() * 8.1) * _ship.hull_length)
	camera.look_at(centre)
	var bounds: AABB = _flag.get_aabb()
	var target: Vector3 = _flag.to_global(bounds.position + bounds.size * Vector3(0.7, 0.5, 0.3))
	var local: Vector3 = camera.to_local(target)
	# Measure in unzoomed screen heights so magnifying never steers the lens.
	var height: float = -local.z * 2.0 * tan(deg_to_rad(BASE_FOV * 0.5))
	if opening:
		return Vector2(-local.x, local.y) / height
	var axes: Basis = camera.global_basis
	camera.look_at(target + (axes.x * offset.x - axes.y * offset.y) * height)
	return offset


func _escort(path: NodePath, rig: PackedScene, across: float,
		behind: float, phase: float) -> void:
	var ship: FarShip = _ship.get_node_or_null(path) as FarShip
	if ship == null or not ship.visible:
		return
	var vessel: Vessel = Vessel.new()
	vessel.position = (Storm.RIGHT * across + Storm.AWAY * behind) * _ship.hull_length
	add_child(vessel)
	vessel.build(ship, rig, phase, _storm)
