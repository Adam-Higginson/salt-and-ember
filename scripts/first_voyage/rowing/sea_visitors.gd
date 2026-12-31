extends Node3D
## Rays forage on the sand on either side of the rock bar. The deep swimmer follows the shelf into
## open water, oblivious to the twins. No contacts, prompts or camera cuts.

const MANTA := preload("res://assets/placeholder/grave/manta.glb")
const GIANT := "res://assets/third_party/tripo/reef_deep/reef_deep.glb"
const SKIN := preload("res://shaders/sea_visitor.gdshader")
const COURSE := Vector3(0.91, 0, -0.415)
const OFFSHORE := Vector3(-0.415, 0, -0.91)
const RADIUS := 26.0
const SPEED := 2.15

var _rays: Array[Node3D] = []
var _giant: Node3D
var _drop: Vector3
var _boat: Rowboat
var _clock: float = 0.0
var _along: float = 0.0


func build(boat: Rowboat, drop: Vector3) -> void:
	_boat = boat
	_drop = drop
	for i: int in 3:
		var ray := MANTA.instantiate() as Node3D
		add_child(ray)
		_paint(ray, true, i * 1.74)
		ray.scale = Vector3.ONE * (0.34 if i == 0 else 0.57 - i * 0.06)
		_rays.append(ray)
	if ResourceLoader.exists(GIANT):
		_giant = (load(GIANT) as PackedScene).instantiate() as Node3D
		add_child(_giant)
		_paint(_giant, false, 0.0)
		_giant.scale = Vector3.ONE * 15.0
		_giant.hide()
	_process(0.0)


func _paint(model: Node3D, ray: bool, phase: float) -> void:
	var paint := ShaderMaterial.new()
	paint.shader = SKIN
	paint.set_shader_parameter(&"ray", ray)
	paint.set_shader_parameter(&"phase", phase)
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		var source := part.get_active_material(0) as StandardMaterial3D
		if not ray and source:
			paint.set_shader_parameter(&"skin", source.albedo_texture)
		part.material_override = paint
		part.extra_cull_margin = 1.8
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if ray \
				else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _process(delta: float) -> void:
	_clock += delta
	for i: int in _rays.size():
		# BayPlanting.DOMES and BayLife.MEADOW leave two runs of clear sand.
		var near_pier := i == 0
		var centre := Vector2(-1.25, 15.58) if near_pier else Vector2(4.8, 22.35)
		var radii := Vector2(0.66, 0.5) if near_pier else Vector2(1.62, 1.48)
		var angle := _clock * (0.49 if near_pier else 0.31) + 1.32 * i
		var mark := centre + radii * Vector2.from_angle(angle)
		var depth := 0.24 + 0.05 * cos(angle) if near_pier else 0.53 + i * 0.06
		var ray := _rays[i]
		ray.global_position = BayFrame.point(mark.x, mark.y, -depth)
		var heading := BayFrame.AHEAD * (radii.y * cos(angle)) - BayFrame.RIGHT * (radii.x * sin(angle))
		ray.rotation.y = atan2(-heading.x, -heading.y)
	if not _giant:
		return
	# Time the first pass on entering the channel. After that she keeps
	# swimming even if the player turns away, coasts or doubles back.
	if not _giant.visible:
		var distance := _boat.global_position.distance_to(_drop)
		if distance > 23.0:
			return
		_along = -distance * SPEED / 4.2
		_giant.show()
	_along += delta * SPEED
	# The outer arc takes her back into the murk. Tangential to the reef
	# at the top of the pass, with room for the inshore pectoral fin.
	var turn := _along / RADIUS
	var offshore := 1.0 - cos(turn)
	var spot := _drop + Vector3(1.85, -6.4, -3.4)
	spot += COURSE * RADIUS * sin(turn) + OFFSHORE * RADIUS * offshore
	spot.y -= 10.0 * offshore
	var forward := COURSE * cos(turn) + (OFFSHORE + Vector3.DOWN * (10.0 / RADIUS)) * sin(turn)
	_giant.global_position = spot
	_giant.look_at(spot + forward, Vector3.UP, true)
