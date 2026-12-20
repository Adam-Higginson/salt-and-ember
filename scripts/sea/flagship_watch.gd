extends Node3D
## The summit close-up uses visual bodies only. The landing owns speech and collision.

const DECK: PackedScene = preload("res://assets/placeholder/fleet/quarterdeck.glb")
const HAND: PackedScene = preload("res://assets/placeholder/fleet/deckhand.glb")
const VALE: CharacterParts = preload("res://data/characters/cast/vale.tres")
const ORRIN: CharacterParts = preload("res://data/characters/cast/orrin.tres")
const WHEEL: PackedScene = preload("res://scenes/prototype/deck/ships_wheel.tscn")
const BARREL: PackedScene = preload("res://scenes/prototype/deck/deck_barrel.tscn")
const CRATE: PackedScene = preload("res://scenes/prototype/deck/deck_crate.tscn")
const COIL: PackedScene = preload("res://scenes/prototype/deck/deck_rope_coil.tscn")
const WINDLASS: PackedScene = preload("res://scenes/prototype/deck/windlass.tscn")
const METRE: float = 0.045

var _time: float = 0.0
var _wheel: Node3D
var _vale: CharacterModel
var _orrin: CharacterModel
var _porter: Node3D
var _left: Node3D
var _right: Node3D
var _hands: Array[Node3D] = []


func _ready() -> void:
	var deck: Node3D = DECK.instantiate() as Node3D
	add_child(deck)
	_paint(deck, Color.WHITE)
	var helm: Node3D = _prop(WHEEL, Vector3(-0.082, 0.224, 0.334), self)
	_wheel = helm.get_node(^"Wheel") as Node3D
	var light: OmniLight3D = OmniLight3D.new()
	light.position = Vector3(-0.26, 0.39, -0.28)
	light.light_color = Color("ffdfb0")
	light.light_energy = 1.15
	light.omni_range = 0.98 * global_basis.x.length()
	light.omni_attenuation = 0.0
	add_child(light)
	_orrin = _officer(ORRIN)
	_orrin.position = Vector3(-0.082, 0.224, 0.367)
	_orrin.grip_left = _handle(-0.36)
	_orrin.grip_right = _handle(0.36)
	_orrin.grip = 1.0
	_vale = _officer(VALE)
	var island: Marker3D = Marker3D.new()
	island.position = Vector3(-1.1, 0.22, -1.0)
	add_child(island)
	_vale.watch = island
	_vale.turn_head(0.0)
	_prop(WINDLASS, Vector3(0.0, 0.155, -0.36), self)
	_prop(COIL, Vector3(-0.101, 0.13, -0.25), self)
	_prop(BARREL, Vector3(-0.122, 0.11, 0.045), self)
	_prop(BARREL, Vector3(-0.119, 0.11, 0.012), self)
	_prop(CRATE, Vector3(0.075, 0.114, 0.174), self)
	_prop(CRATE, Vector3(0.048, 0.114, 0.174), self)
	_prop(CRATE, Vector3(0.062, 0.139, 0.174), self)
	_porter = _sailor(Color("d79334"))
	_left = _porter.get_node(^"PortLeg") as Node3D
	_right = _porter.get_node(^"StarboardLeg") as Node3D
	_prop(CRATE, Vector3(0, 1.10, -0.46), _porter, 0.86)
	for arm: String in ["PortArm", "StarboardArm"]:
		(_porter.get_node(arm) as Node3D).rotation.x = 0.67
	for side: int in [-1, 1]:
		var hand: Node3D = _sailor(Color("126578") if side < 0 else Color("97353b"))
		hand.position = Vector3(side * 0.116, 0.112, -0.076 if side < 0 else 0.14)
		hand.rotation.y = -side * PI * 0.5
		_hands.append(hand)
	_process(0.0)


func _process(delta: float) -> void:
	_time += delta
	_wheel.rotation.z = 0.37 * sin(_time * 1.37) + 0.12 * sin(_time * 2.6)
	_orrin.rotation.y = 0.12 * sin(_time * 1.37)
	_keep_watch()
	_carry_supplies()
	_haul_lines()


func _keep_watch() -> void:
	# Vale walks out to the bow, scans the island, then goes back to the waist.
	var phase: float = fmod(_time + 1.9, 16.0)
	var outward: float = clampf(phase / 5.0, 0.0, 1.0)
	var back: float = clampf((phase - 8.5) / 5.0, 0.0, 1.0)
	var z: float = lerpf(0.04, -0.325, outward - back)
	_vale.position = Vector3(-0.065, _floor_at(z), z)
	_vale.head_turn = smoothstep(4.9, 5.8, phase) * (1.0 - smoothstep(7.2, 7.9, phase))
	_vale.walks = phase < 5.0 or (phase > 8.5 and phase < 13.5)
	_vale.walking_speed = 1.7 if _vale.walks else 0.0
	_vale.rotation.y = 0.74 * smoothstep(5.0, 6.2, phase) + 0.22 * sin(phase * 2.0) \
			* smoothstep(5.0, 6.0, phase)
	_vale.rotation.y = lerpf(_vale.rotation.y, PI, smoothstep(7.75, 8.5, phase))
	_vale.rotation.y *= 1.0 - smoothstep(13.6, 15.7, phase)


