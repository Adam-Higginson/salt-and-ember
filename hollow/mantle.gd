extends Node3D
## Attached curls form a continuous silhouette. Detached smoke lingers in world space.

const COIL: Shader = preload("res://hollow/coil.gdshader")
const SMOKE: Shader = preload("res://hollow/smoke.gdshader")
const SURFACE: Shader = preload("res://hollow/surface.gdshader")

var _field: ImageTexture
var _clouds: Array[MeshInstance3D] = []
var _coils: Array[MeshInstance3D] = []
var _materials: Array[ShaderMaterial] = []
var _all: Array[ShaderMaterial] = []


func prepare(wake: CPUParticles3D, burst: CPUParticles3D) -> void:
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.frequency = 0.016
	noise.fractal_octaves = 5
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	var field_image: Image = noise.get_seamless_image(512, 512)
	field_image.generate_mipmaps()
	_field = ImageTexture.create_from_image(field_image)
	for i: int in 4:
		var skin: ShaderMaterial = _material(SURFACE)
		skin.set_shader_parameter("finish", i)
		_materials.append(skin)
	for i: int in 14:
		var cloud: MeshInstance3D = MeshInstance3D.new()
		var mesh: QuadMesh = QuadMesh.new()
		var smoke: ShaderMaterial = _material(SMOKE)
		smoke.set_shader_parameter("phase", i * 0.373)
		smoke.set_shader_parameter("fringe", i >= 10)
		mesh.material = smoke
		cloud.mesh = mesh
		cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(cloud)
		_clouds.append(cloud)
	for i: int in 40:
		var strand: MeshInstance3D = MeshInstance3D.new()
		var ribbon: QuadMesh = QuadMesh.new()
		ribbon.subdivide_depth = 72
		var vapour: ShaderMaterial = _material(COIL)
		var legs: bool = i % 20 < 8
		vapour.set_shader_parameter("veil", i % 4 == 3)
		vapour.set_shader_parameter("phase", i * 2.17)
		vapour.set_shader_parameter("turns", 0.62 if legs else 1.14)
		vapour.set_shader_parameter("radius", 0.098 if legs else 0.136)
		vapour.set_shader_parameter("width", 0.30 if legs else 0.54)
		ribbon.material = vapour
		strand.mesh = ribbon
		strand.extra_cull_margin = 0.6
		strand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(strand)
		_coils.append(strand)
	var trail: QuadMesh = QuadMesh.new()
	var mist: ShaderMaterial = _material(SMOKE)
	mist.set_shader_parameter("drifting", true)
	trail.material = mist
	for emitter: CPUParticles3D in [wake, burst]:
		emitter.mesh = trail
		emitter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _material(source: Shader) -> ShaderMaterial:
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = source
	material.set_shader_parameter("field", _field)
	_all.append(material)
	return material


## Drains its smoke and pales its mask, for a place with no moon.
func drain(amount: float) -> void:
	for skin: ShaderMaterial in _all:
		skin.set_shader_parameter("drained", amount)


## How far the mask has broken, from 0 (whole, but for its old fault) to 1.
func crack(amount: float) -> void:
	_materials[1].set_shader_parameter("crack", clampf(amount, 0.0, 1.0))


## How lately it was cut, from 1 as the cut lands to 0: its breaks flare.
func flinch(amount: float) -> void:
	_materials[1].set_shader_parameter("struck", clampf(amount, 0.0, 1.0))


## How plainly it can be cut now, from 0 to 1: its breaks fill with lamplight. Warm is safe.
func expose(amount: float) -> void:
	_materials[1].set_shader_parameter("open", clampf(amount, 0.0, 1.0))


## How far a blow has gathered, from 0 to 1.
func gather(amount: float) -> void:
	_materials[3].set_shader_parameter("gather", clampf(amount, 0.0, 1.0))


func finish(kind: String) -> ShaderMaterial:
	match kind:
		"Mask":
			return _materials[1]
		"Depth":
			return _materials[2]
		"Phalanx", "Digit", "Palm", "Claw":
			return _materials[3]
		_:
			return _materials[0]


func wrap(head: Vector3, chest: Vector3, hip: Vector3, bend: float, clock: float) -> void:
	for i: int in _clouds.size():
		var cloud: MeshInstance3D = _clouds[i]
		var phase: float = clock * 1.8 + i * 2.4
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var width: float = 0.77 + 0.44 * bend
		var pos: Vector3 = chest
		if i < 4:
			pos = head + Vector3(side * 0.22, 0.12 if i < 2 else -0.21, 0.04)
			width = 0.75 + 0.39 * bend
		elif i < 8:
			pos = chest.lerp(hip, 0.28 if i < 6 else 0.63)
			pos += Vector3(side * (0.06 + 0.13 * bend), 0.08, -0.4)
		elif i < 10:
			pos += Vector3(side * (0.18 + 0.27 * bend), 0.16, 0.26)
		else:
			var drift: float = fmod(clock * 0.41 + i * 0.381, 1.0)
			pos = head + Vector3(side * (0.14 + drift * (0.2 + bend * 0.47)),
					0.05 + drift * (0.58 + bend * 0.16), 0.24)
			width = 0.62 * sin(drift * PI) + 0.001
		pos += Vector3(0.067 * cos(phase), 0.058 * sin(phase), 0)
		cloud.position = pos
		cloud.scale = Vector3(width, width * (1.37 - bend * 0.56), 1.0)
		if i >= 10:
			cloud.scale.y = width * 1.55


## Three curls and a continuous veil per bone. The limb itself hides the back half of each turn.
func coil(side: float, bone: int, start: Vector3, end: Vector3) -> void:
	var first: int = (0 if side < 0.0 else 20) + bone * 4
	var axis: Vector3 = end - start
	var axes: Basis = Basis(Quaternion(Vector3.UP, axis.normalized()))
	var frame: Transform3D = Transform3D(axes.scaled_local(Vector3(1, axis.length() * 1.27, 1)),
			start.lerp(end, 0.5))
	for i: int in range(first, first + 4):
		_coils[i].transform = frame


## Free the smoke from its joints as the creature loses its shape.
func disperse(seconds: float, floor_y: float) -> void:
	for i: int in _materials.size():
		var shell: bool = i == 1 or i == 2
		var amount: float = smoothstep(1.93, 3.18, seconds) if shell else smoothstep(0.26, 1.36, seconds)
		_materials[i].set_shader_parameter("erosion", amount)
		_materials[i].set_shader_parameter("floor_y", floor_y)
	for i: int in _coils.size():
		var curl: MeshInstance3D = _coils[i]
		var rise: float = smoothstep(0.4, 1.72, seconds - 0.05 * (i % 4))
		curl.position += Vector3(0.38 * sin(i), 0.94, 0.22 * cos(i)) * rise
		var ribbon: ShaderMaterial = curl.mesh.surface_get_material(0) as ShaderMaterial
		ribbon.set_shader_parameter("dispersal", rise)
	for i: int in _clouds.size():
		var cloud: MeshInstance3D = _clouds[i]
		var drift: float = smoothstep(0.31, 2.05, seconds - 0.06 * (i % 5))
		cloud.position += Vector3(1.48 * sin(i * 2.4), 0.83 + 0.51 * cos(i), 0.3) * drift
		var mist: ShaderMaterial = cloud.mesh.surface_get_material(0) as ShaderMaterial
		mist.set_shader_parameter("dispersal", drift)
