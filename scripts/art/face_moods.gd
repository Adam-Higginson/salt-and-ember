@tool
class_name FaceMoods
extends RefCounted
## The moods a script can ask any face for (#415), by one set of words, and
## what each kind of face does with them. A face that lacks a mood does the
## nearest thing or nothing: [method support] says which, so the story
## checker, the rehearsal room and the game can all tell the author.

## What a face is made of: a blend-shape head ([ShapeFace]) or a painted
## plate ([FaceRig]).
enum Kind { SHAPES, PAINT }
## How well a face answers a mood.
enum Support { EXACT, NEAREST, NONE }

## The mood words a script uses.
const NAMES: PackedStringArray = ["neutral", "smile", "worried", "angry", "surprised", "sad"]
## Hands the face back to what the character is doing: [code]@mood who auto[/code].
const AUTO: String = "auto"
## Looking straight ahead, as a gaze target: [code]@gaze who ahead[/code].
const AHEAD: String = "ahead"

## The blend shape's mood ([constant ShapeFace.MOODS]) for each word, how
## strongly it is worn at full intensity, and whether it is the real thing.
const SHAPE_MOODS: Dictionary[StringName, Array] = {
	&"smile": [&"fun", 1.0, Support.EXACT],
	&"worried": [&"sorrow", 0.6, Support.EXACT],
	&"sad": [&"sorrow", 1.0, Support.EXACT],
	&"angry": [&"angry", 1.0, Support.EXACT],
	&"surprised": [&"surprised", 1.0, Support.EXACT],
}
## The painted expression for each word, and whether it is the real thing.
const PAINT_MOODS: Dictionary[StringName, Array] = {
	&"smile": [&"smile", 1.0, Support.EXACT],
	&"worried": [&"worry", 1.0, Support.EXACT],
	&"sad": [&"worry", 1.0, Support.NEAREST],
	&"surprised": [&"notice", 1.0, Support.NEAREST],
}


## Whether [param word] is a mood a script may ask for (including auto).
static func knows(word: String) -> bool:
	return NAMES.has(word) or word == AUTO


## How well a face of [param kind] answers [param mood]. Neutral and auto
## are always exact.
static func support(kind: Kind, mood: StringName) -> Support:
	if mood == &"neutral" or mood == StringName(AUTO):
		return Support.EXACT
	var table: Dictionary[StringName, Array] = _table(kind)
	if not table.has(mood):
		return Support.NONE
	var how: Support = table[mood][2]
	return how


## What a face of [param kind] shows for [param mood]: its own name for it,
## and the weight [param intensity] comes to. The name is empty if the face
## has nothing like it.
static func target(kind: Kind, mood: StringName, intensity: float) -> Dictionary:
	var table: Dictionary[StringName, Array] = _table(kind)
	if not table.has(mood):
		return {"name": &"", "weight": 0.0}
	var entry: Array = table[mood]
	var scale: float = entry[1]
	return {"name": entry[0], "weight": clampf(intensity, 0.0, 1.0) * scale}


## In words: what [param kind] does for [param mood].
static func describe(kind: Kind, mood: StringName) -> String:
	match support(kind, mood):
		Support.EXACT:
			return "yes"
		Support.NEAREST:
			return "nearest (%s)" % _table(kind)[mood][0]
	return "no"


static func _table(kind: Kind) -> Dictionary[StringName, Array]:
	return SHAPE_MOODS if kind == Kind.SHAPES else PAINT_MOODS
