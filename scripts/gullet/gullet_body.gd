class_name GulletBody
extends Node3D
## What you see of the Gullet, and the places on it that matter (#1180). The mouth is over its
## own origin and looks along +Z, at the dais. The encounter tells it what to do by name; this
## decides how that looks, so the grey shape and the real creature are the same fight.

const CHEEK: Vector3 = Vector3(8.0, 3.1, 0.55)
const IRON: Vector3 = Vector3(0.0, 2.5, 0.6)
const ASLEEP: float = -3.1
const UNDER: float = -19.0
const STONE: Color = Color("3c4a57")
const PALE: Color = Color("c9d8d8")
const GoldRing = preload("res://scripts/great_mooring/spaces/gold_ring.gd")

## Left and right as you face it, and then the iron in its throat.
var plates: Array[GulletPlate] = []
var iron: GulletPlate
var eyes: Array[MeshInstance3D] = []
var throat_light: OmniLight3D
var breath: float = 0.0
var _holder: Node3D
var _jaw: Node3D
var _glow: MeshInstance3D
var _mark: Array[OmniLight3D] = []
var _moving: Tween
var _open: float = 0.0


func _ready() -> void:
	_holder = Node3D.new()
	_holder.name = "Holder"
	add_child(_holder)
	_build()
	for side: int in 2:
		plates.append(_plate(Vector3(CHEEK.x * (-1.0 if side == 0 else 1.0), CHEEK.y, CHEEK.z),
				Vector3(4.6, 5.2, 0.9), 3, 2.7))
	iron = _plate(IRON, Vector3(3.0, 3.0, 0.5), 4, 4.6)
	iron.name = "Iron"
	iron.hide()
	sleep()


func _build() -> void:
	_jaw = Node3D.new()
	_holder.add_child(_jaw)
	for i: int in 15:
		var turn: float = PI * i / 14.0
		var block: MeshInstance3D = _lump(_jaw, Vector3(-cos(turn) * 7.2, sin(turn) * 7.2 + 0.4, 0),
				Vector3(1.9, 2.2, 2.4), STONE)
		block.rotation.z = PI / 2 - turn
		var outer: MeshInstance3D = _lump(_jaw, Vector3(-cos(turn) * 9.6, sin(turn) * 8.6 + 0.6, -1.2),
				Vector3(2.6, 3.0, 3.4), STONE.darkened(0.2))
		outer.rotation.z = PI / 2 - turn
	for i: int in 6:
		_lump(_holder, Vector3(0, 4.0 + i * 2.1, -9.0 - i * 1.6), Vector3(30 - i * 4.2, 2.1, 17 - i * 1.5),
				STONE.darkened(0.35 - i * 0.03))
	for i: int in 9:
		var hoop: MeshInstance3D = MeshInstance3D.new()
		var ring: TorusMesh = TorusMesh.new()
		ring.inner_radius = 5.6 - i * 0.45
		ring.outer_radius = 6.9 - i * 0.45
		hoop.mesh = ring
		hoop.material_override = _coat(Color("16222c").darkened(i * 0.07))
		hoop.rotation.x = PI / 2
		hoop.position = Vector3(0, 1.6, -1.5 - i * 1.7)
		_holder.add_child(hoop)
	for spot: Vector4 in [Vector4(-3.3, 9.9, 1.0, 1.0), Vector4(4.3, 9.4, 0.75, 1.0),
			Vector4(-6.3, 8.0, 0.7, 1.0), Vector4(6.0, 7.6, 0.55, 1.0)]:
		var eye: MeshInstance3D = MeshInstance3D.new()
		var ball: SphereMesh = SphereMesh.new()
		ball.radius = spot.z
		ball.height = spot.z * 1.3
		eye.mesh = ball
		var shine: StandardMaterial3D = _coat(PALE)
		shine.emission_enabled = true
		shine.emission = PALE
		shine.emission_energy_multiplier = 0.8
		eye.material_override = shine
		eye.position = Vector3(spot.x, spot.y, 0.9)
		_holder.add_child(eye)
		eyes.append(eye)
	_glow = MeshInstance3D.new()
	var star: SphereMesh = SphereMesh.new()
	star.radius = 0.22
	star.height = 0.44
	_glow.mesh = star
	var cold: StandardMaterial3D = _coat(Color("bff8ff"))
	cold.emission_enabled = true
	cold.emission = Color("7fe9f5")
	cold.emission_energy_multiplier = 6.0
	_glow.material_override = cold
	_glow.position = Vector3(0, 1.8, -16)
	_holder.add_child(_glow)
	throat_light = OmniLight3D.new()
	throat_light.light_color = Color("62d8ea")
	throat_light.omni_range = 17.0
	throat_light.light_energy = 0.0
	throat_light.position = Vector3(0, 2.2, -7)
	_holder.add_child(throat_light)


