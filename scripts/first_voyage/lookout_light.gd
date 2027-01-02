extends Node3D
## A break in the oak above the stair. The clock controls both the shafts and
## the warm backlight painted into the sprays, including after a time skip.

const Nest = preload("res://scripts/first_voyage/crows_nest.gd")
const DAPPLE: Texture2D = preload("res://assets/placeholder/greatwood/dapple.png")
const FULL := 8.0
const HONEY := Color("ffb652")
const DAY := Color("fff1c2")

var _sky: VoyageSky
var _bend: OmniLight3D
var _paper: StandardMaterial3D
var _light := SpotLight3D.new()
var _shafts := CanopyShafts.new()
var _leaves: Array[ShaderMaterial] = []
var _wood: Array[ShaderMaterial] = []


func setup(oak: Node3D, nest: Nest, sky: VoyageSky) -> void:
	_sky = sky
	name = "LookoutLight"
	_bend = nest.bend_light
	_paper = nest.bend_paper
	var old: MultiMeshInstance3D = oak.get_node("Sprays") as MultiMeshInstance3D
	_leaves.append(old.material_override as ShaderMaterial)
	_wood.append((oak.get_node("Wood") as MeshInstance3D).material_override as ShaderMaterial)
	_leaves.append((nest.get_node("Crown") as MultiMeshInstance3D).material_override as ShaderMaterial)
	var fork: MeshInstance3D = nest.get_node("Fork") as MeshInstance3D
	_wood.append(fork.mesh.surface_get_material(0) as ShaderMaterial)
	for paint: ShaderMaterial in _leaves:
		paint.set_shader_parameter(&"shade_color", Color("213528"))
		paint.set_shader_parameter(&"leaf_color", Color("354c13"))
		paint.set_shader_parameter(&"gold_color", Color("8f8c19"))
		paint.set_shader_parameter(&"gold", 0.45)
		paint.set_shader_parameter(&"light_gap", to_global(Vector3(-9.55, 13.58, 3.68)))
	_light.light_energy = FULL
	_light.light_projector = DAPPLE
	_light.light_volumetric_fog_energy = 0.0
	_light.spot_range = 27.0
	_light.spot_angle = 32.0
	_light.spot_attenuation = 0.6
	_light.shadow_enabled = true
	_light.shadow_bias = 0.06
	_light.distance_fade_enabled = true
	_light.distance_fade_begin = 44
	# Its shadow shows to about 12 m, and the swaying leaves have it drawn again every frame (#1215).
	_light.distance_fade_shadow = 20
	_light.distance_fade_length = 9
	add_child(_light)
	_light.position = Vector3(-12, 15, 4.5)
	_light.look_at(to_global(Vector3(-3, 2, 6.6)))
	_shafts.light = _light
	_shafts.length = 16.5
	_shafts.position = Vector3(-3, 2, 6.6)
	_shafts.patches = PackedVector3Array([Vector3(-2, -1.7, 1.4), Vector3(0, 0, 1.6),
			Vector3(1.2, 0.45, 0.7), Vector3(1.92, 0.9, 1.33), Vector3(-2.5, 0.4, 0.62),
			Vector3(-0.6, 0.4, 0.6), Vector3(0.8, -1.2, 0.36)])
	# CanopyShafts builds its strips in world axes. Keep the feet in den space.
	_shafts.basis = global_basis.inverse()
	for i: int in _shafts.patches.size():
		var patch: Vector3 = _shafts.patches[i]
		var at: Vector3 = global_basis * Vector3(patch.x, 0, patch.y)
		_shafts.patches[i] = Vector3(at.x, at.z, patch.z)
	add_child(_shafts)
	_sky.evening.applied.connect(_show_hour)
	_show_hour()


func _show_hour() -> void:
	_bend.light_energy = 2.6 * _sky.lamps
	_bend.visible = _sky.lamps > 0.01
	_paper.emission_energy_multiplier = 0.12 + 2.35 * _sky.lamps
	var day: float = 1.0 - _sky.dark
	var low: float = 1.0 - smoothstep(0.26, 0.77, _sky.towards_light().y)
	_light.light_color = DAY.lerp(HONEY, low).lerp(Color("91aeff"), _sky.dark)
	_light.light_energy = FULL * lerpf(0.215, lerpf(0.43, 1.0, low), day)
	_shafts.energy = lerpf(0.03, 0.092, low)
	for paint: ShaderMaterial in _leaves:
		paint.set_shader_parameter(&"light_through", day * low * 1.35)
		paint.set_shader_parameter(&"shine", day * lerpf(0.04, 0.21, low))
	for paint: ShaderMaterial in _wood:
		paint.set_shader_parameter(&"sunlit", day * lerpf(0.15, 0.39, low))
