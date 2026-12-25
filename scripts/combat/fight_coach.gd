class_name FightCoach
extends "res://scripts/night/night_voice.gd"
## Whoever is with you in a fight, telling you what to do as it happens: Clem in the first, and
## the lantern in the rest. The words are in [code]data/dialogue/fights.dlg[/code]; the buttons
## stay small, in the corner ([member InteractionDetector3D.duel_prompts]).

const FILE: StringName = &"fights"
## How long a line stays up: this, and so much a letter, in seconds.
const LEAST_SECONDS: float = 1.1
const LETTER_SECONDS: float = 0.045
## How far down the picture they may come: against the trees, never over the bright grass or you.
const LOWEST: float = 0.42
const PAPER: Color = Color(0.07, 0.08, 0.1, 0.8)

# How many times each moment has been spoken of in this fight.
var _told: Dictionary[StringName, int] = {}
# What was last spoken of.
var _latest: StringName = &""
# What is to be taken in turn from here on, however often it has been said.
var _reopened: Dictionary[StringName, bool] = {}
# What there is nothing more to say about.
var _spent: Dictionary[StringName, bool] = {}


func _ready() -> void:
	super()
	bubble.face().paper = PAPER
	bubble.leave_no_reflection()


## Speaks of [param moment], cutting off anything older. Each telling uses the next section
## written for it, and once they have all been said it's left alone.
func tell(moment: StringName) -> void:
	if _spent.has(moment):
		return
	var line: Remark = _next_for(moment)
	if line == null:
		_spent[moment] = true
		return
	_told[moment] = _told.get(moment, 0) + 1
	_latest = moment
	var letters: int = 0
	for step: DialogueStep in RemarkPlayback.lines_of(line, Game.dialogue):
		letters += step.text.length()
	_speak(line, LEAST_SECONDS + LETTER_SECONDS * letters)


## Lets [param moments] be spoken of again, their lines taken in turn: it evidently didn't go in.
func again(moments: Array[StringName]) -> void:
	for moment: StringName in moments:
		_reopened[moment] = true
		_spent.erase(moment)


## The moment for [param moments] has passed: stops, if that's what is being said.
func drop(moments: Array[StringName]) -> void:
	if _latest in moments:
		hush()


## Stops talking, and forgets what has been said: a new fight, or the end of one.
func start_over() -> void:
	_playback.stop()
	_told.clear()
	_spent.clear()
	_reopened.clear()


func _tip(camera: Camera3D) -> Vector2:
	var tip: Vector2 = super(camera)
	return Vector2(tip.x, minf(tip.y, LOWEST))


func _next_for(moment: StringName) -> Remark:
	var written: Array[Remark] = []
	for line: Remark in DialogueLibrary.remarks(FILE):
		if line.moment == moment:
			written.append(line)
	var said: int = _told.get(moment, 0)
	if _reopened.has(moment) and not written.is_empty():
		said %= written.size()
	return written[said] if said < written.size() else null
