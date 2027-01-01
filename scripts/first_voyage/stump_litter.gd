extends Node3D
## The bed of leaves at the Stumpback's feet. All movement is sampled
## from film time so skipping and watching leave exactly the same ground.
const Banks = preload("res://scripts/first_voyage/bay_planting.gd")
const CAPS := "res://assets/third_party/tripo/honey_caps/honey_caps.glb"
const COPPER: Mesh = preload("res://assets/placeholder/shrine_wood/copper_leaf.res")

var sprout: Vector3
var _caps: ThirdPartyModel
var _clods: Array[Node3D] = []
var _rests := PackedVector3Array()
var _landings := PackedVector3Array()
var _ground: Terrain3D


func setup(ground: Terrain3D, centre: Vector3, turn: float) -> void:
	_ground = ground
	global_transform = Transform3D(Basis(Vector3.UP, turn), _floor_at(centre))
	sprout = _floor_at(to_global(Vector3(.19, 0, -.47)))
	_caps = ThirdPartyModel.new()
	_caps.path = CAPS
	_caps.fit_size = Vector3(.23, .17, .22)
	_caps.rotation.y = 1.15
	add_child(_caps)
	for i: int in 8:
		var phase := .85 + i * .72
		var foot := _bed(Vector3(.47 * sin(phase), 0, -.41 * cos(phase)))
		_prop(Banks.MOSS_BOULDER, foot - Vector3.UP * .092,
				Vector3(.38, .18 + .04 * sin(i * 3.4), .23), -phase, Color(.88, .95, .64))
		if i % 2 == 0:
			_prop(Banks.FERN_BANK, foot - Vector3.UP * .024,
					Vector3(.34, .145, .22), phase, Color(.91, .96, .65))
		if i != 7:
			_prop(Banks.CLUMPS[i % 2], _bed(foot * 1.14) - Vector3.UP * .013,
					Vector3(.16, .097, .17), phase, Color(.88, .89, .52))
	for i: int in 17:
		var angle := i * 2.4
		var radius := .5 + .19 * sin(i * 5.7)
		if cos(angle) < -.5 and sin(angle) > -.15:
			continue
		var leaf := MeshInstance3D.new()
		leaf.mesh = COPPER
		leaf.position = _bed(Vector3(sin(angle), 0, cos(angle)) * radius)
		leaf.position.y += .024 + .06 * (1.0 - smoothstep(.44, .63, radius))
		leaf.rotation = Vector3(.14 * sin(angle), angle + .55, .32 * cos(angle))
		leaf.scale = Vector3.ONE * (.31 + .12 * sin(angle * 3))
		add_child(leaf)
	# A dark bed of loam fills the gap left by the broken roots.
	_prop(Banks.DOME_ROCK, to_local(sprout) + Vector3(0, -.068, -.134),
			Vector3(.44, .091, .65), -.21, Color(.31, .2, .12))
	# Two broken lips of soil around the caps. The seam opens towards the camera.
	for i: int in 14:
		var side := -1.0 if i % 2 == 0 else 1.0
		var offset := Vector3(side * .053, 0, -.059 * floorf(i * .5))
		offset.x += .012 * sin(i * 1.6)
		var at := _bed(to_local(sprout) + offset)
		var size := Vector3(.153, .081 + .022 * cos(i * 1.6), .128) * (.82 + .2 * cos(i * 4.3))
		var clod := _prop(Banks.SHORE_ROCK if i % 3 else Banks.DOME_ROCK, at, size,
				i * 1.72, Color(.54, .36, .24))
		_clods.append(clod)
		_rests.append(at - Vector3.UP * .035)
		var toss := Vector3(side * (.26 + .27 * absf(sin(i * 1.4))), 0, .3 * cos(i * 8.4))
		_landings.append(_bed(at + toss) - Vector3.UP * .055)
	awaken(0.0)


func _floor_at(at: Vector3) -> Vector3:
	at.y = GroundSnap.height_at(_ground, at.x, at.z)
	return at


func _bed(at: Vector3) -> Vector3:
	return to_local(_floor_at(to_global(at)))


func _prop(path: String, at: Vector3, extent: Vector3, yaw: float, tint: Color) -> ThirdPartyModel:
	var piece := ThirdPartyModel.new()
	piece.path = path
	piece.fit_size = extent
	piece.stretch = true
	piece.tint = tint
	piece.position = at
	piece.rotation.y = yaw
	add_child(piece)
	return piece


func awaken(seconds: float) -> void:
	var lift := smoothstep(7.1, 8.6, seconds) - smoothstep(13.12, 13.77, seconds)
	_caps.position = to_local(sprout) + Vector3.UP * (-.006 + lift * .045 - .021 * smoothstep(13.12, 13.77, seconds))
	_caps.rotation.z = -.07 - .21 * lift
	for i: int in _clods.size():
		var side := -1.0 if i % 2 == 0 else 1.0
		var delay := floorf(i * .5) * .16
		var split := smoothstep(7.1 + delay, 7.96 + delay, seconds)
		var from := _rests[i] + Vector3(side * .024, .052 * exp(-delay * 3.0), 0) * split
		var duration := .42 + .19 * absf(sin(i * 4.3))
		var t := clampf((seconds - 13.06 - delay * .26) / duration, 0, 1)
		var clod := _clods[i]
		clod.position = from.lerp(_landings[i], t)
		clod.position.y += 4.9 * duration * duration * t * (1.0 - t)
		clod.rotation = Vector3(t * TAU, i * 1.72, side * (.12 * split + t * TAU))
