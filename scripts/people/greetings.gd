class_name Greetings
extends Node
## Islanders saying hello (#885): when one of them passes another, or passes
## you, they look up, whoever is walking stops for a moment, one waves if they've
## a hand free, and one may say a short line you can overhear. The same two don't
## greet again for [member pair_cooldown] seconds, so it stays a pleasure.
##
## One of these serves a whole island. It greets on behalf of every [Islander]
## that's running, and leaves alone anybody in a conversation or a cutscene.

## Emitted when somebody greets somebody (or the player).
signal greeted(who: Crewmate, whom: Node3D)

## The file of short lines they greet each other with.
@export var file: StringName = &"home_greetings"
## How near two people come before they greet, in metres.
@export var near: float = 3.2
## How long before the same two greet again, and before anyone greets the
## player again, in seconds.
@export var pair_cooldown: float = 100.0
## How long somebody walking stops for, in seconds.
@export var stop_seconds: float = 2.0
## The wave, by its name in their cast file. Without it they look and speak.
@export var wave: StringName = &"Wave"
## How often to look for people passing, in seconds.
@export var look_every: float = 0.25

## Shuffles who speaks. Made when it's ready, unless a test has given one.
var rng: RandomNumberGenerator = null

var _picker: RemarkPicker = null
var _playback: RemarkPlayback = RemarkPlayback.new()
var _remarks: Array[Remark] = []
var _clock: float = 0.0
var _until_look: float = 0.0
## When each pair may greet again, by both their ids.
var _again: Dictionary[String, float] = {}
## Who's looking at whom for a hello, and until when each is waving.
var _looks: Dictionary[CharacterModel, Node3D] = {}
var _waves: Dictionary[CrewAnimator, float] = {}


func _ready() -> void:
	if rng == null:
		rng = Seeding.new_rng(self, &"greetings")
	_picker = RemarkPicker.new(rng)
	_picker.near = near + 1.0
	_remarks = DialogueLibrary.remarks(file)
	add_to_group(Chatter.GROUP)
	# The conversation may be ready after us.
	_find_conversation.call_deferred()


func _physics_process(delta: float) -> void:
	_clock += delta
	_until_look -= delta
	if _until_look > 0.0:
		return
	_until_look = look_every
	_look_about()


## Cuts off the line being said, if any: something matters more.
func hush() -> void:
	_playback.stop()


# A conversation or a cutscene has begun: it has their heads and hands from here.
func _break_off() -> void:
	hush()
	for model: CharacterModel in _looks:
		if is_instance_valid(model) and model.watch == _looks[model]:
			model.watch = null
			model.turn_head(0.0, 0.2)
	_looks.clear()
	for animator: CrewAnimator in _waves:
		if is_instance_valid(animator) and _clock < _waves[animator]:
			animator.release_pose()
	_waves.clear()


func _find_conversation() -> void:
	var conversation: Conversation = Conversation.find(self)
	if conversation != null:
		conversation.started.connect(func(_tree_id: StringName) -> void: _break_off())


func _look_about() -> void:
	var about: Array[Islander] = []
	for node: Node in get_tree().get_nodes_in_group(Islander.GROUP):
		var islander: Islander = node as Islander
		if islander != null and _is_free(islander):
			about.append(islander)
	var player: Player3D = get_tree().get_first_node_in_group(Player3D.GROUP) as Player3D
	for i: int in about.size():
		for j: int in range(i + 1, about.size()):
			if _may_greet(about[i], about[j].crewmate) \
					and (_is_on_the_move(about[i]) or _is_on_the_move(about[j])):
				_greet(about[i], about[j])
				return
		if player != null and player.visible and player.controls_enabled \
				and _may_greet(about[i], player) and _can_see(about[i].crewmate, player):
			_greet_player(about[i], player)
			return


func _is_free(islander: Islander) -> bool:
	if not islander.can_process() or not islander.is_physics_processing():
		return false
	var who: Crewmate = islander.crewmate
	if who == null or who.directed or not who.is_present() or islander.is_busy():
		return false
	var conversation: Conversation = Conversation.find(self)
	return (conversation == null or not conversation.is_active()) \
			and (who.head == null or not who.head.is_busy())


