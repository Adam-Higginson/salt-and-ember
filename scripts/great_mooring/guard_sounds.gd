extends "res://scripts/combat/rockclaw_sounds.gd"
## The two at the shutter, heard in the cave. The beach Rockclaw's own recordings, but the snaps
## quicken into the blow, and one sharp one says that it has made up its mind: now move.

const QUICKENING: Array[float] = [0.45, 0.58]
const LATE: Array[float] = [0.8, 0.88, 0.94]
const LOUDEST: float = 2.0

var _was_committed: bool = false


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


## It has seen them: two low snaps.
func challenge() -> void:
	if _footsteps == null:
		play(CLICK)
		return
	_snap(0.78, -3.0)
	get_tree().create_timer(0.17, false, true).timeout.connect(_snap.bind(0.86, -2.0))


## It tears its claw out of the sand.
func wrench() -> void:
	if _footsteps != null:
		play(&"Pop")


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
			_snap(1.12, -4.0)
	if _crab.cycle.is_committed() and not _was_committed:
		_snap(1.32, LOUDEST)
	_was_committed = _crab.cycle.is_committed()


func _snap(pitch: float, volume: float) -> void:
	var voice: AudioStreamPlayer3D = get_node(^"Snap") as AudioStreamPlayer3D
	voice.pitch_scale = pitch
	voice.volume_db = volume
	play(&"Snap")
