class_name ReefOptics
extends Node
## Keeps the reef's three pictures of the water (#1143) telling the same story: the sea from
## above, its underside, and the sheet over the lens. It hands them the waves, the light of
## the hour and what stands in the sun's way, every frame, and draws nothing it doesn't need:
## on land with the camera high, only the sea is there.

## Drawn only from further off than anybody can be, in metres.
const NEVER_SEEN: float = 100000.0
const DEEP: float = 2.6
const LENS: Shader = preload("res://shaders/reef/reef_lens.gdshader")
const UNDER: Shader = preload("res://shaders/reef/reef_under.gdshader")
const NET: Texture2D = preload("res://assets/placeholder/reef/caustics.png")
## Drawn before every other see-through thing: those shade themselves.
const FIRST: int = -100
const RINGS: int = 12
## The camera this near the water (metres above it) needs the lens and the underside.
const NEAR: float = 1.6
const RING_SECONDS: float = 3.2
## The underside's name for each colour of the sky, and the sky's own.
const SKY_SHARES: Dictionary[StringName, StringName] = {
	&"sky_top": &"zenith_color", &"sky_high": &"high_color",
	&"sky_mid": &"mid_color", &"sky_low": &"horizon_color",
}

@export var sea: ReefSea
@export var world: WorldEnvironment
@export var swimmer: ReefSwimmer
@export var look: ReefLook:
	set(value):
		look = value
		_dirty = true

## Far see-through things (the sea past the reef, the horizon's fog) the lens can't put water in
## front of. Well under, there's nothing to be seen of them.
## How far under the eye is, in metres, when what stands above the sea stops being drawn: it would
## show through the surface, which is only a window straight up.
const UNDER_IT: float = 0.0

var hide_when_under: Array[Node] = []
# By instance id: something here may be freed while it is held.
## Places whose every part is hidden from under the water. They are looked through each time the
## eye goes under, as some (the stream) make their parts late, or again.
var places_unseen: Array[Node] = []
var _unseen: Dictionary[int, float] = {}
var _were_under: bool = false

## How open the eyes are to the dim: eases as you go down, as real ones do.
var eyes: float = 1.0
## The camera's own depth, in metres: above zero is under water.
## What stands up on the hill, not drawn from [constant DEEP] metres down: the water hides it.
var hide_when_deep: Array[Node3D] = []
var camera_depth: float = -10.0

var _lens: ShaderMaterial = ShaderMaterial.new()
var _under: ShaderMaterial = ShaderMaterial.new()
var _top: ShaderMaterial
var _sun_path: float = 0.0
var _glitter: float = 0.0
var _foam_sun: float = 0.0
var _foam: Color = Color.WHITE
var _streaks: float = 0.0
var _sheet: MeshInstance3D
var _rings: PackedVector4Array = []
var _next_ring: int = 0
## How much of the haze is left in the deep.
var clear_deep: float = 0.42
# Each of the reef's own splash paints, and the island's that it was copied from.
var _splash_paints: Dictionary[ShaderMaterial, ShaderMaterial] = {}
var _dirty: bool = true
var _sky_sun: DirectionalLight3D
var _mist: float = 0.0


