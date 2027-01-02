class_name CrewAnimator
extends Node
## Plays a crewmate's animations from what's being said: an idle while nobody
## is talking with them, talking while they say a line, listening while
## someone else in the same conversation speaks (or you choose a reply), and
## the idle again when it's over. A cutscene is a conversation too, so the
## lines in one get the same.
##
## The animations come in the [member model]'s file, which lives in the
## gitignored assets/third_party/. Without it (CI, a fresh clone) the greybox
## shows and nothing plays, but [member mood] still follows the conversation.
##
## Which animations to play are names in that file, set on this node, so
## nothing here belongs to any one crewmate.

## What the crewmate is doing, each with its own animation.
enum Mood {
	## Nobody is talking with them.
	IDLE,
	## They're saying a line.
	TALK,
	## Someone else in their conversation is, or you're choosing a reply.
	LISTEN,
	## They're walking somewhere (#157).
	WALK,
}

## A job done on the knees has moves of its own for getting down to it and up
## again: clips with its name and these on the end.
const DOWN_TO_IT: String = "_Down"
const UP_AGAIN: String = "_Up"
## What people do sitting down. They stay in their seat to talk, where a job on the
## knees is got up from, and every one is sat down to and stood up from the same way (#1154).
const SEATED: Array[StringName] = [&"Sitting_Idle", &"Sitting_Talking", &"Sitting_Eat",
		&"Sitting_Drink", &"Bench_Drink", &"Write", &"Read_Letter", &"Mend_Net_Seated"]
const SIT_DOWN: StringName = &"Sitting_Enter"
const STAND_UP: StringName = &"Sitting_Exit"
## How many of their own lines go by before a quiet speaker moves again.
const GESTURE_LINES: int = 4

## Who this animates: their lines are the ones they talk through.
@export var crewmate: Crewmate
## The model whose animations play. Its file brings them.
@export var model: ThirdPartyModel
## Or a [CharacterModel] (an approved character, #421) whose clips are listed
## in its cast file: idle, walk, talk and listen play from those by the names
## set below, and [member walk_animation] and [member borrowed] aren't used.
## Set, it takes the place of [member model].
@export var character: CharacterModel
## The animation for [enum Mood] IDLE.
@export var idle_animation: StringName = &""
## The animations for talking, taken in turn line by line, so a long talk
## doesn't loop the same gesture.
@export var talk_animations: Array[StringName] = []
## The animation for listening.
@export var listen_animation: StringName = &""
## Seconds to blend from one animation into the next.
@export var blend_seconds: float = 0.3
## Their walker, whose walking plays [member walk_animation].
@export var walker: PersonWalker
## The animation for walking.
@export var walk_animation: StringName = &""
## A file to borrow [member walk_animation] from, if the model's own file
## hasn't got it: another file made on the same skeleton (the heron's rig came
## with a walk in a file of its own). Its first animation is taken, or the one
## named after a "#" in the path ("res://x.glb#Talk_with_Hands_Open").
@export_file("*.glb") var walk_animation_from: String = ""
## How fast [member walk_animation]'s feet go over the ground at its own pace, in metres a
## second at the size the model is drawn. It's played slower or faster to match the
## [member walker], so a planted foot stays where it is. 0 plays it as it comes.
@export var walk_covers: float = 0.0
## Other animations to borrow the same way, by the name to play them as: a
## file each, made on the same skeleton, whose first animation is taken (the
## heron's drink, #207), or the one named after a "#" in the path.
@export var borrowed: Dictionary[StringName, String] = {}

## What they're doing now.
var mood: Mood = Mood.IDLE:
	get:
		return _mood
## The animation for what they're doing now, or &"" if none is set for it.
var animation: StringName:
	get:
		return animation_for(_mood, _lines)

var _mood: Mood = Mood.IDLE
## How many lines they've said in the conversation under way.
var _lines: int = 0
var _greetings: int = 0
## The line they last moved their hands on.
var _gestured: int = 0
## Whether their walker is moving them just now.
var _walking: bool = false
## What the conversation has them doing, whether or not they're walking.
var _talk_mood: Mood = Mood.IDLE
## Whether they're part of the conversation under way: it was begun with
## them, or they've said a line in it.
var _involved: bool = false
## The model's animation player, or null while the greybox shows.
var _animator: AnimationPlayer = null
## Whether a cutscene is holding them in a pose (see [method direct]): what
## the conversation or the walker says doesn't change the animation.
var _directed: bool = false
## Counts poses, so a played-once pose's timer only ends its own.
var _pose_token: int = 0
## The clip a pose is playing, and how it looped before the pose.
var _directed_clip: Animation = null
var _directed_loop: Animation.LoopMode = Animation.LOOP_NONE
## The job they're down on their knees at, or &"" on their feet, and which pose
## is them getting down or up.
var _down_at: StringName = &"":
	set(job):
		_down_at = job
		if crewmate != null:
			crewmate.keeps_seat = job in SEATED