func _is_on_the_move(islander: Islander) -> bool:
	return islander.walker != null and islander.walker.is_walking \
			and not islander.walker.is_waiting


func _may_greet(islander: Islander, whom: Node3D) -> bool:
	var gap: Vector3 = whom.global_position - islander.crewmate.global_position
	return gap.length() <= near and _clock >= _again.get(_pair(islander.crewmate, whom), 0.0)


# Whether [param whom] is somewhere in front of [param who].
func _can_see(who: Crewmate, whom: Node3D) -> bool:
	var gap: Vector3 = whom.global_position - who.global_position
	return gap.normalized().dot(-who.global_basis.z) > 0.2


func _pair(one: Node3D, other: Node3D) -> String:
	var names: PackedStringArray = [str(one.get_instance_id()), str(other.get_instance_id())]
	names.sort()
	return "-".join(names)


func _greet(one: Islander, other: Islander) -> void:
	_again[_pair(one.crewmate, other.crewmate)] = _clock + pair_cooldown
	var first: Islander = one if _is_on_the_move(one) else other
	var second: Islander = other if first == one else one
	_turn_to(first, second.crewmate, _wave(first))
	_turn_to(second, first.crewmate)
	_speak([first.crewmate, second.crewmate])
	greeted.emit(first.crewmate, second.crewmate)


func _greet_player(islander: Islander, player: Player3D) -> void:
	_again[_pair(islander.crewmate, player)] = _clock + pair_cooldown
	_turn_to(islander, player, _wave(islander))
	greeted.emit(islander.crewmate, player)


# They look at [param whom] for a moment, and stop if they were walking: at least
# as long as [param waving], the seconds their wave takes.
func _turn_to(islander: Islander, whom: Node3D, waving: float = 0.0) -> void:
	if islander.walker != null:
		var stay: float = stop_seconds if waving <= 0.0 else maxf(stop_seconds, waving + 0.1)
		islander.walker.pause_for(stay, whom.global_position)
	var model: CharacterModel = _model_of(islander)
	if model == null or is_instance_valid(model.watch):
		return
	var speaker: Crewmate = whom as Crewmate
	model.watch = whom if speaker == null or speaker.head == null else speaker.head
	model.turn_head(0.8, 0.45)
	var target: Node3D = model.watch
	_looks[model] = target
	get_tree().create_timer(stop_seconds, false).timeout.connect(_look_away.bind(model, target))


# Only if the hello still has their head: a scene may have turned it since.
func _look_away(model: CharacterModel, from: Node3D) -> void:
	if not _is_looking(model, from):
		return
	model.turn_head(0.0, 0.5)
	get_tree().create_timer(0.55, false).timeout.connect(func() -> void:
		if _is_looking(model, from):
			model.watch = null
			_looks.erase(model))


func _is_looking(model: CharacterModel, at: Node3D) -> bool:
	return is_instance_valid(model) and is_instance_valid(at) and model.watch == at \
			and _looks.get(model) == at


# A wave needs a free hand, and somebody standing: not kneeling at their work.
# Returns how long it takes, or 0 for none.
func _wave(islander: Islander) -> float:
	if islander.is_carrying() or islander.animator == null or islander.current_stop() != null:
		return 0.0
	var length: float = islander.animator.play_once(wave)
	if length > 0.0:
		_waves[islander.animator] = _clock + length
	return length


func _speak(people: Array[Crewmate]) -> void:
	if _playback.is_playing():
		return
	var speakers: Dictionary[StringName, Speaker] = {}
	var places: Dictionary[StringName, Vector3] = {}
	for who: Crewmate in people:
		if who.head == null or who.head.muted:
			return
		who.head.listener = get_tree().get_first_node_in_group(Player3D.GROUP) as Node3D
		speakers[who.head.who] = who.head
		places[who.head.who] = who.head.global_position
	var remark: Remark = _picker.pick(_remarks, places, Game.dialogue, _clock)
	if remark != null and _playback.start(remark, speakers, Game.dialogue):
		_picker.said(remark, _clock)


func _model_of(islander: Islander) -> CharacterModel:
	return null if islander.animator == null else islander.animator.character
