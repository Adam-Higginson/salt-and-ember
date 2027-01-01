class_name ShoreWash
extends AudioStreamPlayer3D
## The waves on the nearest bit of shore (#256), heard from where the water is. Like a [BedLoop]
## it loops for ever and is loud by how near you are, but it is a 3D sound that slides along
## [member along] to stay abreast of the listener, so turning round turns the sea too.
##
## With no recording it stays silent.

## The recording to loop.
@export_file("*.ogg", "*.wav", "*.mp3") var recording: String = ""
## The water's edge.
@export var along: Path3D
## Full inside this many metres of it, and gone at [member far].
@export var near: float = 5.0
@export var far: float = 24.0
## The volume at full level, in decibels.
@export_range(-60.0, 6.0) var loudest_db: float = -10.0
## How fast it may slide, in metres a second, so that the nearest shore changing
## sides across a cove is a drift and not a jump.
@export var slide: float = 14.0

## Turned down from outside, 0 to 1, for the time of day (see [SoundHours]).
var gain: float = 1.0
## Its level now, 0 to 1, for inspection.
var level: float = 0.0

var _bed: SoundBed = null
var _own_bus: bool = false


func _ready() -> void:
	bus = Ambience.BUS
	# How loud it is by distance is worked out here; the engine only turns it.
	attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	# A reverb area would send it past its own bus, and so past any muffling.
	area_mask = 0
	_bed = get_tree().get_first_node_in_group(SoundBed.GROUP) as SoundBed
	if _bed == null or along == null or not Ambience.has_sound(recording):
		set_process(false)
		return
	stream = BedLoop.looping_copy(recording)
	follow(_bed.listener_position(), INF)
	play()


func _process(delta: float) -> void:
	follow(_bed.listener_position(), delta)


## Slides towards the shore nearest [param ears] and takes its level from there.
func follow(ears: Vector3, delta: float) -> void:
	var shore: Vector3 = BedLoop.nearest_along(along, ears)
	var gap: float = ears.distance_to(shore)
	# Too far off to hear, it goes straight there: only a sound in earshot must not jump.
	var step: float = INF if level <= 0.001 else slide * delta
	global_position = global_position.move_toward(shore, step)
	var tree: SceneTree = get_tree()
	var names: PackedStringArray = PackedStringArray([str(name)])
	level = BedMix.proximity(gap, near, far) * AmbienceZone.gain_for(tree, names) \
			* AmbienceZone.quiet_factor(tree) * gain
	volume_db = BedMix.to_db(level, loudest_db)
	var cutoff: float = AmbienceZone.cutoff_for(tree, names)
	# It only gets a bus of its own once something muffles it.
	if cutoff < BedLayers.OPEN_HZ and not _own_bus:
		_own_bus = true
		bus = BedLayers.layer_bus(str(name))
	if _own_bus:
		BedLayers.set_layer_cutoff(str(name), cutoff)
