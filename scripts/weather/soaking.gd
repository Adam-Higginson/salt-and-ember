class_name Soaking
extends Node
## How soaked one character is (#747), 0 dry to 1 drenched: their own
## wetness, not the world's. The world's [code]wetness[/code] says how hard
## it's raining now; this says what the rain has done to them. It builds out
## in the rain, stops under a roof ([ShelterZone]) and dries there slowly,
## fastest by a fire (a node in [constant HEARTHS]), so someone who comes in
## dripping is still wet a while after.
##
## It shows on the character itself: their clothes darken from the shoulders
## down and their hair goes dark and glossy (the [code]surface[/code]
## instance uniform of [code]stylised_character.gdshader[/code]), and their
## hair swings heavy ([member HairSprings.soaked]). It isn't saved: a voyage
## picked up again starts dry.
##
## Water they get into wets them from the feet up instead (#1210): to the
## highest it reached, which drips and then dries. Creatures have one too
## ([method Traces.give]); whatever isn't drawn with the character shader is
## darkened by [code]wet_overlay.gdshader[/code] laid over it.

## Every character's soaking, so a director can drench or dry them all.
const GROUP: StringName = &"soaking"
## Nodes that dry people out near them: a hearth, a stove.
const HEARTHS: StringName = &"hearths"
## How near a hearth counts as by the fire, in metres.
const HEARTH_REACH: float = 3.5
## How often it looks again for the rain, a roof or a fire, in seconds.
const LOOK_SECONDS: float = 0.25
## How high above the character's feet to ask whether they're under a roof.
const HEAD_HEIGHT: float = 1.3
## How much it must change before the character is drawn again.
const SHOW_STEP: float = 0.004
## Shallower than this is only a wet floor, in metres.
const PUDDLE: float = 0.015
## Further off than this nobody sees whether they're wet, in metres.
const NEAR: float = 45.0
const OVERLAY: Shader = preload("res://shaders/wet_overlay.gdshader")

## The character this soaks: their meshes and hair are found under it.
@export var body: Node3D
## Seconds from dry to drenched in the heaviest rain.
@export var soak_seconds: float = 45.0
## Seconds from drenched to dry under a roof.
@export var dry_seconds: float = 240.0
## Seconds from drenched to dry by a fire.
@export var fire_dry_seconds: float = 50.0

## How soaked they are now: 0 dry, 1 drenched.
@export_range(0.0, 1.0) var soaked: float = 0.0:
	set(value):
		soaked = clampf(value, 0.0, 1.0)
		if is_node_ready():
			_show()

## Water still running off them, 0 to 1: beads and rivulets over the clothes and
## face. Only a [Dripping] sets it. It runs dry long before they do.
var streaming: float = 0.0
## Seconds for the last of it to run off.
var stream_seconds: float = 150.0

## How far up them the water came, in metres above their feet, and how wet it has left
## them below that, 1 just out of it to 0 dry.
var waterline: float = 0.0
var dipped: float = 0.0
## How tall they are: water this deep covers all of them.
var tall: float = 1.3
## Seconds for what the water left to dry, away from a fire.
var dip_dry_seconds: float = 150.0

var _until_look: float = 0.0
var _rain: float = 0.0
var _under_roof: bool = false
var _by_fire: bool = false
var _shown: float = -1.0
# Each mesh's own gloss (the [code]surface[/code] uniform's x), kept as it was.
var _gloss: Dictionary[int, float] = {}
var _hair: Array[HairSprings] = []
var _shown_dip: float = 0.0
var _overlays: Dictionary[int, ShaderMaterial] = {}
var _drips: Dripping


func _ready() -> void:
	add_to_group(GROUP)
	if body == null:
		body = get_parent() as Node3D
	_show()


func _process(delta: float) -> void:
	_until_look -= delta
	if _until_look <= 0.0:
		# Not all in the same frame as everyone else's.
		_until_look = LOOK_SECONDS * randf_range(0.8, 1.2)
		_look_around()
	if _is_dry():
		return
	if streaming > 0.0:
		streaming = maxf(0.0, streaming - delta / stream_seconds)
	soaked = next(soaked, delta, _rain, _under_roof, _by_fire)
	_dip(delta)


