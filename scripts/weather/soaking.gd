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

var _until_look: float = 0.0
var _rain: float = 0.0
var _under_roof: bool = false
var _by_fire: bool = false
var _shown: float = -1.0
# Each mesh's own gloss (the [code]surface[/code] uniform's x), kept as it was.
var _gloss: Dictionary[int, float] = {}
var _hair: Array[HairSprings] = []


func _ready() -> void:
	add_to_group(GROUP)
	if body == null:
		body = get_parent() as Node3D
	_show()


func _process(delta: float) -> void:
	_until_look -= delta
	if _until_look <= 0.0:
		_until_look = LOOK_SECONDS
		_look_around()
	if streaming > 0.0:
		streaming = maxf(0.0, streaming - delta / stream_seconds)
	soaked = next(soaked, delta, _rain, _under_roof, _by_fire)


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


## Throws away what it knew of the character's meshes, after they're dressed
## again, and shows the wetness on the new ones.
func redress() -> void:
	_gloss.clear()
	_shown = -1.0
	_show()


func _look_around() -> void:
	var tree: SceneTree = get_tree()
	var weather: Weather = tree.get_first_node_in_group(Weather.GROUP) as Weather
	_rain = weather.intensity if weather != null else 0.0
	var head: Vector3 = _where() + Vector3.UP * HEAD_HEIGHT
	_under_roof = ShelterZone.any_covers(tree, head)
	_by_fire = false
	for hearth: Node in tree.get_nodes_in_group(HEARTHS):
		var spot: Node3D = hearth as Node3D
		if spot != null and spot.is_inside_tree() \
				and spot.global_position.distance_to(head) < HEARTH_REACH + HEAD_HEIGHT:
			_by_fire = true
			break


func _where() -> Vector3:
	if body != null and body.is_inside_tree():
		return body.global_position
	return Vector3.ZERO


# Puts the wetness on the character's meshes and hair.
func _show() -> void:
	# The shader reads the streaming as wetness past drenched.
	var wet: float = soaked + streaming if streaming > 0.0 else soaked
	if body == null or absf(wet - _shown) < SHOW_STEP and not (wet == 0.0 and _shown != 0.0):
		return
	_shown = wet
	if _gloss.is_empty():
		_find_parts()
	# By id: a mesh taken off them since would otherwise end the walk there and
	# leave the rest of them dry.
	for id: int in _gloss:
		var mesh: GeometryInstance3D = instance_from_id(id) as GeometryInstance3D
		if mesh != null:
			var was: Vector3 = mesh.get_instance_shader_parameter(&"surface")
			mesh.set_instance_shader_parameter(&"surface", Vector3(_gloss[id], wet, was.z))
	for hair: HairSprings in _hair:
		if is_instance_valid(hair):
			hair.soaked = soaked


# The character's meshes drawn with the character shader, and their hair.
func _find_parts() -> void:
	_hair.clear()
	for found: Node in body.find_children("*", "GeometryInstance3D", true, false):
		var mesh: GeometryInstance3D = found as GeometryInstance3D
		var was: Variant = mesh.get_instance_shader_parameter(&"surface")
		if was is Vector3:
			var surface: Vector3 = was
			_gloss[mesh.get_instance_id()] = surface.x
	for found: Node in body.find_children("*", "HairSprings", true, false):
		_hair.append(found as HairSprings)