var _own_move: int = -1
## Which pose was [method play_once]'s.
var _gesture: int = -1


func _ready() -> void:
	if character != null:
		character.dressed.connect(_on_character_dressed)
		_on_character_dressed(character.character != null)
	elif model != null:
		model.dressed.connect(_on_dressed)
		_on_dressed(model.model != null)
	var conversation: Conversation = Conversation.find(self)
	if conversation != null:
		conversation.started.connect(func(_tree_id: StringName) -> void:
			hear_start(conversation.partner))
		conversation.line_said.connect(hear_line)
		conversation.choices_offered.connect(hear_choices)
		var over: Callable = func(_tree_id: StringName) -> void: hear_end()
		conversation.ended.connect(over)
		conversation.set_aside.connect(over)
	if walker != null:
		walker.walking_changed.connect(hear_walking)


## The animation for [param for_mood], when they've said [param lines] lines
## so far: talking takes the [member talk_animations] in turn.
func animation_for(for_mood: Mood, lines: int) -> StringName:
	match for_mood:
		Mood.TALK:
			if talk_animations.is_empty():
				return &""
			var turn: int = lines
			if character != null and character.parts_override != null \
					and character.parts_override.quiet_idle:
				turn = _greetings
			return talk_animations[maxi(turn - 1, 0) % talk_animations.size()]
		Mood.LISTEN:
			return listen_animation
		Mood.WALK:
			return walk_animation
	return idle_animation


## Changes the animation they idle in (an islander at their nets, then at
## their rest) and plays it now if they're idle.
func set_idle(clip: StringName) -> void:
	idle_animation = clip
	if character != null:
		_show()
		return
	# The file's animations play once; this one goes round until they move on.
	if _animator != null and _animator.has_animation(clip):
		_animator.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	_show()


## Their walker has set off or stopped ([param moving]). While they're
## moving they walk, even through a line in a cutscene; stopped, they're back
## to what the conversation has them doing. (Talking with them stops their
## walker, so a conversation of their own is never walked through.)
func hear_walking(moving: bool) -> void:
	_walking = moving
	_show()


## A conversation has begun with [param partner] (null for a cutscene). If
## it's with them, they listen until they speak.
func hear_start(partner: Crewmate) -> void:
	_lines = 0
	_gestured = 0
	_involved = partner != null and partner == crewmate
	if _involved:
		_set_mood(Mood.LISTEN)


## Somebody has started a line: [param speaker], or null for nobody in
## particular.
func hear_line(speaker: Person) -> void:
	if _is_them(speaker):
		if character != null and character.parts_override != null \
				and not character.parts_override.twin_detail:
			var talk: Conversation = Conversation.find(self)
			if talk != null and talk.box != null and not talk.box.letter_typed.is_connected(_letter):
				talk.box.letter_typed.connect(_letter)
		_involved = true
		_lines += 1
		if _lines == 1:
			_greetings += 1
		_set_mood(Mood.TALK)
	elif _involved:
		_set_mood(Mood.LISTEN)


## Replies are offered: if it's their conversation, they wait on your answer.
func hear_choices() -> void:
	if _involved:
		_set_mood(Mood.LISTEN)


## The conversation is over: back to what they were doing.
func hear_end() -> void:
	_involved = false
	_lines = 0
	_gestured = 0
	_set_mood(Mood.IDLE)


func _letter(letter: String) -> void:
	if _talk_mood != Mood.TALK or not is_instance_valid(character):
		return
	var face: ShapeFace = character.get_node_or_null(^"Face") as ShapeFace
	if face != null:
		face.speak_letter(letter)


func _is_them(speaker: Person) -> bool:
	return speaker != null and crewmate != null and crewmate.person != null \
			and speaker.id == crewmate.person.id


# What the conversation has them doing now: shown unless they're walking.
func _set_mood(to: Mood) -> void:
	_talk_mood = to
	_show()


## Whether they're down on their knees at a job, or getting there.
func is_down() -> bool:
	return _down_at != &""


## Whether they're in a seat, or getting into it. Without a clip for sitting down they're simply in it.
func is_seated() -> bool:
	return _down_at in SEATED \
			or (idle_animation in SEATED and not _walking and not _directed)


