class_name ReefCut
extends Node3D
## The Dark Cut (#1143): a slot off the deep end of the ravine that you choose to swim into. The reef
## goes quiet, then dark, and at the end of it something very big is asleep. Only the first half of the
## plan in docs/reef.md is here: she doesn't wake yet.
##
## tools/terrain/reef/places.json digs it, and tools/reef/compose_reef.py wedges the boulders in it.

## Once, when somebody has come right in to where she is.
signal reached

const WHALE: String = "res://assets/third_party/tripo/starback/Starback_01.glb"
const ASLEEP: String = "res://assets/audio/reef/asleep.ogg"
## The dark comes on along this line, from none at the first end to all of it at the second, and
## reaches this far from it, in metres.
const MOUTH: Vector3 = Vector3(3.0, -18.1, -56.2)
const DARKEST: Vector3 = Vector3(13.0, -22.0, -59.2)
const HALL: Vector2 = Vector2(2.6, 5.2)
## The room: its middle and how far it goes each way, x and z.
const ROOM: Rect2 = Rect2(12.0, -67.5, 24.0, 15.0)
## Above the first of these there is daylight in the room; below the second there's none.
const ROOF: Vector2 = Vector2(-13.0, -19.0)
## The quiet reaches this far out of the mouth: you hear it before you see it.
const HUSH: float = 6.0
## From further off than this there's no telling it is there, in metres.
const SEEN_FROM: float = 60.0
## Where she lies, along the far wall with her head by the lantern.
const BED: Vector3 = Vector3(24.4, -24.6, -63.6)
const HEADING: float = -PI / 2.0
## One breath of hers, in and out, in seconds. The sound is this long too.
const BREATH: float = 11.0
const COAT: Shader = preload("res://shaders/reef/reef_sleeper.gdshader")
## Her gold specks, breathed out and breathed in. Under about 1.2 the dark takes them.
const SPECKS: Vector2 = Vector2(1.5, 2.9)

@export var swimmer: ReefSwimmer
@export var optics: ReefOptics
## The one that goes by at sea, who can't be in two places.
@export var passing: Starback

## How dark it is where the swimmer is, 0 to 1.
var dark: float = 0.0
## How far the reef's own noise has gone, 0 to 1.
var hush: float = 0.0
## Whether anybody has been in to her yet.
var found: bool = false

var _coat: ShaderMaterial
var _breathing: AudioStreamPlayer3D
var _time: float = 0.0


func _ready() -> void:
	_lay_her_down()
	_breathing = AudioStreamPlayer3D.new()
	var breath: AudioStreamOggVorbis = (load(ASLEEP) as AudioStreamOggVorbis).duplicate() \
			as AudioStreamOggVorbis
	breath.loop = true
	_breathing.stream = breath
	_breathing.position = BED + Vector3(-6.0, 0.0, 0.0)
	_breathing.unit_size = 7.0
	_breathing.max_distance = 34.0
	_breathing.max_db = 0.0
	_breathing.volume_db = -4.0
	_breathing.attenuation_filter_cutoff_hz = 20500.0
	add_child(_breathing)


func _process(delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var away: float = camera.global_position.distance_to(DARKEST)
	optics.set_cut(1.0 - smoothstep(SEEN_FROM * 0.8, SEEN_FROM, away))
	var here: Vector3 = swimmer.middle() if swimmer.is_swimming() else Vector3.UP * 100.0
	dark = dark_at(here)
	hush = maxf(dark, 1.0 - smoothstep(1.0, HUSH, here.distance_to(MOUTH)))
	if not found and dark > 0.95 and ROOM.has_point(Vector2(here.x, here.z)):
		found = true
		reached.emit()
	var close: bool = hush > 0.0
	if _breathing.playing != close:
		_breathing.playing = close
		_time = 0.0
	if close:
		# The specks keep time with what is heard.
		_time = _breathing.get_playback_position()
	if _coat != null:
		_coat.set_shader_parameter(&"shine", lerpf(SPECKS.x, SPECKS.y, breath_at(_time)))
	# Without her model she never goes by, and mustn't be set going.
	if passing != null and ResourceLoader.exists(WHALE):
		# A passage already begun is let finish: she is out of sight of anybody in here.
		passing.set_physics_process(away > SEEN_FROM or passing.get_child_count() > _routes())


## How dark the water is at [param spot], 0 to 1. The lens has the same sum (shut_in, in
## reef_optics.gdshaderinc): change both together.
static func dark_at(spot: Vector3) -> float:
	var way: Vector3 = DARKEST - MOUTH
	var along: float = clampf((spot - MOUTH).dot(way) / way.length_squared(), 0.0, 1.0)
	var hall: float = (1.0 - smoothstep(HALL.x, HALL.y, spot.distance_to(MOUTH + way * along))) \
			* smoothstep(0.0, 0.8, along)
	var out: Vector2 = (Vector2(spot.x, spot.z) - ROOM.get_center()).abs() - ROOM.size * 0.5
	var room: float = (1.0 - smoothstep(0.0, 1.5, out.max(Vector2.ZERO).length())) \
			* (1.0 - smoothstep(ROOF.y, ROOF.x, spot.y))
	return maxf(hall, room)


## How full of breath she is, [param seconds] into one: slowly in, held, slowly out, and a rest.
static func breath_at(seconds: float) -> float:
	var share: float = fposmod(seconds, BREATH) / BREATH
	return smoothstep(0.0, 0.36, share) * (1.0 - smoothstep(0.46, 0.88, share))


func _routes() -> int:
	return passing.find_children("*", "Marker3D", false, false).size()


# Still, for now: her resting shape, with her far fin against the wall. Her model isn't on every machine.
func _lay_her_down() -> void:
	if not ResourceLoader.exists(WHALE):
		return
	var body: Node3D = (load(WHALE) as PackedScene).instantiate() as Node3D
	body.name = "Sleeper"
	var player: AnimationPlayer = body.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if player != null:
		player.active = false
	add_child(body)
	body.position = BED
	body.rotation.y = HEADING
	for node: Node in body.find_children("*", "MeshInstance3D", true, false):
		var drawn: MeshInstance3D = node as MeshInstance3D
		var own: StandardMaterial3D = drawn.get_active_material(0) as StandardMaterial3D
		if own == null:
			continue
		_coat = ShaderMaterial.new()
		_coat.shader = COAT
		_coat.set_shader_parameter(&"skin", own.albedo_texture)
		_coat.set_shader_parameter(&"embers", own.emission_texture)
		drawn.material_override = _coat
	var solid: StaticBody3D = StaticBody3D.new()
	var bulk: CollisionShape3D = CollisionShape3D.new()
	var shape: CapsuleShape3D = CapsuleShape3D.new()
	shape.radius = 2.2
	shape.height = 19.0
	bulk.shape = shape
	bulk.rotation.x = PI / 2.0
	solid.add_child(bulk)
	body.add_child(solid)
