extends Node
## Borrow the actual households for the first sight of the launch. Leave a lane
## along the quay between the two groups, with the smaller children in front.

const START: Vector3 = Vector3(33.0, 1.65, 16.4)
const TWIN: Vector3 = START + Vector3(0.8, -0.05, 0.91)
const FRONT: Vector3 = Vector3(44.4, 1.6, 16.4)
const SPOTS: Dictionary[StringName, Vector2] = {
	&"Kit": Vector2(35.4, 14.85), &"Len": Vector2(36.6, 14.55),
	&"Fern": Vector2(37.9, 18.25), &"May": Vector2(36.65, 18.55),
	&"Ash": Vector2(39.15, 17.81), &"Mara": Vector2(39.9, 18.62),
	&"Sol": Vector2(39.65, 14.76), &"Tess": Vector2(40.9, 14.48),
	&"Otis": Vector2(41.4, 15.47), &"Dot": Vector2(41.65, 17.85),
	&"Nell": Vector2(43.55, 17.65),
}
const CALLS: Array[String] = [
	"Can you see?", "Up on your toes!", "That's their pilot!", "Look at the ropes!",
]
const VOICES: Array[StringName] = [&"Kit", &"Len", &"Dot", &"Ash"]
var _places: Dictionary[Crewmate, Transform3D] = {}
var _rounds: Dictionary[Crewmate, PackedVector3Array] = {}
var _following: Dictionary[GroundWalker, bool] = {}
var _quiet: Array[Node] = []
var _voices: AudioStreamPlayer3D
var _clock: float = 0.0
var _cue: int = 0
var _next: float = 0.0

@onready var _neighbours: Node = $"../../Neighbours"


func _ready() -> void:
	set_physics_process(false)
	_voices = AudioStreamPlayer3D.new()
	_voices.stream = preload("res://assets/audio/intro/quay_murmur.wav")
	_voices.bus = Ambience.BUS
	_voices.volume_db = -19.0
	_voices.unit_size = 5.0
	_voices.max_distance = 23.0
	add_child(_voices)
	_voices.global_position = Vector3(39, 2.8, 16.6)


func gather() -> void:
	if not _places.is_empty():
		return
	Chatter.hush_all(get_tree())
	for chatter: Node in get_tree().get_nodes_in_group(Chatter.GROUP):
		if chatter.is_processing():
			chatter.set_process(false)
			_quiet.append(chatter)
	_voices.play()
	for id: StringName in SPOTS:
		var who: Crewmate = _person(id)
		var walker: GroundWalker = who.get_node(^"Walker") as GroundWalker
		_places[who] = who.global_transform
		_following[walker] = walker.follow_ground
		walker.follow_ground = false
		if walker.is_walking:
			_rounds[who] = walker.remaining()
			walker.stop()
		who.directed = true
		who.head.hush()
		var spot: Vector2 = SPOTS[id]
		who.global_position = Vector3(spot.x, 1.6, spot.y)
		var target: Vector3 = FRONT
		if id == &"Len" or id == &"Fern":
			target = _person(&"Kit").global_position if id == &"Len" else Vector3(36.65, 1.6, 18.55)
		if id == &"Nell":
			target = START
		who.look_at(target)
		who.rest()
		who.reset_physics_interpolation()
	# Let the two latecomers slip up the edges as the camera clears the boat.
	for child: StringName in [&"Dot", &"Otis"]:
		var kid: Crewmate = _person(child)
		var walker: GroundWalker = kid.get_node(^"Walker") as GroundWalker
		var end: Vector3 = kid.global_position
		kid.global_position = Vector3(37.35, 1.6, 17.25 if child == &"Dot" else 15.6)
		kid.reset_physics_interpolation()
		walker.walk_to_point(end, FRONT - end)
	_clock = 0.0
	_next = 0.6
	_cue = 0
	set_physics_process(true)


func dismiss() -> void:
	set_physics_process(false)
	_voices.stop()
	for chatter: Node in _quiet:
		if is_instance_valid(chatter):
			chatter.set_process(true)
	_quiet.clear()
	for who: Crewmate in _places:
		var walker: GroundWalker = who.get_node(^"Walker") as GroundWalker
		walker.stop()
		who.head.hush()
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


func _person(id: StringName) -> Crewmate:
	return _neighbours.get_node(NodePath(id)) as Crewmate


func _physics_process(delta: float) -> void:
	var talk: Conversation = Conversation.find(self)
	if talk != null and talk.is_active():
		return
	var player: Player3D = get_tree().get_first_node_in_group(Player3D.GROUP) as Player3D
	if player == null or not player.controls_enabled or player.global_position.distance_to(FRONT) > 16.0:
		return
	_clock += delta
	if _clock < _next:
		return
	var i: int = _cue % VOICES.size()
	var who: Crewmate = _person(VOICES[i])
	if _cue < CALLS.size() and player.global_position.distance_to(who.global_position) > 2.7:
		who.head.say_now(CALLS[i])
	var partner: Crewmate = _person(VOICES[i ^ 1])
	partner.face_towards(who.global_position)
	who.face_towards(FRONT if i > 1 else partner.global_position)
	var animator: CrewAnimator = who.get_node(^"Animator") as CrewAnimator
	if not animator.talk_animations.is_empty():
		animator.play_once(animator.talk_animations[0])
	var listener: Crewmate = _person(&"Fern" if i % 2 == 0 else &"Mara")
	listener.face_towards(FRONT if i < 2 else _person(&"May").global_position)
	_cue += 1
	_next = _clock + (2.4 if _cue < 4 else 4.7)