func _ready() -> void:
	# After the sea has moved on.
	process_priority = 50
	_rings.resize(RINGS)
	_top = sea.material_override as ShaderMaterial
	_sun_path = str(_top.get_shader_parameter(&"sun_path")).to_float()
	_streaks = str(_top.get_shader_parameter(&"lamp_streaks")).to_float()
	_glitter = str(_top.get_shader_parameter(&"glitter")).to_float()
	_foam_sun = str(_top.get_shader_parameter(&"edge_foam_sun")).to_float()
	var foam: Variant = _top.get_shader_parameter(&"foam_color")
	if foam is Color:
		_foam = foam
	_lens.shader = LENS
	_lens.render_priority = FIRST
	_under.shader = UNDER
	_under.render_priority = 1
	for part: StringName in [&"detail_a", &"detail_b"]:
		_under.set_shader_parameter(part, _top.get_shader_parameter(part))
	for paint: ShaderMaterial in _all():
		paint.set_shader_parameter(&"caustic_net", NET)
	_lens.set_shader_parameter(&"cut_mouth", ReefCut.MOUTH)
	_lens.set_shader_parameter(&"cut_darkest", ReefCut.DARKEST)
	_lens.set_shader_parameter(&"cut_hall", ReefCut.HALL)
	var room: Vector2 = ReefCut.ROOM.get_center()
	_lens.set_shader_parameter(&"cut_room", Vector4(room.x, room.y, ReefCut.ROOM.size.x * 0.5,
			ReefCut.ROOM.size.y * 0.5))
	_lens.set_shader_parameter(&"cut_roof", ReefCut.ROOF)
	_sheet = MeshInstance3D.new()
	_sheet.name = "Lens"
	var quad: QuadMesh = QuadMesh.new()
	_sheet.mesh = quad
	_sheet.material_override = _lens
	_sheet.extra_cull_margin = 50.0
	_sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sheet.visible = false
	_sheet.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_sheet)
	_sky_sun = get_node_or_null(^"../SkySun") as DirectionalLight3D


