extends MeshInstance3D
## Sample the moving lip at fixed intervals. Each ring keeps its release
## velocity and falls independently, so stopping the pour leaves a falling tail.
const STEP: float = 1.0 / 90.0
const LIFE: float = .46
const SIDES: int = 14
const GRAVITY: float = 9.81
const LAYER: int = 1 << (PortalWindow.HOUSE_LAYER - 1)
var sheet: ImmediateMesh = ImmediateMesh.new()
var water: ShaderMaterial = ShaderMaterial.new()
var rings: Array[Vector4] = []
var accumulator: float = 0.
var clock: float = 0.
var last_lip: Vector3
var last_rate: float = 0.
var drips: MultiMeshInstance3D
var beads: Array[Vector3] = []
var velocities: Array[Vector3] = []
var delay: float = 0.
var tail: float = 0.
## The bucket's own numbers. A small pan over a mug is finer and falls straighter
## (#834): how wide it leaves the lip, how flat, how far it is thrown, how much it
## wanders, how big its drops are and how far down they last.
var girth: float = .073
var flatness: float = .31
var throw: float = .5
var wander: float = .041
var bead: float = .011
var ends_at: float = -.85
## Where the stream itself stops, for something poured into a dish. Nowhere, unless told.
var cut_at: float = -INF
## How flat it is as it leaves, when it has just come over a round rim. Below
## nothing, as flat as the rest.
var leaves_at: float = -1.


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	mesh = sheet
	water.shader = preload("res://scripts/cleaning/pour.gdshader")
	material_override = water
	layers = LAYER
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	drips = MultiMeshInstance3D.new()
	drips.layers = LAYER
	drips.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	drips.material_override = water.duplicate() as ShaderMaterial
	(drips.material_override as ShaderMaterial).set_shader_parameter("drop", true)
	var sphere: SphereMesh = SphereMesh.new()
	sphere.rings = 5
	sphere.radial_segments = 8
	drips.multimesh = MultiMesh.new()
	drips.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	drips.multimesh.mesh = sphere
	drips.multimesh.instance_count = 40
	drips.multimesh.visible_instance_count = 0
	add_child(drips)


## Pours something that isn't water, in [param colour].
func be(colour: Color) -> void:
	for coat: ShaderMaterial in [water, drips.material_override as ShaderMaterial]:
		coat.set_shader_parameter("thick", colour)


func clear() -> void:
	sheet.clear_surfaces()
	rings.clear()
	beads.clear()
	velocities.clear()
	drips.multimesh.visible_instance_count = 0
	tail = 0.
	last_rate = 0.


func advance(lip: Vector3, rate: float, dirt: float, delta: float) -> void:
	if rate <= 0. and last_rate <= 0. and rings.is_empty() and beads.is_empty() and tail <= 0.:
		last_lip = lip
		return
	clock += delta
	accumulator += delta
	water.set_shader_parameter("dirt", sqrt(dirt))
	(drips.material_override as ShaderMaterial).set_shader_parameter("dirt", sqrt(dirt))
	while accumulator >= STEP:
		accumulator -= STEP
		var f: float = 1. - accumulator / maxf(delta, .00001)
		var point: Vector3 = last_lip.lerp(lip, f)
		rings.push_front(Vector4(point.x, point.y, point.z, lerpf(last_rate, rate, f)))
		if rings.size() > int(LIFE / STEP):
			rings.pop_back()
	sheet.clear_surfaces()
	var previous: PackedVector3Array = PackedVector3Array()
	var prior_age: float = 0.
	var started: bool = false
	for i: int in rings.size()+1:
		var sample_point: Vector4 = Vector4(lip.x,lip.y,lip.z,rate) if i == 0 else rings[i-1]
		var age: float = 0. if i == 0 else accumulator + STEP*(i-1)
		if sample_point.w < .003:
			previous = PackedVector3Array()
			continue
		var current: PackedVector3Array = _ring(sample_point, age)
		if current[0].y < cut_at:
			break
		if not previous.is_empty():
			if not started:
				sheet.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
				started = true
			for j: int in SIDES:
				var u: float = float(j) / SIDES
				var v: float = float(j+1) / SIDES
				_vertex(previous[j],u,prior_age)
				_vertex(current[j],u,age)
				_vertex(current[j+1],v,age)
				_vertex(previous[j],u,prior_age)
				_vertex(current[j+1],v,age)
				_vertex(previous[j+1],v,prior_age)
		previous = current
		prior_age = age
	if started:
		sheet.surface_end()
	if last_rate > 0. and rate <= 0.:
		tail = .46
	_update_drops(lip, rate, delta)
	last_lip = lip
	last_rate = rate
	if tail <= 0. and rate == 0. and beads.is_empty():
		rings.clear()


func _vertex(point: Vector3, u: float, age: float) -> void:
	sheet.surface_set_uv(Vector2(u,age*4.))
	sheet.surface_add_vertex(point)


func _ring(source: Vector4, age: float) -> PackedVector3Array:
	var points: PackedVector3Array = PackedVector3Array()
	var rate: float = source.w
	var speed: float = .15 + .4*rate
	var centre: Vector3 = Vector3(source.x,source.y,source.z)
	centre += Vector3(0., -speed*age - GRAVITY*age*age*.5, throw*age)
	var phase: float = (clock-age)*19.
	var radius: float = girth*sqrt(rate*speed/(speed+GRAVITY*age))
	centre.x += sin(phase)*age*wander
	radius *= 1. + .075*sin(phase*2.) + .08*cos(phase*1.27) + .19*exp(-age*24.)
	var flat: float = flatness if leaves_at < 0. else lerpf(flatness, leaves_at, exp(-age*22.))
	points.resize(SIDES + 1)
	for j: int in SIDES + 1:
		var u: float = float(j)/SIDES
		var a: float = u*TAU
		var p: Vector3 = centre + Vector3(cos(a)*radius, 0., sin(a)*radius*flat)
		p.y -= .15 * radius * cos(a)*cos(a) * exp(-age*14.)
		points[j] = p
	return points


func _update_drops(lip: Vector3, rate: float, delta: float) -> void:
	delay -= delta
	tail -= delta
	if delay <= 0. and (rate > .04 or tail > 0.) and beads.size() < 40:
		delay = .035 if rate > .04 else .15
		var side: float = sin(clock*98.)
		beads.append(lip + Vector3.RIGHT*side*rate*girth*.89)
		velocities.append(Vector3(side*rate*girth*5.07,-.1-rate*.46,throw*.94))
	for i: int in range(beads.size()-1,-1,-1):
		velocities[i].y -= GRAVITY*delta
		beads[i] += velocities[i]*delta
		if beads[i].y < ends_at:
			beads.remove_at(i)
			velocities.remove_at(i)
	for i: int in beads.size():
		var size: Vector3 = Vector3(bead, bead*1.27-bead*.82*velocities[i].y, bead)
		drips.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(size),beads[i]))
	drips.multimesh.visible_instance_count = beads.size()
