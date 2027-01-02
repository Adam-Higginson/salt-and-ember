extends "res://scripts/combat/rockclaw_sounds.gd"
## The two at the shutter, heard in the cave. The beach Rockclaw's own recordings, but the snaps
## quicken into the blow, and one sharp one says that it has made up its mind: now move.

const QUICKENING: Array[float] = [0.45, 0.58]
const LATE: Array[float] = [0.88, 0.94]
const LOUDEST: float = 2.0

var _was_committed: bool = false
var _tug_volume: float = 0.0


func _ready() -> void:
	super()
	for part: Node in get_children():
		var voice: AudioStreamPlayer3D = part as AudioStreamPlayer3D
		if voice == null:
			continue
		if AudioServer.get_bus_index(&"MooringCavern") > 0:
			voice.bus = &"MooringCavern"
		if voice.stream != null and not voice.stream is AudioStreamRandomizer:
			var several: AudioStreamRandomizer = AudioStreamRandomizer.new()
			several.add_stream(0, voice.stream)
			several.random_pitch = 1.07
			voice.stream = several
	if _footsteps != null:
		_tug_volume = (get_node(^"Tug") as AudioStreamPlayer3D).volume_db
		# Its own voice, so that the snaps after it don't cut it short.
		var now: AudioStreamPlayer3D = get_node(^"Snap").duplicate() as AudioStreamPlayer3D
		now.name = &"Now"
		now.pitch_scale = 1.32
		now.volume_db = LOUDEST
		add_child(now)


## It has seen them: two low snaps.
func challenge() -> void:
	if _footsteps == null:
		play(CLICK)
		return
	_snap(0.78, 1.5)
	get_tree().create_timer(0.17, false, true).timeout.connect(_snap.bind(0.86, 2.0))


## It strains at its stuck claw, and tears it out of the sand.
func wrench() -> void:
	if _footsteps == null:
		return
	# Under the ring of the last cut.
	(get_node(^"Tug") as AudioStreamPlayer3D).volume_db = _tug_volume + 4.0
	play(&"Tug")
	get_tree().create_timer(0.26, false, true).timeout.connect(play.bind(&"Pop"))


func _physics_process(delta: float) -> void:
	var before: float = _last
	super(delta)
	if _footsteps == null or _crab.cycle.state != CrabCycle.State.WINDUP:
		_was_committed = false
		return
	var progress: float = _crab.cycle.progress
	for mark: float in QUICKENING:
		if before < mark and progress >= mark:
			_snap(1.0, -5.0)
	for mark: float in LATE:
		if before < mark and progress >= mark:
			_snap(1.12, -9.0)
	if _crab.cycle.is_committed() and not _was_committed:
		play(&"Now")
	_was_committed = _crab.cycle.is_committed()


# The first two snaps come from the beach, and would play as the last one here was left.
func _cue(sound: StringName, mark: float, progress: float) -> void:
	if sound != &"Snap":
		if sound == &"Tug" and _last < mark and progress >= mark:
			(get_node(^"Tug") as AudioStreamPlayer3D).volume_db = _tug_volume
		super(sound, mark, progress)
	elif _last < mark and progress >= mark:
		_snap(1.0, -6.0)


func _snap(pitch: float, volume: float) -> void:
	var voice: AudioStreamPlayer3D = get_node(^"Snap") as AudioStreamPlayer3D
	voice.pitch_scale = pitch
	voice.volume_db = volume
	play(&"Snap")
