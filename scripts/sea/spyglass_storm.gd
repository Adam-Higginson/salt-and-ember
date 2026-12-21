extends Node3D
## The storm belongs to the magnified fleet. Its light never changes island weather.

const BANK: Shader = preload("res://shaders/spyglass_storm.gdshader")
const MIST: Shader = preload("res://shaders/lantern_mist.gdshader")
const RIGHT: Vector3 = Vector3(-0.84, 0, 0.54)
const AWAY: Vector3 = Vector3(0.54, 0, 0.84)
const BOW_DISTANCE: float = 0.82

var seconds: float = 0.0
var flash: float = 0.0
var _sky: ShaderMaterial
var _next: float = 3.2
var _age: float = 10.0
var _strike: int = -1


func _process(delta: float) -> void:
	seconds += delta
	_age += delta
	if seconds >= _next:
		_strike += 1
		_age = seconds - _next
		_next += 7.4 - 1.4 * cos(2.2 * _strike)
	# A short rise and a longer afterglow, confined to the bank and its reflection.
	flash = smoothstep(0.0, 0.13, _age) * exp(-3.6 * maxf(0.0, _age - 0.13))
	_sky.set_shader_parameter("seconds", seconds)
	_sky.set_shader_parameter("flash", flash)
	_sky.set_shader_parameter("strike", float(_strike))


func build(length_m: float) -> void:
	# Behind the last escort, with enough sky above to centre the mast.
	_sky = _sheet(BANK, Vector2(2.6, 2.7), 3, 4.0 * length_m,
			(AWAY * 8.1 - RIGHT * 0.086) * length_m)


## Each ship parts its own layer of low fog, just ahead of the bowsprit.
func mist(at: Vector3, length_m: float, phase: float) -> ShaderMaterial:
	var veil: ShaderMaterial = _sheet(MIST, Vector2(3.0, 0.74), 4, length_m,
			at - AWAY * BOW_DISTANCE * length_m)
	veil.set_shader_parameter("offset", phase * 2.15)
	return veil


func _sheet(shader: Shader, size: Vector2, priority: int, unit: float,
		origin: Vector3) -> ShaderMaterial:
	var paint: ShaderMaterial = ShaderMaterial.new()
	paint.shader = shader
	paint.render_priority = priority
	var plane: QuadMesh = QuadMesh.new()
	plane.size = size
	var sheet: MeshInstance3D = MeshInstance3D.new()
	sheet.mesh = plane
	sheet.material_override = paint
	var axes: Basis = Basis(RIGHT, Vector3.UP, -AWAY).orthonormalized()
	sheet.transform = Transform3D(axes.scaled(Vector3.ONE * unit), origin)
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sheet)
	return paint
