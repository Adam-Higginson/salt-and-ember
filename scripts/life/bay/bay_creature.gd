class_name BayCreature
extends WildAnimal
## One of the woodland bay's wild creatures (#1154): its model and clips (made by
## tools/props/bay_creatures) and its voice. What it does about you is up to each kind, and the
## bay steps them all. They are only company: nothing about them is saved.

const ART: String = "res://assets/placeholder/bay_life/%s.glb"
## Clips that go round and round.
const ROUND: Array[StringName] = [
	&"sit", &"nibble", &"graze", &"alert", &"run", &"hop", &"perch", &"fly", &"walk", &"idle",
	&"rest"]
## The frogs' croak carries this far, so nobody nearer rests, seen or not.
const HEARD: float = 26.0
## How much room one takes up, in metres, for asking whether it can be seen.
const ROOM: float = 1.0
## Takes the glare off them in the low sun.
const SHADED: Color = Color(0.8, 0.76, 0.72)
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

var _voice: OptionalSound3D


## Brings in the model of a [param kind], [param size] times life. Its choices follow
## [param seed_value].
func become(kind: String, size: float, seed_value: int) -> void:
	name = kind.capitalize().replace(" ", "")
	_random.seed = seed_value
	var body: Node3D = (load(ART % kind) as PackedScene).instantiate() as Node3D
	body.scale = Vector3.ONE * size
	add_child(body)
	round_clips = ROUND
	is_vertex_painted = true
	is_cut_out = true
	shade = SHADED
	_take(body)
	if walks:
		var tread: Array = TREADS.get(kind, TREAD)
		foot = tread[0]
		stride = tread[1]
		tall = tread[2]
		Traces.give(self, foot, stride * size, tall * size)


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


func _rests(away: float) -> bool:
	return away > ASLEEP \
			or (away > HEARD and InSight.share(self, global_position, ROOM) <= 0.0)
