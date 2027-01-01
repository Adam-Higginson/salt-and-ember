class_name BayCreature
extends Node3D
## One of the woodland bay's wild creatures (#1154): its model and clips (made by
## tools/props/bay_creatures), its voice, and how near it lets you come. What it does about
## you is up to each kind. They are only company: nothing about them is saved.

const ART: String = "res://assets/placeholder/bay_life/%s.glb"
## Clips that go round and round.
const ROUND: Array[StringName] = [
	&"sit", &"nibble", &"graze", &"alert", &"run", &"hop", &"perch", &"fly", &"walk", &"idle",
	&"rest"]
## Beyond this many metres from the player, or out of sight, it holds still, to save work.
const ASLEEP: float = 62.0
## The frogs' croak carries this far, so nobody nearer rests, seen or not.
const HEARD: float = 26.0
## How much room one takes up, in metres, for asking whether it can be seen.
const ROOM: float = 1.0
## Takes the glare off them in the low sun.
const SHADED: Color = Color(0.8, 0.76, 0.72)
const RUNNING: float = 5.0

## How near a player at a run can come before it minds, in metres.
var nerve: float = 5.0

## What its feet leave, by kind: the shape, its stride and how tall it
## is, all in metres at life size (#1210). One that isn't here leaves [constant TREAD].
const TREADS: Dictionary[String, Array] = {
	"rabbit": [GroundPrints.Shape.BOUNDS, 0.8, 0.25],
	"squirrel": [GroundPrints.Shape.BOUNDS, 0.6, 0.18],
	"frog": [GroundPrints.Shape.WEB, 0.3, 0.08],
	"kingfisher": [GroundPrints.Shape.WEB, 0.08, 0.15],
	"crab": [GroundPrints.Shape.PRICKS, 0.05, 0.12],
}
const TREAD: Array = [GroundPrints.Shape.PAW, 0.2, 0.3]

## Whether it ever sets foot on the ground. Only what lives in the air says no.
var walks: bool = true

var _clips: AnimationPlayer
var _voice: OptionalSound3D
var _random: RandomNumberGenerator = RandomNumberGenerator.new()
var _asleep: bool = false


## Whether it takes fright: a walk can come nearer than a run, and standing still nearer yet.
static func minds(distance: float, speed: float, nerve_at: float) -> bool:
	return distance < nerve_at * lerpf(0.45, 1.0, clampf(speed / RUNNING, 0.0, 1.0))


## Where something thrown or leaping is, [param along] (0 to 1) from [param from] to
## [param to], rising [param high] metres on the way.
static func arc(from: Vector3, to: Vector3, high: float, along: float) -> Vector3:
	return from.lerp(to, along) + Vector3.UP * high * 4.0 * along * (1.0 - along)


## Brings in the model of a [param kind], [param size] times life. Its choices follow
## [param seed_value].
func become(kind: String, size: float, seed_value: int) -> void:
	name = kind.capitalize().replace(" ", "")
	_random.seed = seed_value
	var body: Node3D = (load(ART % kind) as PackedScene).instantiate() as Node3D
	body.scale = Vector3.ONE * size
	add_child(body)
	_clips = body.find_child("AnimationPlayer", true, false) as AnimationPlayer
	for clip: StringName in _clips.get_animation_list():
		if clip in ROUND:
			_clips.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	for part: Node in body.find_children("*", "MeshInstance3D", true, false):
		var drawn: MeshInstance3D = part as MeshInstance3D
		drawn.visibility_range_end = ASLEEP + 20.0
		for surface: int in drawn.mesh.get_surface_count():
			_paint(drawn.mesh.surface_get_material(surface) as StandardMaterial3D)
	if walks:
		var tread: Array = TREADS.get(kind, TREAD)
		var shape: GroundPrints.Shape = tread[0]
		var stride: float = tread[1]
		var tall: float = tread[2]
		Traces.give(self, shape, stride * size, tall * size)


## Gives it a voice from [param recording], heard about [param reach] metres off.
func speak_with(recording: String, reach: float, loud: float = 0.0) -> OptionalSound3D:
	var sound: OptionalSound3D = OptionalSound3D.new()
	sound.recording = recording
	sound.unit_size = reach * 0.25
	sound.max_distance = reach
	sound.volume_db = loud
	add_child(sound)
	if _voice == null:
		_voice = sound
	return sound


## Moves on by [param delta] seconds with the player at [param at], going [param speed].
func step(delta: float, at: Vector3, speed: float) -> void:
	var away: float = at.distance_to(global_position)
	var far: bool = away > ASLEEP \
			or (away > HEARD and InSight.share(self, global_position, ROOM) <= 0.0)
	if far != _asleep:
		_asleep = far
		_clips.active = not far
	if not far:
		_live(delta, at, speed)


## What each kind does with its time.
func _live(_delta: float, _at: Vector3, _speed: float) -> void:
	pass


func _play(clip: StringName, blend: float = 0.16, pace: float = 1.0) -> void:
	if _clips.current_animation != clip or not _clips.is_playing():
		_clips.play(clip, blend, pace)


func _say(sound: OptionalSound3D) -> void:
	if sound != null and sound.stream != null and sound.is_inside_tree():
		sound.pitch_scale = _random.randf_range(0.93, 1.08)
		sound.play()


# Turns to look along [param way], as fast as [param quick] allows.
func _face(way: Vector3, delta: float, quick: float = 9.0) -> void:
	if Vector2(way.x, way.z).length() > 0.001:
		rotation.y = lerp_angle(rotation.y, atan2(way.x, way.z), 1.0 - exp(-quick * delta))


# The colours are painted on the points of the model, which the importer leaves switched off.
static func _paint(paint: StandardMaterial3D) -> void:
	if paint == null or paint.vertex_color_use_as_albedo:
		return
	if paint.albedo_texture == null:
		paint.vertex_color_use_as_albedo = true
		paint.albedo_color = SHADED
	else:
		paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		paint.alpha_scissor_threshold = 0.4
		paint.cull_mode = BaseMaterial3D.CULL_DISABLED
