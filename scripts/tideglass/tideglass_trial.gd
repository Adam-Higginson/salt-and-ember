extends Node3D
## Run this scene directly. Only the finds and their value carry across runs.
## Turn on Resume Trail in the inspector to pick up a previous trial.
const DROP: PackedScene = preload("res://scenes/props/tideglass.tscn")
const CHECKPOINT: String = "user://tideglass_trial.cfg"
const SHORE: Array[Vector2] = [
	Vector2(-19.0, 7.0), Vector2(-17.4, 6.71), Vector2(-15.8, 6.43),
	Vector2(-14.2, 6.15), Vector2(-12.0, 5.76), Vector2(-11.4, 3.0),
	Vector2(-11.4, 0.0), Vector2(-11.4, -3.5),
]

@export var resume_trail: bool = false
@export var night: bool = false
@export var start_on_deck: bool = false

@onready var _island: Island = $Cove
@onready var _tuck: AudioStreamPlayer = $Tuck
@onready var _delay: Timer = $Delay

var _last_pitch: int = -1
var _prefix: String
var _slot: int
var _played: float
var _playing: bool


# The inherited ship can save outside the pause menu. Route every slot away
# from real voyages before any of its nodes enter the tree.
func _enter_tree() -> void:
	_prefix = VoyageSlots.prefix
	_slot = VoyageSlots.current
	_played = VoyageSlots.seconds_played()
	_playing = VoyageSlots.being_played
	VoyageSlots.prefix = _prefix + "_tideglass_preview"
	VoyageSlots.use(1)
	VoyageSlots.being_played = false


func _exit_tree() -> void:
	VoyageSlots.prefix = _prefix
	VoyageSlots.use(_slot, _played)
	VoyageSlots.being_played = _playing


func _ready() -> void:
	var bunk: Interactable3D = $Cove/Ship/BunkRoom/Bedside/Reach
	bunk.enabled = false
	if resume_trail:
		var save: ConfigFile = ConfigFile.new()
		if save.load(CHECKPOINT) == OK:
			var purse: Dictionary = save.get_value("trail", "pockets", {})
			Game.pockets.restore(purse)
			var flags: Dictionary = save.get_value("trail", "flags", {})
			Game.dialogue.restore(flags)
	_delay.timeout.connect(_tuck.play.bind(0.0))
	var ground: IslandGround = $Cove/Ground
	for i: int in SHORE.size():
		var point: Vector2 = SHORE[i]
		var spot: Vector3 = Vector3(point.x, ground.shape.height_at(point.x, point.y), point.y)
		_place(spot, str(i))
	var deck: Node3D = $Cove/Ship/DeckStart
	_place(deck.to_global(Vector3(1.3, -0.15, -1.6)), "deck")
	if not start_on_deck:
		Island.stand_at(_island.player, $Start as Node3D)
		# See the trail over the player's head without changing steering.
		_island.player.camera_rig.pitch = deg_to_rad(-29.0)
	if night:
		var sun: DirectionalLight3D = $Cove/Sun
		sun.light_color = Color("94b9ef")
		sun.light_energy = 0.52
		($Cove/SunShafts as Node3D).hide()
		($Cove/FogWall as Node3D).hide()
		($Cove/FogVeil as Node3D).hide()
		var world: WorldEnvironment = $Cove/WorldEnvironment
		var env: Environment = world.environment.duplicate() as Environment
		env.background_energy_multiplier = 0.08
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color("48649a")
		env.ambient_light_energy = 0.36
		world.environment = env
		_island.light_lanterns(true)


func _place(spot: Vector3, key: String) -> void:
	var drop: Tideglass = DROP.instantiate() as Tideglass
	drop.position = spot
	drop.found_flag = StringName("cove_tideglass_" + key)
	drop.player = _island.player
	drop.collected.connect(_collect)
	add_child(drop)


func _collect() -> void:
	var tick: AudioStreamPlayer = AudioStreamPlayer.new()
	tick.stream = preload("res://assets/audio/ui/brass.wav")
	_last_pitch = (_last_pitch + randi_range(1, 3)) % 4
	tick.pitch_scale = 1.23 + _last_pitch * 0.045
	tick.volume_db = 3.0
	add_child(tick)
	tick.play()
	var fade: Tween = tick.create_tween()
	fade.tween_interval(0.095)
	fade.tween_property(tick, "volume_db", -48.0, 0.12)
	fade.tween_callback(tick.queue_free)
	# A cluster lands together in one purse.
	if _delay.is_stopped() and not _tuck.playing:
		_delay.start()
	var save: ConfigFile = ConfigFile.new()
	var flags: Dictionary = {}
	for child: Node in get_children():
		var drop: Tideglass = child as Tideglass
		if drop != null and Game.dialogue.is_set(drop.found_flag):
			flags[String(drop.found_flag)] = 1
	save.set_value("trail", "flags", flags)
	save.set_value("trail", "pockets", {"coins": flags.size()})
	if save.save(CHECKPOINT) != OK:
		push_warning("Could not save the Tideglass trail.")