func _plate(at: Vector3, size: Vector3, times: int, holds: float) -> GulletPlate:
	var plate: GulletPlate = GulletPlate.new()
	plate.cracks = times
	plate.holds = holds
	plate.help = 5.0
	plate.rings = [Transform3D(Basis.IDENTITY, Vector3(0, 0, size.z / 2 + 0.35))]
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape.shape = box
	plate.add_child(shape)
	_holder.add_child(plate)
	plate.position = at
	_lump(plate, Vector3.ZERO, size, STONE.lightened(0.08))
	var hoop: MeshInstance3D = MeshInstance3D.new()
	var ring: TorusMesh = TorusMesh.new()
	ring.inner_radius = 0.62
	ring.outer_radius = 0.9
	hoop.mesh = ring
	hoop.rotation.x = PI / 2
	hoop.position.z = size.z / 2 + 0.3
	hoop.material_override = _coat(GoldRing.GOLD)
	hoop.name = "Ring"
	plate.add_child(hoop)
	var mark: OmniLight3D = OmniLight3D.new()
	mark.light_color = GoldRing.COMES_GLOW
	mark.omni_range = 7.0
	mark.light_energy = 0.0
	mark.position.z = 2.2
	plate.add_child(mark)
	_mark.append(mark)
	return plate


func all_plates() -> Array[GulletPlate]:
	return [plates[0], plates[1], iron]


## Green where a hook will hold, as everywhere in the mooring.
func show_rings() -> void:
	var all: Array[GulletPlate] = all_plates()
	for i: int in all.size():
		var ring: MeshInstance3D = all[i].get_node(^"Ring") as MeshInstance3D
		var lit: bool = all[i].is_exposed
		ring.material_override = _coat(GoldRing.COMES if lit else GoldRing.GOLD, 0.9 if lit else 0.0)
		_mark[i].light_energy = 3.5 if lit else 0.0


func mouth() -> Vector3:
	return _holder.to_global(Vector3(0, 3.4, 0.5))


## Half in the water, shut, and nothing but an old arch.
func sleep() -> void:
	_stop()
	_holder.position.y = ASLEEP
	_holder.rotation = Vector3.ZERO
	throat_light.light_energy = 0.0
	_glow.hide()
	for eye: MeshInstance3D in eyes:
		eye.scale = Vector3(1, 0.02, 1)
		eye.hide()


func open_eye(which: int) -> void:
	eyes[which].show()
	create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT) \
			.tween_property(eyes[which], "scale:y", 1.0, 0.45)


func rise(seconds: float) -> void:
	for eye: MeshInstance3D in eyes:
		eye.show()
		eye.scale.y = 1.0
	_glow.show()
	_move().tween_property(_holder, "position:y", 0.0, seconds).set_trans(Tween.TRANS_SINE)
	create_tween().tween_property(throat_light, "light_energy", 3.0, seconds)


func dive(seconds: float) -> void:
	_move().tween_property(_holder, "position:y", UNDER, seconds) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	create_tween().tween_property(throat_light, "light_energy", 0.0, seconds * 0.6)


func be_under() -> void:
	_stop()
	_holder.position.y = UNDER


## Draws back to spit, [param much] from 0 to 1.
func draw_breath(much: float) -> void:
	breath = much
	_holder.rotation.x = -0.1 * much
	throat_light.light_energy = lerpf(3.0, 9.0, much)


func spit() -> void:
	breath = 0.0
	var flung: Tween = create_tween()
	flung.tween_property(_holder, "rotation:x", 0.08, 0.06)
	flung.tween_property(_holder, "rotation:x", 0.0, 0.5)
	throat_light.light_energy = 3.0


## Its armour stands open while it gets its breath.
func gape(open: bool) -> void:
	_open = 1.0 if open else 0.0
	show_rings()


## Gives a little under the chain, and jolts when something cracks.
func flinch(plate: GulletPlate) -> void:
	var way: float = signf(plate.position.x)
	var jolt: Tween = create_tween()
	jolt.tween_property(_holder, "rotation:z", 0.05 * way, 0.07)
	jolt.tween_property(_holder, "rotation:z", 0.0, 0.6).set_trans(Tween.TRANS_ELASTIC) \
			.set_ease(Tween.EASE_OUT)


func bare_iron(shown: bool) -> void:
	iron.visible = shown
	show_rings()


func _process(_delta: float) -> void:
	for plate: GulletPlate in all_plates():
		var ring: Node3D = plate.get_node(^"Ring") as Node3D
		ring.rotation.z = 0.0
		if plate.is_torn:
			continue
		var shiver: float = 0.05 * plate.strain if plate.is_pulled else 0.0
		var rest: Vector3 = _rest_of(plate)
		plate.position = rest + Vector3(0, 0, plate.strain * 0.7 + _open * 0.25) \
				+ Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shiver


func _rest_of(plate: GulletPlate) -> Vector3:
	if plate == iron:
		return IRON
	return Vector3(CHEEK.x * (-1.0 if plate == plates[0] else 1.0), CHEEK.y, CHEEK.z)


func _move() -> Tween:
	_stop()
	_moving = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	return _moving


func _stop() -> void:
	if _moving != null:
		_moving.kill()
	_moving = null


func _lump(parent: Node3D, at: Vector3, size: Vector3, tint: Color) -> MeshInstance3D:
	var lump: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	lump.mesh = box
	lump.position = at
	lump.material_override = _coat(tint)
	parent.add_child(lump)
	return lump


func _coat(tint: Color, glows: float = 0.0) -> StandardMaterial3D:
	var coat: StandardMaterial3D = StandardMaterial3D.new()
	coat.albedo_color = tint
	coat.roughness = 0.8
	if glows > 0.0:
		coat.emission_enabled = true
		coat.emission = GoldRing.COMES_GLOW
		coat.emission_energy_multiplier = glows
	return coat
