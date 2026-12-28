extends CrabSounds
## Rockclaw's foley follows the same fractions of the combat cycle as his poses.
## The original crab sounds remain available without the private recordings.

## Point in Recovery when the crusher comes free of the sand.
const RELEASE: float = 0.63
const CLIPS: Dictionary[StringName, String] = {
	&"Snap": "res://assets/third_party/rockclaw/snap.wav",
	&"Slam": "res://assets/third_party/rockclaw/slam.wav",
	&"Tug": "res://assets/third_party/rockclaw/tug.wav",
	&"Pop": "res://assets/third_party/rockclaw/pop.wav",
	&"Skitter": "res://assets/third_party/rockclaw/skitter.wav",
	&"Landing": "res://assets/third_party/rockclaw/landing.wav",
}
const LEVELS: Dictionary[StringName, float] = {
	&"Snap": -6.0, &"Slam": 0.0, &"Tug": -10.0, &"Pop": -5.0,
	&"Skitter": -14.0, &"Landing": -2.0,
}

var _footsteps: AudioStreamPlayer3D
var _last: float = 0.0
var _death_time: float = 0.0


func _ready() -> void:
	for path: String in CLIPS.values():
		if not ResourceLoader.exists(path):
			super()
			return
	for cue: StringName in CLIPS:
		var source: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
		source.name = cue
		source.stream = load(CLIPS[cue]) as AudioStream
		source.unit_size = 8.0
		source.max_distance = 40.0
		source.volume_db = LEVELS[cue]
		add_child(source)
	_footsteps = $Skitter
	_crab.cycle.state_changed.connect(_changed)


func _changed(state: CrabCycle.State) -> void:
	_last = 0.0
	if state == CrabCycle.State.ATTACK:
		play(&"Slam")
	elif state == CrabCycle.State.DEAD:
		play(CRACK)


func _physics_process(delta: float) -> void:
	if _footsteps == null:
		super(delta)
		return
	var progress: float = _crab.cycle.progress
	var scuttling: bool = false
	match _crab.cycle.state:
		CrabCycle.State.IDLE:
			scuttling = _crab.velocity.slide(Vector3.UP).length() > 0.15
		CrabCycle.State.WINDUP:
			_cue(&"Snap", 0.22, progress)
			_cue(&"Snap", 0.35, progress)
		CrabCycle.State.OPENING, CrabCycle.State.STAGGERED:
			if not (_crab as HungryCrab).is_eating():
				_cue(&"Tug", 0.04, progress)
				_cue(&"Tug", 0.26, progress)
				_cue(&"Tug", 0.49, progress)
				_cue(&"Pop", RELEASE, progress)
		CrabCycle.State.FLIPPED:
			_cue(&"Landing", 0.18, progress)
			scuttling = progress > 0.21 and progress < 0.78
		CrabCycle.State.DEAD:
			_death_time += delta
			progress = _death_time
			_cue(&"Landing", 0.47, progress)
	if scuttling and not _footsteps.playing:
		play(&"Skitter")
	elif not scuttling and _footsteps.playing:
		_footsteps.stop()
	_last = progress


func _cue(sound: StringName, mark: float, progress: float) -> void:
	if _last < mark and progress >= mark:
		play(sound)
