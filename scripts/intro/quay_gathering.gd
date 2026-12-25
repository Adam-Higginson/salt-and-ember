extends Node
## Gather the neighbours around Vale. Leave the way home open behind the twins.

const START: Vector3 = Vector3(28.1, 1.65, 9.55)
const TWIN: Vector3 = Vector3(27.45, 1.62, 10.41)
const FRONT: Vector3 = Vector3(20.25, 1.62, 8.86)
const SPOTS: Dictionary[StringName, Vector2] = {
	&"Vale": Vector2(FRONT.x, FRONT.z), &"Orrin": Vector2(19.3, 9.72),
	&"Nell": Vector2(21.14, 7.44), &"Otis": Vector2(22.58, 8.08),
	&"Dot": Vector2(22.83, 9.16), &"Ash": Vector2(22.08, 10.03),
	&"Kit": Vector2(23.76, 7.56), &"Fisherman": Vector2(24.68, 7.22),
	&"Fern": Vector2(23.37, 10.01), &"May": Vector2(24.18, 10.76),
	&"Len": Vector2(25.28, 8.15), &"Mara": Vector2(25.36, 10.45),
	&"Sol": Vector2(24.15, 8.62), &"Tess": Vector2(24.52, 9.53),
	&"Gardener": Vector2(26.29, 10.01), &"BellRinger": Vector2(26.13, 8.78),
}
const CHATTER: String = "res://assets/third_party/audio/voice/quay_chatter.ogg"
const Coil: PackedScene = preload("res://scenes/props/home/rope_coil.tscn")
## Where the launch's spare rope is coiled: under Clem's heels.
const ROPE: Vector3 = Vector3(27.52, 1.62, 10.44)
## What the neighbours do as Vale reaches each part of the news.
const STIRS: Dictionary[StringName, String] = {
	&"answer": "res://assets/third_party/elevenlabs/quay/crowd_murmur.ogg",
	&"ours": "res://assets/third_party/elevenlabs/quay/crowd_breath.ogg",
	&"call": "res://assets/third_party/elevenlabs/quay/crowd_worry.ogg",
}
## Neighbours who turn to each other when the town murmurs, and for how long, in seconds.
const PAIRS: Dictionary[StringName, StringName] = {
	&"May": &"Fern", &"Kit": &"Fisherman", &"Mara": &"Gardener", &"Len": &"BellRinger",
}
const ASIDE: float = 4.2
const NELL: Vector3 = Vector3(26.25, 1.62, 9.18)
## Between your face and your twin's, where Vale and Orrin look as they speak.
const FACES: Vector3 = Vector3(27.78, 2.6, 9.98)
var _faces: Marker3D
var _places: Dictionary[Crewmate, Transform3D] = {}
var _rounds: Dictionary[Crewmate, PackedVector3Array] = {}
var _following: Dictionary[GroundWalker, bool] = {}
var _quiet: Array[Node] = []
var _voices: AudioStreamPlayer3D
var _nell_present: bool
var _nell_talk: StringName
var _later: bool = false
var _dim: float = 0.0
var _stir: AudioStreamPlayer3D
var _section: StringName = &""
var _turned: float = 0.0
var _coil: Node3D

@onready var _neighbours: Node = $"../../Neighbours"


func _ready() -> void:
	set_physics_process(false)
	_voices = AudioStreamPlayer3D.new()
	_voices.stream = preload("res://assets/audio/intro/quay_murmur.wav")
	if ResourceLoader.exists(CHATTER):
		var bed: AudioStreamOggVorbis = load(CHATTER) as AudioStreamOggVorbis
		bed.loop = true
		_voices.stream = bed
	_voices.bus = Ambience.BUS
	_voices.volume_db = -19.0
	_voices.unit_size = 5.0
	_voices.max_distance = 23.0
	add_child(_voices)
	_voices.global_position = Vector3(24, 2.8, 9)
	_stir = AudioStreamPlayer3D.new()
	_stir.bus = Ambience.BUS
	_stir.unit_size = 9.0
	_stir.max_distance = 40.0
	add_child(_stir)
	_stir.global_position = _voices.global_position
	_faces = Marker3D.new()
	add_child(_faces)
	_faces.global_position = FACES