func _process(delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null or look == null:
		return
	var eye: Vector3 = camera.global_position
	var level: float = swimmer.water_at(eye) if swimmer else FloatOnSea.surface_height(sea, eye)
	camera_depth = level - eye.y
	var near: bool = camera_depth > -NEAR
	_sheet.visible = near
	# Always just in front of whoever is looking, or it would be left out of the picture.
	_sheet.global_position = eye - camera.global_basis.z * 2.0
	for far: Node in hide_when_under:
		(far as Node3D).visible = camera_depth < UNDER_IT
	_hide_from_under(camera_depth >= UNDER_IT)
	# One thing a frame, so that going down or coming up never drops one.
	for high: Node3D in hide_when_deep:
		var shows: bool = camera_depth < (DEEP - 0.8 if not high.visible else DEEP)
		if high.visible != shows:
			high.visible = shows
			break
	var wanted: ShaderMaterial = _under if near else null
	if _top.next_pass != wanted:
		_top.next_pass = wanted
	var deep: float = maxf(camera_depth, 0.0)
	var goal: float = 1.0 + look.eyes_open * (1.0 - exp(-deep * 0.075))
	# Out of the dark into the sun is quick and dazzling; getting used to the dim is slow.
	eyes = lerpf(eyes, goal, 1.0 - exp(-(0.9 if goal > eyes else 3.5) * delta))
	_age_rings(delta)
	if _dirty:
		_dirty = false
		_apply_look()
	var paints: Array[ShaderMaterial] = [_top]
	if near:
		paints = _all()
		sea.apply_waves_to(_lens)
		sea.apply_waves_to(_under)
		# Down past the lip nothing stirs the water, and you can see a long way into the dark.
		var clear: float = lerpf(1.0, clear_deep, smoothstep(9.0, 24.0, camera_depth))
		_lens.set_shader_parameter(&"murk", look.murk * clear)
		_lens.set_shader_parameter(&"eye_below", camera_depth)
		_under.set_shader_parameter(&"eye_below", camera_depth)
		_lens.set_shader_parameter(&"swimmer_at", swimmer.player.get_global_transform_interpolated()
				* (Vector3.UP * ReefSwimmer.MIDDLE) if swimmer != null else Vector3.UP * 1000.0)
		_lens.set_shader_parameter(&"need", swimmer.need() if swimmer != null else 0.0)
	# Far off, the sea curves down out of sight, and from below you would see its top.
	_top.set_shader_parameter(&"eye_under", 1.0 if camera_depth > 0.08 else 0.0)
	for paint: ShaderMaterial in paints:
		paint.set_shader_parameter(&"swim_rings", _rings)
		paint.set_shader_parameter(&"eye_opens", eyes)
	_match_the_mist()


## A ring spreading on the water from [param at]: a stroke, a splash, a fish.
func ring(at: Vector3, strength: float) -> void:
	_rings[_next_ring] = Vector4(at.x, at.z, 0.0, strength)
	_next_ring = (_next_ring + 1) % RINGS


## The picture of what stands over the bed, for shade: heights in metres, covering
## [param area] (its corner and its size, x and z).
func set_roof(picture: Texture2D, area: Vector4) -> void:
	for paint: ShaderMaterial in _all():
		paint.set_shader_parameter(&"roof_map", picture)
		paint.set_shader_parameter(&"roof_area", area)
		paint.set_shader_parameter(&"roof_known", 1.0)


## A lantern close under the surface, seen from the air as a warm patch in the sea.
func set_glow_below(at: Vector3, power: float) -> void:
	_top.set_shader_parameter(&"glow_below", Vector4(at.x, at.y, at.z, power))


## The end of the island's sea, seen from under it: the dark lies [param way] (x and z), as deep as
## [param much], 0 to 1.
func set_edge(way: Vector2, much: float) -> void:
	for paint: ShaderMaterial in [_lens, _under]:
		paint.set_shader_parameter(&"edge_dark", Vector3(way.x, way.y, much))


## How much there is to be seen of [ReefCut], 0 to 1: beyond its reach it costs nothing.
func set_cut(shows: float) -> void:
	_lens.set_shader_parameter(&"cut_shows", shows)


## A light under the water, such as a lantern: where, what colour and how strong.
func set_lamp(at: Vector3, colour: Color, power: float) -> void:
	_lens.set_shader_parameter(&"lamp_spot", at)
	_lens.set_shader_parameter(&"lamp_colour", colour)
	_lens.set_shader_parameter(&"lamp_power", power)


## Puts the look's numbers on again, after one was changed by hand.
func refresh() -> void:
	_dirty = true


## Something drawn over the water's sheet, which would show through it from below. It is left
## out by how far off it is drawn from and not by hiding it, so whoever else shows and hides it
## still can. (Not by its layers: the engine then loses track of which lights reach it.)
func unseen_from_under(drawn: GeometryInstance3D) -> void:
	_unseen[drawn.get_instance_id()] = drawn.visibility_range_begin


func _hide_from_under(under: bool) -> void:
	if under == _were_under:
		return
	_were_under = under
	if under:
		for place: Node in places_unseen:
			var parts: Array[Node] = place.find_children("*", "GeometryInstance3D", true, false)
			parts.append(place)
			for part: Node in parts:
				if part is GeometryInstance3D and not _unseen.has(part.get_instance_id()):
					unseen_from_under(part as GeometryInstance3D)
	for id: int in _unseen:
		var drawn: GeometryInstance3D = instance_from_id(id) as GeometryInstance3D
		if drawn != null:
			drawn.visibility_range_begin = NEVER_SEEN if under else _unseen[id]


## The direction to the sun as it is under water: light bends towards straight down.
static func bent(towards_sun: Vector3) -> Vector3:
	var flat: Vector3 = towards_sun.slide(Vector3.UP).limit_length(1.0) / 1.333
	return Vector3(flat.x, sqrt(maxf(1.0 - flat.length_squared(), 0.05)), flat.z).normalized()


## The paint of the splashes, made this place's own so the hour can colour it.
func take_splashes(from: Node) -> void:
	for node: Node in from.find_children("*", "MultiMeshInstance3D", true, false):
		var drawn: MultiMeshInstance3D = node as MultiMeshInstance3D
		var paint: ShaderMaterial = drawn.material_override as ShaderMaterial
		if paint == null:
			continue
		var own: ShaderMaterial = paint.duplicate() as ShaderMaterial
		drawn.material_override = own
		_splash_paints[own] = paint
		# Somebody going in throws lace, not the heavy sheets a storm wave does.
		if paint.get_shader_parameter(&"erode_noise") != null:
			own.set_shader_parameter(&"erode_scale", 2.6)
			own.set_shader_parameter(&"top_first", 1.0)
	_dirty = true


func _colour_splashes() -> void:
	var bright: float = clampf(look.daylight * 0.75, 0.22, 1.0)
	var pale: Color = look.sky_glow.lerp(Color.WHITE, 0.62) * bright
	var colours: Dictionary[StringName, Color] = {
		&"lit_color": pale,
		&"cool_color": pale,
		&"shade_color": look.sky_glow.lerp(look.water_glow, 0.45) * bright * 0.8,
		&"warm_color": look.sunlight.lerp(Color.WHITE, 0.4) * bright,
	}
	for paint: ShaderMaterial in _splash_paints:
		var before: ShaderMaterial = _splash_paints[paint]
		for which: StringName in colours:
			var colour: Color = colours[which]
			colour.a = 1.0
			paint.set_shader_parameter(which, colour if look.spray_own_colours
					else before.get_shader_parameter(which))
		paint.set_shader_parameter(&"sun_direction", look.sun_towards if look.spray_own_colours
				else before.get_shader_parameter(&"sun_direction"))


func _all() -> Array[ShaderMaterial]:
	return [_top, _lens, _under]


func _age_rings(delta: float) -> void:
	for i: int in RINGS:
		if _rings[i].w > 0.0:
			_rings[i].z += delta
			if _rings[i].z > RING_SECONDS:
				_rings[i] = Vector4.ZERO


func _apply_look() -> void:
	_colour_splashes()
	var sun: Vector3 = look.sun_towards.normalized()
	for paint: ShaderMaterial in _all():
		paint.set_shader_parameter(&"soak", look.soak)
		paint.set_shader_parameter(&"murk", look.murk)
		paint.set_shader_parameter(&"water_glow", look.water_glow)
		paint.set_shader_parameter(&"daylight", look.daylight)
		paint.set_shader_parameter(&"sunlight", look.sunlight)
		paint.set_shader_parameter(&"sun_under", bent(sun))
		paint.set_shader_parameter(&"caustic_strength", look.caustics)
		paint.set_shader_parameter(&"bed_light", look.bed_light)
		paint.set_shader_parameter(&"lit_from", look.lit_from)
		paint.set_shader_parameter(&"from_air", look.from_air)
		paint.set_shader_parameter(&"shade_steps", float(look.shade_steps))
	_lens.set_shader_parameter(&"shaft_strength", look.shafts)
	_lens.set_shader_parameter(&"shaft_steps", float(look.shaft_steps))
	_under.set_shader_parameter(&"sky_glow", look.sky_glow)
	_under.set_shader_parameter(&"sun_above", sun)
	_top.set_shader_parameter(&"reef_shows", look.reef_shows)
	# Only a low sun lays a path across the sea. A high one just winks here and there.
	var low: float = 1.0 - smoothstep(0.4, 0.75, look.sun_towards.normalized().y)
	_top.set_shader_parameter(&"sun_path", _sun_path * low * look.glitter)
	_top.set_shader_parameter(&"glitter", _glitter * lerpf(0.35, 1.0, low) * look.glitter)
	# The foam was painted for a low sun: under a high one it burns out to plain white.
	_top.set_shader_parameter(&"edge_foam_sun", _foam_sun * low)
	var dim: float = lerpf(0.42, 1.0, low)
	_top.set_shader_parameter(&"foam_color", Color(_foam.r * dim, _foam.g * dim, _foam.b * dim))
	# By day the lamps are lit and nobody would know it from the water.
	_top.set_shader_parameter(&"lamp_streaks",
			_streaks * look.lamp_streaks)
	var sky: ShaderMaterial = world.environment.sky.sky_material as ShaderMaterial
	for ours: StringName in SKY_SHARES:
		_under.set_shader_parameter(ours, sky.get_shader_parameter(SKY_SHARES[ours]))


# The island's air has a mist that thickens below head height. Under water it would paint
# everything one colour at any distance, so the reef's sky has none, and the sea has it
# painted on instead: what you see from the land stays as it was.
func _match_the_mist() -> void:
	var air: Environment = world.environment
	if air.fog_height_density > 0.0:
		_mist = air.fog_height_density * air.fog_height
		air.fog_height_density = 0.0
	var colour: Color = air.fog_light_color * air.fog_light_energy
	colour.a = 1.0 - exp(-_mist) if air.fog_enabled else 0.0
	_top.set_shader_parameter(&"sea_mist", colour)
