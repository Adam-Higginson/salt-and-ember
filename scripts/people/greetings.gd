class_name Greetings
extends Node
## Islanders saying hello (#885): when one of them passes another, or passes
## you, they look up, whoever is walking stops for a moment, one waves if they've
## a hand free, and one may say a short line you can overhear. The same two don't
## greet again for [member pair_cooldown] seconds, so it stays a pleasure.
##
## People who've gone somewhere for the company ([member IslanderStop.company])
## chat there: every so often one of them turns to another and makes a small
## gesture, and now and then you overhear a line or two.
##
## One of these serves a whole island. It greets on behalf of every [Islander]
## that's running, and leaves alone anybody in a conversation or a cutscene.

## Emitted when somebody greets somebody (or the player).
signal greeted(who: Crewmate, whom: Node3D)
## Emitted when somebody standing in company says something to somebody.
signal chatted(who: Crewmate, whom: Crewmate)

## The group it's in so an [Onlooker] can take a wave over (#949).
const WAVERS: StringName = &"wavers"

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
## The file of what they say in company, and how near they stand, in metres.
@export var company_file: StringName = &"home_company"
@export var company_near: float = 2.6
## How long between one gesture and the next, in seconds: somewhere between.
@export var chat_gap: Vector2 = Vector2(5.0, 9.0)
## How long between lines you can overhear.
@export var line_gap: float = 22.0
## How often to look for people passing, in seconds.
@export var look_every: float = 0.25

## Shuffles who speaks. Made when it's ready, unless a test has given one.
var rng: RandomNumberGenerator = null

var _picker: RemarkPicker = null
var _playback: RemarkPlayback = RemarkPlayback.new()
var _remarks: Array[Remark] = []
var _company: Array[Remark] = []
var _next_chat: float = 0.0
var _next_line: float = 0.0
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
	_company = DialogueLibrary.remarks(company_file)
	add_to_group(Chatter.GROUP)
	add_to_group(WAVERS)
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
func hush(keep_waiting: bool = false) -> void:
	_playback.stop(keep_waiting)


## Whether [param animator] is making one of its waves or gestures.
func is_waving(animator: CrewAnimator) -> bool:
	return _waves.has(animator) and _clock < _waves[animator]


## Lets go of [param who]'s wave and head: something has startled them.
func yield_to(who: Crewmate) -> void:
	for animator: CrewAnimator in _waves.keys():
		if is_instance_valid(animator) and animator.crewmate == who:
			if _clock < _waves[animator]:
				animator.release_pose()
			_waves.erase(animator)
	for model: CharacterModel in _looks.keys():
		if is_instance_valid(model) and who.is_ancestor_of(model):
			model.watch = null
			model.turn_head(0.0, 0.1)
			_looks.erase(model)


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
	if _clock >= _next_chat:
		_next_chat = _clock + rng.randf_range(chat_gap.x, maxf(chat_gap.x, chat_gap.y))
		_keep_company(about)


# One of two people standing together says something to the other.
func _keep_company(about: Array[Islander]) -> void:
	var pairs: Array[PackedInt32Array] = []
	for i: int in about.size():
		var stop: IslanderStop = about[i].current_stop()
		if stop == null or not stop.company or about[i].is_carrying():
			continue
		for j: int in about.size():
			if i != j and _is_company(about[i], about[j]):
				pairs.append(PackedInt32Array([i, j]))
	if pairs.is_empty():
		return
	var pair: PackedInt32Array = pairs[rng.randi_range(0, pairs.size() - 1)]
	if rng.randf() < 0.5:
		pair.reverse()
	_chat(about[pair[0]], about[pair[1]])


# Whether [param other] is standing with [param one], with nothing to do.
func _is_company(one: Islander, other: Islander) -> bool:
	if other.is_carrying() or other.is_resting() \
			or other.walker == null or other.walker.is_walking:
		return false
	var stop: IslanderStop = other.current_stop()
	if stop != null and not stop.company:
		return false
	return one.crewmate.global_position.distance_to(other.crewmate.global_position) <= company_near \
			and _can_see(one.crewmate, other.crewmate, 0.0) \
			and _can_see(other.crewmate, one.crewmate, 0.0)


func _chat(one: Islander, other: Islander) -> void:
	_turn_to(one, other.crewmate)
	_turn_to(other, one.crewmate)
	if one.animator != null and not one.animator.talk_animations.is_empty():
		var talks: Array[StringName] = one.animator.talk_animations
		_gesture(one, talks[rng.randi_range(0, talks.size() - 1)])
	if _clock >= _next_line and _speak([one.crewmate, other.crewmate], _company):
		_next_line = _clock + line_gap
	chatted.emit(one.crewmate, other.crewmate)


func _is_free(islander: Islander) -> bool:
	if not islander.can_process() or not islander.is_physics_processing():
		return false
	var who: Crewmate = islander.crewmate
	if who == null or who.directed or not who.is_present() or islander.is_busy() \
			or who.asleep or islander.held \
			or Onlooker.is_busy_reacting(who):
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


# Whether [param whom] is somewhere in front of [param who]: 1 is dead ahead, 0
# at their shoulder.
func _can_see(who: Crewmate, whom: Node3D, ahead: float = 0.2) -> bool:
	var gap: Vector3 = whom.global_position - who.global_position
	return gap.normalized().dot(-who.global_basis.z) > ahead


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
	_speak([first.crewmate, second.crewmate], _remarks)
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
	return _gesture(islander, wave)


# Plays [param clip] once. Returns how long it takes, or 0 for none.
func _gesture(islander: Islander, clip: StringName) -> float:
	# The waves and gestures are all made for somebody standing.
	if islander.animator.is_seated():
		return 0.0
	var length: float = islander.animator.play_once(clip)
	if length > 0.0:
		_waves[islander.animator] = _clock + length
	return length


# Has two people say one of [param lines], if there's one for them. Returns
# whether they did.
func _speak(people: Array[Crewmate], lines: Array[Remark]) -> bool:
	if _playback.is_playing():
		return false
	if Onlooker.anybody_speaking(get_tree()):
		return false
	var speakers: Dictionary[StringName, Speaker] = {}
	var places: Dictionary[StringName, Vector3] = {}
	for who: Crewmate in people:
		if who.head == null or who.head.muted or who.head.keeps_out_of_chatter:
			return false
		who.head.listener = get_tree().get_first_node_in_group(Player3D.GROUP) as Node3D
		speakers[who.head.who] = who.head
		places[who.head.who] = who.head.global_position
	var remark: Remark = _picker.pick(lines, places, Game.dialogue, _clock)
	if remark == null or not _playback.start(remark, speakers, Game.dialogue):
		return false
	_picker.said(remark, _clock)
	return true


func _model_of(islander: Islander) -> CharacterModel:
	return null if islander.animator == null else islander.animator.character