# Bone dry, drawn so, and nothing falling on them: there's nothing to do till the next look.
func _is_dry() -> bool:
	return soaked <= 0.0 and dipped <= 0.0 and streaming <= 0.0 and _shown == 0.0 \
			and _shown_dip == 0.0 and (_rain <= 0.0 or _under_roof)


## Wets or dries them for [param seconds] they were stopped, when nobody could see them.
func catch_up(seconds: float) -> void:
	_process(seconds)


## How soaked someone [param now] soaked is [param delta] seconds later, out
## in rain [param rain] hard (0 to 1), or [param under_roof], or
## [param by_fire]. Rain soaks them only out in it; out of the rain they dry,
## faster by a fire.
func next(now: float, delta: float, rain: float, under_roof: bool, by_fire: bool) -> float:
	if rain > 0.0 and not under_roof:
		return minf(1.0, now + delta * rain / maxf(soak_seconds, 0.01))
	var seconds: float = fire_dry_seconds if by_fire else dry_seconds
	# Out in a dry night it dries as slowly as under a roof.
	return maxf(0.0, now - delta / maxf(seconds, 0.01))


## They are in water [param deep] metres up from their feet, now.
func wade(deep: float) -> void:
	if deep < PUDDLE:
		return
	# Nearly dry and back in the shallows: the old line goes, or it would all look fresh.
	if deep < waterline and dipped < 0.35:
		waterline = deep
	waterline = minf(maxf(waterline, deep), tall)
	if deep > waterline * 0.6:
		dipped = 1.0
	if deep >= tall * 0.9:
		drench()
	_drip()


## All of them is under, hair and all.
func drench() -> void:
	waterline = tall
	dipped = 1.0
	soaked = 1.0
	_drip()


func _drip() -> void:
	if not is_instance_valid(_drips) and body != null:
		_drips = Dripping.off(body, self)


## How wet the water has left them, [param delta] seconds on from [param now].
func dried(now: float, delta: float, by_fire: bool) -> float:
	var seconds: float = dip_dry_seconds * (fire_dry_seconds / dry_seconds if by_fire else 1.0)
	return maxf(0.0, now - delta / maxf(seconds, 0.01))


func _dip(delta: float) -> void:
	if dipped > 0.0:
		dipped = dried(dipped, delta, _by_fire)
		if dipped <= 0.0:
			waterline = 0.0
	_show()


## Throws away what it knew of the character's meshes, after they're dressed
## again, and shows the wetness on the new ones.
func redress() -> void:
	_gloss.clear()
	_overlays.clear()
	_shown = -1.0
	_show()


func _look_around() -> void:
	var tree: SceneTree = get_tree()
	var weather: Weather = tree.get_first_node_in_group(Weather.GROUP) as Weather
	_rain = weather.intensity if weather != null else 0.0
	if body != null and body.is_visible_in_tree() and _is_near():
		wade(Traces.water_over(body))
	# Dry, on a dry day, a roof or a fire makes no odds.
	if _rain <= 0.0 and _is_dry():
		return
	var head: Vector3 = _where() + Vector3.UP * HEAD_HEIGHT
	_under_roof = ShelterZone.any_covers(tree, head)
	_by_fire = false
	for hearth: Node in tree.get_nodes_in_group(HEARTHS):
		var spot: Node3D = hearth as Node3D
		if spot != null and spot.is_inside_tree() \
				and spot.global_position.distance_to(head) < HEARTH_REACH + HEAD_HEIGHT:
			_by_fire = true
			break


func _is_near() -> bool:
	var camera: Camera3D = get_viewport().get_camera_3d()
	return camera == null or camera.global_position.distance_to(_where()) < NEAR


func _where() -> Vector3:
	if body != null and body.is_inside_tree():
		return body.global_position
	return Vector3.ZERO


