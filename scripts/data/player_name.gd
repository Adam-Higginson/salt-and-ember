class_name PlayerName
extends RefCounted
## What the player's character is called: the rules for a name, and putting it
## into words. The game holds the name in [member GameState.hero_name].

## Who you are if you don't say.
const DEFAULT: String = "Robin"
## The most letters a name can have: what fits the name plate and a bubble.
const MAX_LETTERS: int = 12
## What a line of dialogue writes where the name goes.
const TOKEN: String = "{name}"
## What a name can have between its letters.
const JOINERS: String = " -'"


## Whether [param letter] can be in a name: a letter of any alphabet with
## capitals (so é and ø are), or one of [constant JOINERS].
static func allows(letter: String) -> bool:
	return letter.length() == 1 and (JOINERS.contains(letter) or _is_letter(letter))


## [param text] as a name: only what's allowed, nothing loose at either end, no
## two joiners together, a capital first, and no longer than
## [constant MAX_LETTERS]. "" if there's no letter in it.
static func clean(text: String) -> String:
	var name: String = ""
	for letter: String in text:
		if not allows(letter):
			continue
		if JOINERS.contains(letter) and (name.is_empty() or JOINERS.contains(name.right(1))):
			continue
		name += letter
	name = name.left(MAX_LETTERS)
	while not name.is_empty() and JOINERS.contains(name.right(1)):
		name = name.left(-1)
	return name.left(1).to_upper() + name.substr(1)


## [param words] with [param name] wherever they say [constant TOKEN].
static func fill(words: String, name: String) -> String:
	return words.replace(TOKEN, name)


## Whatever [param words] have in curly brackets that is neither
## [constant TOKEN] nor a button ([InputGlyphs]), as written: each would be shown to the player as it is.
static func mistakes_in(words: String) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	var braces: RegEx = RegEx.create_from_string("\\{[^{}]*\\}?|\\}")
	var buttons: RegEx = RegEx.create_from_string(InputGlyphs.TOKEN_PATTERN)
	for piece: RegExMatch in braces.search_all(buttons.sub(words, "", true)):
		if piece.get_string() != TOKEN:
			found.append(piece.get_string())
	return found


static func _is_letter(letter: String) -> bool:
	return letter.to_upper() != letter.to_lower()
