class_name MooringSounds
extends RefCounted
## One-shots outlive their owner, but never the encounter's room.

const CUES: Dictionary[String, Array] = {
	"impact": ["res://assets/audio/combat/impactPunch_medium_000.ogg", -14.0],
	"scuttle": ["res://assets/third_party/elevenlabs/mooring_foes/scuttle.wav", -6.0],
	"tuck": ["res://assets/third_party/elevenlabs/mooring_foes/tuck.wav", -4.0],
	"roll": ["res://assets/third_party/elevenlabs/mooring_foes/roll.wav", -5.0],
	"crack": ["res://assets/third_party/elevenlabs/mooring_foes/crack.wav", -3.0],
	"flutter": ["res://assets/third_party/elevenlabs/mooring_foes/flutter.wav", -6.0],
	"wake": ["res://assets/third_party/elevenlabs/mooring_foes/wake.wav", -5.0],
	"dive": ["res://assets/third_party/elevenlabs/mooring_foes/dive.wav", -9.0],
	"dust": ["res://assets/third_party/elevenlabs/mooring_foes/dust.wav", -7.0],
	"hop": ["res://assets/third_party/elevenlabs/mooring_foes/hop.wav", -5.0],
	# The same wet slap as a hop, lower: a shell falling open.
	"unfold": ["res://assets/third_party/elevenlabs/mooring_foes/hop.wav", -4.0, 0.8],
	"inflate": ["res://assets/third_party/elevenlabs/mooring_foes/inflate.wav", -7.0],
	"spit": ["res://assets/third_party/elevenlabs/mooring_foes/spit.wav", -5.0],
	"croak": ["res://assets/third_party/elevenlabs/mooring_foes/croak.wav", -10.0],
}


static func play(foe: Node3D, cue: String, follow: bool = false) -> AudioStreamPlayer3D:
	if not foe.is_inside_tree() or not CUES.has(cue):
		return null
	var spec: Array = CUES[cue]
	var path: String = spec[0]
	if not ResourceLoader.exists(path):
		return null
	var voice: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	if AudioServer.get_bus_index(&"MooringCavern") >= 0:
		voice.bus = &"MooringCavern"
	voice.stream = load(path) as AudioStream
	voice.volume_db = spec[1]
	var pitch: float = spec[2] if spec.size() > 2 else 1.0
	voice.pitch_scale = pitch * randf_range(0.94, 1.06)
	voice.unit_size = 3.0
	voice.max_distance = 15.0
	var owner_node: Node = foe if follow else foe.get_parent()
	owner_node.add_child(voice)
	voice.global_position = foe.global_position
	voice.finished.connect(voice.queue_free)
	voice.play()
	return voice