# Puts the wetness on the character's meshes and hair.
func _show() -> void:
	# The shader reads the streaming as wetness past drenched.
	var wet: float = soaked + streaming if streaming > 0.0 else soaked
	# Whole centimetres, and how wet after the point.
	var dip: float = ceilf(waterline * 100.0) + dipped * 0.99 if dipped > 0.0 else 0.0
	if body == null or absf(wet - _shown) < SHOW_STEP and absf(dip - _shown_dip) < SHOW_STEP \
			and not (wet == 0.0 and _shown != 0.0) and not (dip == 0.0 and _shown_dip != 0.0):
		return
	_shown = wet
	_shown_dip = dip
	if _gloss.is_empty() and _overlays.is_empty():
		_find_parts()
	_lay_over(wet, dip)
	# By id: a mesh taken off them since would otherwise end the walk there and
	# leave the rest of them dry.
	for id: int in _gloss:
		var mesh: GeometryInstance3D = instance_from_id(id) as GeometryInstance3D
		if mesh != null:
			var was: Vector4 = mesh.get_instance_shader_parameter(&"surface")
			mesh.set_instance_shader_parameter(&"surface", Vector4(_gloss[id], wet, was.z, dip))
	for hair: HairSprings in _hair:
		if is_instance_valid(hair):
			hair.soaked = soaked


# The character's meshes drawn with the character shader, and their hair.
func _find_parts() -> void:
	_hair.clear()
	for found: Node in body.find_children("*", "GeometryInstance3D", true, false):
		var mesh: GeometryInstance3D = found as GeometryInstance3D
		var was: Variant = mesh.get_instance_shader_parameter(&"surface")
		if was is Vector4:
			var surface: Vector4 = was
			_gloss[mesh.get_instance_id()] = surface.x
		if mesh is MeshInstance3D and FootSize.is_flesh(mesh as MeshInstance3D) \
				and not _draws_its_own(mesh as MeshInstance3D):
			var coat: ShaderMaterial = ShaderMaterial.new()
			coat.shader = OVERLAY
			# Under any water in front, and before a glow or a flash on the same body.
			coat.render_priority = -2
			_overlays[mesh.get_instance_id()] = coat
	for found: Node in body.find_children("*", "HairSprings", true, false):
		_hair.append(found as HairSprings)


# Whether the character shader draws any of [param mesh], and so shows the wet itself.
func _draws_its_own(mesh: MeshInstance3D) -> bool:
	if mesh.mesh == null or mesh.get_surface_override_material_count() == 0:
		return true  # Nothing to lay it over.
	var paint: ShaderMaterial = mesh.get_active_material(0) as ShaderMaterial
	return paint != null and paint.shader == CharacterStyle.SHADER


# The wet on everything else: another pass over it, there only while there is any to show.
func _lay_over(wet: float, dip: float) -> void:
	var shows: bool = wet > 0.0 or dip > 0.0
	for id: int in _overlays:
		var mesh: MeshInstance3D = instance_from_id(id) as MeshInstance3D
		if mesh == null:
			continue
		_coat(mesh, _overlays[id], shows)
		if shows:
			_overlays[id].set_shader_parameter(&"wet", Vector3(wet, dip, tall))
			_overlays[id].set_shader_parameter(&"feet", _where().y - mesh.global_position.y)


# A mesh has room for one overlay, so the wet goes on the outside and passes on to whatever
# else is laid over it.
func _coat(mesh: MeshInstance3D, coat: ShaderMaterial, shows: bool) -> void:
	if shows and mesh.material_overlay != coat:
		# Not over an older coat of its own, from before they were dressed again.
		coat.next_pass = laid_over(mesh)
		mesh.material_overlay = coat
	elif not shows and _is_wet(mesh):
		mesh.material_overlay = laid_over(mesh)
		coat.next_pass = null


## Lays [param paint] over [param mesh], wet or dry. Use this, [method take_off] and
## [method laid_over] on anyone in the world instead of setting the overlay yourself.
static func lay_over(mesh: GeometryInstance3D, paint: Material) -> void:
	if _is_wet(mesh):
		mesh.material_overlay.next_pass = paint
	else:
		mesh.material_overlay = paint


## Takes [param paint] off [param mesh] again, if it is still on.
static func take_off(mesh: GeometryInstance3D, paint: Material) -> void:
	if laid_over(mesh) == paint:
		lay_over(mesh, null)


## What is laid over [param mesh], leaving out the wet.
static func laid_over(mesh: GeometryInstance3D) -> Material:
	return mesh.material_overlay.next_pass if _is_wet(mesh) else mesh.material_overlay


static func _is_wet(mesh: GeometryInstance3D) -> bool:
	var coat: ShaderMaterial = mesh.material_overlay as ShaderMaterial
	return coat != null and coat.shader == OVERLAY