## Has them down at it already, with no getting down: for somebody put there unseen.
func skip_getting_down() -> void:
	if is_down() and _directed and _pose_token == _own_move:
		release_pose(0.0)


## Puts them on their feet at once, idling in [param clip], with no getting up:
## for somebody the story has just moved somewhere else.
func start_standing(clip: StringName) -> void:
	idle_animation = clip
	_down_at = &""
	# A gesture goes too, or whatever they do next would only begin when it was over.
	if _directed and (_pose_token == _own_move or _pose_token == _gesture):
		release_pose()


## Plays [param clip] once (a drink), then goes back to what was playing.
## Returns how long it takes, in seconds, or 0 if the model hasn't got it.
func play_once(clip: StringName) -> float:
	if character != null:
		if not direct(clip):
			return 0.0
		_gesture = _pose_token
		return character.clip_length(clip)
	if _animator == null or clip == &"" or not _animator.has_animation(clip):
		return 0.0
	_animator.play(clip, blend_seconds)
	var length: float = _animator.get_animation(clip).length
	get_tree().create_timer(length, false).timeout.connect(func() -> void: _play(blend_seconds))
	return length


## A cutscene's pose (#328): plays [param clip] by name in [param mode]: &""
## once, then back to what they were doing; &"hold" once, frozen on its last
## frame; &"loop" round and round. A held or looping pose stays until
## [method direct] is called again or [method release_pose], whatever the
## conversation says. Returns whether the model has that clip to play.
## A person can start [param from] seconds in and take [param over] seconds to get there.
func direct(clip: StringName, mode: StringName = &"", from: float = 0.0,
		over: float = -1.0) -> bool:
	if not _has(clip):
		return false
	_down_at = &""
	if character != null:
		_directed = true
		_pose_token += 1
		if mode == &"" or mode == &"once":
			var token: int = _pose_token
			get_tree().create_timer(character.clip_length(clip), false).timeout.connect(func() -> void:
				if token == _pose_token:
					release_pose())
		return character.direct(clip, mode, from, over)
	_restore_loop()
	var played: Animation = _animator.get_animation(clip)
	# The clip is shared with the idle and the talks, so its own looping is
	# put back when the pose is over.
	_directed_clip = played
	_directed_loop = played.loop_mode
	played.loop_mode = Animation.LOOP_LINEAR if mode == &"loop" else Animation.LOOP_NONE
	_directed = true
	_pose_token += 1
	_animator.play(clip, blend_seconds)
	if mode == &"" or mode == &"once":
		# Played once, then back to what they were doing.
		var token: int = _pose_token
		get_tree().create_timer(played.length, false).timeout.connect(func() -> void:
			if token == _pose_token:
				release_pose())
	return true


## Lets the conversation and the walker drive the animation again after
## [method direct], playing what they say now.
func release_pose(over: float = -1.0) -> void:
	if not _directed:
		return
	_directed = false
	_pose_token += 1
	if character != null:
		character.release_pose(over)
	_restore_loop()
	_show()


## Which pose this is: it changes each time one starts or is let go, so
## whoever started one can tell it's still theirs.
func pose_number() -> int:
	return _pose_token


## Whether a cutscene is holding them in a pose.
func is_directed() -> bool:
	return _directed


# Puts back how the directed clip looped before the cutscene changed it.
func _restore_loop() -> void:
	if _directed_clip != null:
		_directed_clip.loop_mode = _directed_loop
		_directed_clip = null


func _show() -> void:
	_mood = Mood.WALK if _walking else _talk_mood
	if not _directed and _gets_down_or_up():
		return
	if character != null:
		_show_character()
		return
	_play(blend_seconds)


# Down on their knees for a job that has a way down to it, and up again before they
# do anything else. Returns whether they're on their way: that ends in _show again.
func _gets_down_or_up() -> bool:
	if _mood == Mood.WALK:
		_down_at = &""
		return false
	var was_seated: bool = _down_at in SEATED
	var stays: bool = _mood == Mood.IDLE or (was_seated and idle_animation in SEATED)
	var job: StringName = idle_animation if stays else &""
	if job == _down_at:
		return false
	if was_seated and job in SEATED:
		# From one thing to another in the same seat: nobody stands up to do that.
		_down_at = job
		return false
	var up: StringName = _own_or(_down_at, UP_AGAIN, STAND_UP)
	var down: StringName = _own_or(job, DOWN_TO_IT, SIT_DOWN)
	if character != null:
		character.walks = false
	if _down_at != &"":
		if direct(up):
			_own_move = _pose_token
			return true
		_down_at = &""
	if direct(down):
		_down_at = job
		_own_move = _pose_token
		return true
	return false


