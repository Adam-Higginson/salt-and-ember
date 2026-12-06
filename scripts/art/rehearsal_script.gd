class_name RehearsalScript
extends RefCounted
## The fixed sequence the rehearsal room plays on every character (#415), so
## two characters, or one character before and after a change, can be
## compared step for step: idle, walk, each mood, a blink, the four ways of
## looking, the mouth shapes and a change from one mood to another. It is
## data only: [CharacterCompare] plays it, and a face that can't do a step
## is reported as such instead of skipped in silence.

## What a step makes the character do.
enum Act { IDLE, WALK, MOOD, BLINK, GAZE, MOUTH, TRANSITION }

## The mouth shapes of a blend-shape face, by the vowel they make.
const MOUTHS: Dictionary[String, StringName] = {
	"a": &"Fcl_MTH_A", "o": &"Fcl_MTH_O", "i": &"Fcl_MTH_I",
}
## Where each gaze is aimed, as a point 2 m ahead of the face: to the
## character's left, and up (metres).
const GAZES: Dictionary[String, Vector2] = {
	"left": Vector2(1.0, 0.0), "right": Vector2(-1.0, 0.0),
	"up": Vector2(0.0, 0.8), "down": Vector2(0.0, -0.8),
}
## The mood a transition leaves, and the one it arrives at.
const FROM_MOOD: StringName = &"smile"
const TO_MOOD: StringName = &"sad"
## Seconds the transition takes.
const TRANSITION_SECONDS: float = 0.6


## One thing the character does, and how it is photographed.
class Step extends RefCounted:
	var called: String = ""
	var act: Act = Act.IDLE
	## The mood, how strongly, and (for a gaze or mouth) which one.
	var mood: StringName = &""
	var intensity: float = 1.0
	var which: String = ""
	## How many pictures to save, and process frames between them.
	var frames: int = 1
	var every: int = 8


## Every step in order. [param every] is the frames between saved pictures of
## a moving step.
static func steps(every: int = 4) -> Array[Step]:
	var found: Array[Step] = []
	found.append(_step("idle", Act.IDLE, 3, every * 2))
	found.append(_step("walk", Act.WALK, 6, every))
	for word: String in FaceMoods.NAMES:
		if word == "neutral":
			continue
		var mood: Step = _step("mood_%s" % word, Act.MOOD, 1, every)
		mood.mood = StringName(word)
		found.append(mood)
	var half: Step = _step("mood_smile_half", Act.MOOD, 1, every)
	half.mood = &"smile"
	half.intensity = 0.5
	found.append(half)
	found.append(_step("blink", Act.BLINK, 5, 2))
	for look: String in GAZES:
		var gaze: Step = _step("gaze_%s" % look, Act.GAZE, 1, every)
		gaze.which = look
		found.append(gaze)
	for vowel: String in MOUTHS:
		var mouth: Step = _step("mouth_%s" % vowel, Act.MOUTH, 1, every)
		mouth.which = vowel
		found.append(mouth)
	var change: Step = _step("transition_%s_to_%s" % [FROM_MOOD, TO_MOOD], Act.TRANSITION, 6,
			every)
	change.mood = FROM_MOOD
	found.append(change)
	return found


## Only the steps whose names are in [param wanted] (all of them if it is
## empty).
static func only(all: Array[Step], wanted: PackedStringArray) -> Array[Step]:
	if wanted.is_empty():
		return all
	var found: Array[Step] = []
	for step: Step in all:
		if wanted.has(step.called):
			found.append(step)
	return found


## The picture's name: character, the step's place in the sequence, the
## step, and which picture of it.
static func frame_name(tag: String, index: int, step: Step, picture: int) -> String:
	return "%s_%02d_%s_%d" % [tag, index, step.called, picture]


## How a face of [param kind] answers [param step]: "ok", "nearest (word)" or
## "n/a" with the reason.
static func answer(kind: FaceMoods.Kind, step: Step) -> String:
	match step.act:
		Act.MOOD, Act.TRANSITION:
			var how: String = FaceMoods.describe(kind, step.mood)
			if step.act == Act.TRANSITION and how == "yes":
				how = FaceMoods.describe(kind, TO_MOOD)
			return "ok" if how == "yes" else ("n/a" if how == "no" else how)
		Act.MOUTH:
			return "ok" if kind == FaceMoods.Kind.SHAPES else "n/a (a painted face has no mouth shapes)"
	return "ok"


static func _step(called: String, act: Act, frames: int, every: int) -> Step:
	var made: Step = Step.new()
	made.called = called
	made.act = act
	made.frames = frames
	made.every = every
	return made