func gather(later: bool) -> void:
	if not _places.is_empty() and _later == later:
		return
	if not _places.is_empty():
		dismiss()
	_later = later
	_dim = 0.0
	Chatter.hush_all(get_tree())
	for chatter: Node in get_tree().get_nodes_in_group(Chatter.GROUP):
		if chatter.is_processing():
			chatter.set_process(false)
			_quiet.append(chatter)
	_hold_the_bells()
	_section = &""
	if not later:
		_coil = Coil.instantiate() as Node3D
		add_child(_coil)
		_coil.global_position = ROPE
	_voices.volume_db = -42.0 if later else -13.0
	_voices.play()
	for id: StringName in SPOTS:
		# After the time cut only a few neighbours linger by the boat.
		if later and id not in [&"Nell", &"Vale", &"Orrin", &"Dot", &"Otis"]:
			continue
		var who: Crewmate = _person(id)
		var walker: GroundWalker = who.get_node(^"Walker") as GroundWalker
		_places[who] = who.global_transform
		_following[walker] = walker.follow_ground
		walker.follow_ground = false
		if walker.is_walking:
			_rounds[who] = walker.remaining()
			walker.stop()
		if id == &"Nell":
			_nell_present = who.is_present()
			_nell_talk = who.talk
			who.set_present(true)
			who.talk = &"quay_nell" if later else &""
		who.directed = true
		# The few still about after the address are only passing the time.
		who.at_ease = later
		who.head.hush()
		var spot: Vector2 = SPOTS[id]
		who.global_position = Vector3(spot.x, 1.62, spot.y)
		var target: Vector3 = START if id in [&"Vale", &"Orrin"] else FRONT
		if later and id == &"Nell":
			who.global_position = NELL
			target = TWIN
		who.look_at(target)
		who.rest()
		who.reset_physics_interpolation()
		# Grown-ups stand a head and more over the two of you: look down to you.
		if id in [&"Vale", &"Orrin"]:
			_watch(who, _faces)
	set_physics_process(true)


func dismiss() -> void:
	set_physics_process(false)
	_voices.stop()
	_stir.stop()
	_turned = 0.0
	if _coil != null:
		_coil.queue_free()
		_coil = null
	for chatter: Node in _quiet:
		if is_instance_valid(chatter):
			chatter.set_process(true)
	_quiet.clear()
	for who: Crewmate in _places:
		var walker: GroundWalker = who.get_node(^"Walker") as GroundWalker
		walker.stop()
		who.head.hush()
		if who.name in [&"Vale", &"Orrin"]:
			_watch(who, null)
		if who.name == &"Nell":
			who.talk = _nell_talk
			who.set_present(_nell_present)
		who.directed = false
		walker.follow_ground = _following[walker]
		who.global_transform = _places[who]
		who.reset_physics_interpolation()
		who.rest()
		(who.get_node(^"Animator") as CrewAnimator).release_pose()
		if _rounds.has(who):
			walker.walk_via(_rounds[who])
	_following.clear()
	_places.clear()
	_rounds.clear()


func _watch(who: Crewmate, what: Node3D) -> void:
	var model: CharacterModel = who.get_node_or_null(^"Model/Character") as CharacterModel
	if model != null:
		model.watch = what
		model.turn_head(0.0 if what == null else 0.85)


func _person(id: StringName) -> Crewmate:
	if id in [&"Vale", &"Orrin"]:
		return get_parent().get_node(NodePath(id)) as Crewmate
	if id in [&"Fisherman", &"Gardener", &"BellRinger"]:
		return _neighbours.get_parent().get_node(NodePath(id)) as Crewmate
	return _neighbours.get_node(NodePath(id)) as Crewmate


func _physics_process(delta: float) -> void:
	var talk: Conversation = Conversation.find(self)
	var speaking: bool = talk != null and talk.is_active()
	var listening: bool = speaking and talk.talking == &"vale" and talk.section() in [
			&"answer", &"names", &"crossing", &"islands", &"ours", &"brightest", &"call"]
	var level: float = -23.0 if speaking else -13.0
	if listening:
		level = -55.0
	elif _later:
		level = -38.0
	elif speaking and talk.section() == &"crossing_on":
		level = -14.0
	_voices.volume_db = move_toward(_voices.volume_db, level - _dim, delta * 36.0)
	var now: StringName = talk.section() if speaking and talk.talking == &"vale" else &""
	if now != _section:
		_section = now
		_react(now)
	if _turned > 0.0:
		_turned -= delta
		if _turned <= 0.0:
			_turn_to_each_other(false)


# The peal would ring right through the speech.
func _hold_the_bells() -> void:
	var island: Node = _neighbours.get_node_or_null(^"../../Island")
	var bells: AudioStreamPlayer3D = null
	if island != null:
		bells = island.get_node_or_null(^"Bells") as AudioStreamPlayer3D
	if bells != null and bells.is_processing():
		bells.set_process(false)
		bells.stop()
		_quiet.append(bells)


# They take the news in: a murmur to whoever is next to them, or a held breath.
func _react(section: StringName) -> void:
	if _later or not STIRS.has(section):
		return
	var path: String = STIRS[section]
	if ResourceLoader.exists(path):
		_stir.stream = load(path) as AudioStream
		_stir.play()
	if section != &"ours":
		_turn_to_each_other(true)
		_turned = ASIDE


func _turn_to_each_other(aside: bool) -> void:
	for id: StringName in PAIRS:
		var one: Crewmate = _person(id)
		var other: Crewmate = _person(PAIRS[id])
		one.face_towards(other.global_position if aside else FRONT)
		other.face_towards(one.global_position if aside else FRONT)


func fade_chatter(amount: float) -> void:
	_dim = amount