# The move a job has of its own for getting down to it or up, or the one everybody sits with.
func _own_or(job: StringName, ending: String, seat: StringName) -> StringName:
	var own: StringName = StringName(String(job) + ending)
	return seat if job in SEATED and not _has(own) else own


func _has(clip: StringName) -> bool:
	if clip == &"":
		return false
	if character != null:
		return character.clip_length(clip) > 0.0
	return _animator != null and _animator.has_animation(clip)


# Has the [member character] do what they're doing now. Walking and idling
# are its own moves (it plays its walk and its idle); talking and listening
# are held as poses over them.
func _show_character() -> void:
	if _directed:
		return
	if _mood == Mood.WALK:
		character.release_pose()
		character.walking_speed = walker.speed if walker != null else 0.0
		character.walks = true
		return
	character.walks = false
	if is_seated():
		character.release_pose()
		character.idle_animation = idle_animation
		return
	var wanted: StringName = animation
	if character.parts_override != null and character.parts_override.quiet_idle \
			and _mood != Mood.IDLE:
		# Let the first gesture finish while the player reads. Waiting for
		# an answer uses the ordinary stance, including its individual timing.
		character.idle_animation = &"Idle"
		# Somebody with a lot to say moves again every few lines.
		if _mood == Mood.TALK and _lines > 0 \
				and (_gestured == 0 or _lines - _gestured >= GESTURE_LINES):
			if _gestured > 0:
				_greetings += 1
				wanted = animation
			_gestured = _lines
			character.direct(wanted, &"once")
		elif _mood == Mood.LISTEN:
			character.release_pose()
		return
	if _mood != Mood.IDLE and character.clip_length(wanted) > 0.0:
		character.direct(wanted, &"loop")
		return
	character.release_pose()
	if character.clip_length(idle_animation) > 0.0:
		character.idle_animation = idle_animation


func _play(blend: float) -> void:
	var wanted: StringName = idle_animation if is_seated() else animation
	if _directed or _animator == null or wanted == &"" or not _animator.has_animation(wanted):
		return
	_animator.play(wanted, blend, _pace() if _mood == Mood.WALK else 1.0)


# How fast to play the walk for the ground they cover.
func _pace() -> float:
	return walker.speed / walk_covers if walker != null and walk_covers > 0.0 else 1.0


func _on_character_dressed(_shown: bool) -> void:
	# A new body has its default idle: say which they idle in.
	_show()


func _on_dressed(shown: bool) -> void:
	_animator = null
	if not shown or model == null or model.model == null:
		return
	var found: Array[Node] = model.model.find_children("*", "AnimationPlayer", true, false)
	if found.is_empty():
		return
	_animator = found[0] as AnimationPlayer
	_borrow_walk()
	# The file's animations play once; ours go round until something changes.
	var ours: Array[StringName] = talk_animations.duplicate()
	ours.append_array([idle_animation, listen_animation, walk_animation])
	for clip: StringName in ours:
		if _animator.has_animation(clip):
			_animator.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	_play(0.0)


# Adds the walk from [member walk_animation_from] to the model's animations,
# if it hasn't one of its own. The other file is on the same skeleton, so its
# tracks name the same bones.
func _borrow_walk() -> void:
	_borrow(walk_animation, walk_animation_from)
	for clip: StringName in borrowed:
		_borrow(clip, borrowed[clip])


# Adds the first animation of the file at [param path] to the model's own as
# [param clip], unless it already has one by that name.
func _borrow(clip: StringName, spec: String) -> void:
	var path: String = spec.get_slice("#", 0)
	var wanted: String = spec.get_slice("#", 1) if "#" in spec else ""
	if clip == &"" or path.is_empty() or _animator.has_animation(clip) \
			or not ResourceLoader.exists(path):
		return
	var source: PackedScene = load(path) as PackedScene
	if source == null:
		return
	var other: Node = source.instantiate()
	var players: Array[Node] = other.find_children("*", "AnimationPlayer", true, false)
	if not players.is_empty():
		var their: AnimationPlayer = players[0] as AnimationPlayer
		var names: PackedStringArray = their.get_animation_list()
		var from: String = wanted if their.has_animation(wanted) \
				else (names[0] if not names.is_empty() else "")
		if from != "":
			var copied: Animation = their.get_animation(from).duplicate() as Animation
			var library: AnimationLibrary = _animator.get_animation_library(&"")
			if library != null:
				library.add_animation(clip, copied)
	other.free()
