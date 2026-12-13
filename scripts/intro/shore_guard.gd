class_name ShoreGuard
extends Node
## Keeps the player on the home island (#294): you can wade into the shallows
## but not off into the sea. The island's land has no wall of its own at the
## shore. Movement checks support ahead, then a fallback checks the
## ground: if you're standing where the land has gone below [member wade_depth]
## under the sea and you aren't up on something (the jetty), you're put back
## where you last stood safely (on the ground, never partway through a fall)
## and stopped.

## The island's land.
@export var terrain: Terrain3D
## The player kept on it.
@export var player: Player3D
## How deep under the sea the land may be where you stand, in metres.
@export var wade_depth: float = 0.5
## Standing higher than this above the sea always counts as safe (the jetty's
## deck is 1.3 m up), so the jetty works over deep water.
@export var deck_height: float = 0.6

## Highest ledge the twins can pull themselves onto, in metres.
@export_range(0.45, 1.4) var mantle_height: float = 1.12

var _rings: Array[SplashRing] = []
var _stride: float = 0.0
var _side: float = 1.0
var _landed: bool = false
var _last_safe: Vector3 = Vector3.ZERO
var _has_safe: bool = false

@onready var _sea: Sea = get_node_or_null("../SeaSurface") as Sea
@onready var _spray: SeaSplashes = get_node_or_null("../SeaSpray/Splashes") as SeaSplashes
@onready var _deck: CollisionShape3D = get_node_or_null(
		"../Island/Jetty/Walkway/DeckShape") as CollisionShape3D


func _ready() -> void:
	# After the player has moved this tick.
	process_physics_priority = 10
	if player != null:
		player.shore = self
		player.landed.connect(_on_landed)


func _physics_process(delta: float) -> void:
	if player == null or terrain == null or not player.is_inside_tree():
		return
	var here: Vector3 = player.global_position
	if is_safe(here):
		# Only somewhere you're standing: a spot partway through a fall off
		# the jetty would only put you back in the air.
		if player.is_on_floor():
			_last_safe = here
			_has_safe = true
	elif _has_safe:
		player.global_position = _last_safe
		player.reset_motion()
		player.reset_physics_interpolation()
		_landed = false
		_stride = 0.0
	_update_wake(delta)
	_landed = false


## Whether [param spot] is somewhere you may stand: the land there is above
## [member wade_depth] under the sea, or you're high above it.
func is_safe(spot: Vector3) -> bool:
	if spot.y > deck_height:
		return true
	var ground: float = GroundSnap.height_at(terrain, spot.x, spot.z)
	return not is_nan(ground) and ground > -wade_depth


## Keep the sideways part of a stride at a drop into the sea. A jump with
## support on the far side can cross a gap. Recheck when steering in flight.
func guard_motion(flat: Vector3, seconds: float, delta: float) -> Vector3:
	if terrain == null or flat.is_zero_approx():
		return flat
	var here: Vector3 = player.global_position
	var stride: Vector3 = flat * delta
	var ahead: Vector3 = flat.normalized() * 0.14
	if seconds > 0.0 and supported(here + flat * maxf(seconds, delta) + ahead):
		return flat
	if supported(here + stride + ahead):
		# Ease off over the last half-metre, leaving room to turn along the edge.
		if not supported(here + flat.normalized() * 0.5):
			return flat * 0.5
		return flat
	var side: Vector3 = Vector3(flat.x, 0.0, 0.0)
	if not is_zero_approx(side.x) and supported(here + side * delta + side.normalized() * 0.14):
		return side
	side = Vector3(0.0, 0.0, flat.z)
	if not is_zero_approx(side.z) and supported(here + side * delta + side.normalized() * 0.14):
		return side
	return Vector3.ZERO


## High empty air is not a landing. The jetty and rocks have solid tops
## even where the terrain underneath is deep water.
func supported(spot: Vector3) -> bool:
	var ground: float = GroundSnap.height_at(terrain, spot.x, spot.z)
	if not is_nan(ground) and ground > -wade_depth:
		return true
	var end: Vector3 = Vector3(spot.x, -wade_depth, spot.z)
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			spot + Vector3.UP * 1.2, end, player.collision_mask, [player.get_rid()])
	var hit: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or not hit.collider is StaticBody3D:
		return false
	# The model size includes the outer piles. Its last visible plank ends
	# half a metre before the seaward end of the rectangular deck collider.
	if _deck != null and hit.collider == _deck.get_parent():
		var box: BoxShape3D = _deck.shape as BoxShape3D
		if box != null and _deck.to_local(spot).z < -box.size.z * 0.5 + 0.52:
			return false
	var normal: Vector3 = hit.normal
	return normal.y >= cos(player.floor_max_angle)