func _carry_supplies() -> void:
	# The opposite lane stays clear of the officer and both sets of shrouds.
	var trip: float = fmod(_time + 1.2, 10.0)
	var along: float = clampf(trip / 4.2, 0.0, 1.0) - clampf((trip - 5.0) / 4.2, 0.0, 1.0)
	var cargo_z: float = lerpf(-0.206, 0.059, along)
	_porter.position = Vector3(0.064, _floor_at(cargo_z), cargo_z)
	_porter.rotation.y = PI * (1.0 - smoothstep(4.2, 5.0, trip) + smoothstep(9.2, 10.0, trip))
	var cycle: float = (along if trip < 5.0 else 1.0 - along) * 5.0
	var move: float = smoothstep(0.0, 0.23, minf(cycle, 5.0 - cycle))
	_step(_left, fposmod(cycle, 1.0), move)
	_step(_right, fposmod(cycle + 0.5, 1.0), move)
	_porter.position.y -= 0.002 * move * absf(cos(cycle * TAU))


func _haul_lines() -> void:
	for i: int in _hands.size():
		var sailor: Node3D = _hands[i]
		var pull: float = sin(_time * (2.6 + i * 0.53) + i * 3.0)
		sailor.rotation.x = -0.06 + 0.13 * pull
		(sailor.get_node(^"PortArm") as Node3D).rotation.x = 1.03 + pull * 0.56
		(sailor.get_node(^"StarboardArm") as Node3D).rotation.x = 1.03 - pull * 0.56


# Plant for half a stride, then bend the knee to clear the boards on the return.
func _step(leg: Node3D, phase: float, amount: float) -> void:
	var lift: float = sin(PI * maxf(0.0, phase * 2.0 - 1.0)) * amount
	var swing: float = (absf(phase - 0.5) * 4.0 - 1.0) * amount
	leg.rotation.x = swing * 0.39 + lift * 0.46
	(leg.get_child(0) as Node3D).rotation.x = -lift * 0.98


func _officer(parts: CharacterParts) -> CharacterModel:
	var actor: CharacterModel = CharacterModel.new()
	actor.parts_override = parts
	actor.scale = Vector3.ONE * METRE
	add_child(actor)
	if actor.skeleton == null:
		var uniform: Color = Color("254582") if parts == VALE else Color("965629")
		var fallback: Node3D = _sailor(uniform)
		fallback.reparent(actor, false)
		fallback.scale = Vector3.ONE
	return actor


func _handle(x: float) -> Marker3D:
	var handle: Marker3D = Marker3D.new()
	handle.position = Vector3(x, 0.23, 0)
	_wheel.add_child(handle)
	return handle


func _sailor(coat: Color) -> Node3D:
	var sailor: Node3D = HAND.instantiate() as Node3D
	sailor.scale = Vector3.ONE * METRE
	_paint(sailor, coat)
	add_child(sailor)
	return sailor


func _paint(root: Node3D, coat: Color) -> void:
	for child: Node in root.get_children():
		var part: MeshInstance3D = child as MeshInstance3D
		for i: int in part.mesh.get_surface_count():
			var source: StandardMaterial3D = part.mesh.surface_get_material(i) as StandardMaterial3D
			var mat: StandardMaterial3D = source.duplicate() as StandardMaterial3D
			mat.disable_fog = true
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
			if source.resource_name == "Coat":
				mat.albedo_color = coat
			if source.resource_name == "Scarf":
				mat.albedo_color = coat.lightened(0.26)
			if source.resource_name == "Pane":
				mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				mat.albedo_color = Color(1.18, 0.63, 0.19)
			part.set_surface_override_material(i, mat)


# Use the lightweight deck meshes without bringing the playable ship's physics offshore.
func _prop(scene: PackedScene, pos: Vector3, parent: Node3D, size: float = METRE) -> Node3D:
	var source: Node = scene.instantiate()
	var prop: Node3D = Node3D.new()
	for child: Node in source.get_children():
		if child is MeshInstance3D or child.name == &"Wheel":
			child.owner = null
			for piece: Node in child.get_children():
				piece.owner = null
			source.remove_child(child)
			prop.add_child(child)
	source.free()
	prop.position = pos
	prop.scale = Vector3.ONE * size
	parent.add_child(prop)
	return prop


# Piecewise rise of the main deck in make_flagship.py.
func _floor_at(z: float) -> float:
	if z > -0.15:
		return 0.108 + absf(z) * 0.027
	if z > -0.26:
		return lerpf(0.112, 0.129, (-z - 0.15) / 0.11)
	return lerpf(0.129, 0.15, (-z - 0.26) / 0.09)