## Look for a low, solid lip and enough space to move the full capsule over it.
## This also works on terrain banks behind the decorative stonework.
func mantle_offset(direction: Vector3) -> Vector3:
	var here: Vector3 = player.global_position
	var forward: Vector3 = direction.normalized()
	var lip: Vector3 = here + forward * 0.55
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			lip + Vector3.UP * (mantle_height + 0.05), lip + Vector3.UP * 0.24,
			player.collision_mask, [player.get_rid()])
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	var edge: Dictionary = space.intersect_ray(ray)
	if edge.is_empty() or edge.collider is CharacterBody3D or edge.collider is RigidBody3D:
		return Vector3.ZERO
	var point: Vector3 = edge.position
	var rise: float = point.y - here.y
	if rise > mantle_height:
		return Vector3.ZERO
	var across: Vector3 = forward * 0.96
	var destination: Vector3 = here + across
	ray.from = destination + Vector3.UP * (mantle_height + 0.08)
	ray.to = destination - Vector3.UP * 0.16
	var top: Dictionary = space.intersect_ray(ray)
	if top.is_empty() or top.collider is CharacterBody3D or top.collider is RigidBody3D:
		return Vector3.ZERO
	var normal: Vector3 = top.normal
	var landing: Vector3 = top.position
	rise = maxf(rise, landing.y - here.y)
	if normal.y < cos(player.floor_max_angle) or rise > mantle_height:
		return Vector3.ZERO
	if terrain != null and not supported(landing):
		return Vector3.ZERO
	var up: Vector3 = Vector3.UP * (rise + 0.08)
	var start: Transform3D = player.global_transform
	if player.test_move(start, up) or player.test_move(start.translated(up), across):
		return Vector3.ZERO
	return up + across


## Test the passing wave for footsteps only. The safety limit stays at mean sea level.
func in_shallows(spot: Vector3) -> bool:
	return _sea != null and spot.y < deck_height and spot.y >= -wade_depth \
			and spot.y + 0.015 < FloatOnSea.surface_height(_sea, spot)


func _on_landed(drop: float, _takeoff: Vector3) -> void:
	_landed = drop <= 18.0


func _update_wake(delta: float) -> void:
	if _sea == null:
		return
	for ring: SplashRing in _rings:
		if ring.is_showing():
			ring.spread += delta / 0.62
			ring.global_position.y = FloatOnSea.surface_height(_sea, ring.global_position) + 0.022
	var at: Vector3 = player.global_position
	if not player.controls_enabled or not player.is_on_floor() or player.is_dodging() \
			or not player.is_visible_in_tree() or not in_shallows(at):
		_stride = 0.0
		return
	var speed: float = player.travel.length()
	_stride += speed * delta
	var spacing: float = lerpf(0.52, 1.05, smoothstep(0.0, 5.0, speed))
	if not _landed and (_stride < spacing or speed < 0.1):
		return
	_stride = 0.0
	if not _landed:
		at += player.travel.normalized().cross(Vector3.UP) * 0.1 * _side
		_side = -_side
		if not in_shallows(at):
			return
	at.y = FloatOnSea.surface_height(_sea, at) + 0.022
	var size: float = 0.94 if _landed else lerpf(0.48, 0.76, smoothstep(1.0, 5.0, speed))
	var ripple: SplashRing = _free_ring()
	ripple.global_position = at
	ripple.scale = Vector3.ONE * size
	ripple.spread = 0.01
	if _spray != null and (_landed or speed >= 3.0):
		_spray.splash(at, SeaSplashes.Shape.CROWN, Vector2.ZERO, 0.1, size * 0.65)


func _free_ring() -> SplashRing:
	for ring: SplashRing in _rings:
		if not ring.is_showing():
			return ring
	var ripple: SplashRing = SplashRing.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2.ONE
	ripple.mesh = plane
	var foam: ShaderMaterial = ShaderMaterial.new()
	foam.shader = preload("res://shaders/splash_ring.gdshader")
	foam.set_shader_parameter("strength", 0.52)
	ripple.material_override = foam
	ripple.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ripple)
	_rings.append(ripple)
	return ripple
