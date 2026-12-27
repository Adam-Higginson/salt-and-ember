class_name DayPages
extends RefCounted
## What the days put in the voyage journal, in the player's own words, once they have done or
## seen it. Turned to with left and right behind the page about the boat.

const SLEPT: StringName = &"slept"
const WAITED: StringName = &"waited"
const FISH: StringName = &"fish"
const FOLLOWED: StringName = &"followed"
const WORDS: Dictionary[StringName, String] = {
	SLEPT: "A night at the hut\n\nI slept till morning and\nnothing had gone without me.\nThere’s always tomorrow.\nI can sit by the cove fire\nand let time go by, too.",
	WAITED: "Watching time go by\n\nI sat down and let the hours\npass. Nothing went without\nme. When I want a whole\nnight, there’s a bed up\nat the hut.",
	FISH: "Lantern fish!\n\nThey come up by the jetty\nonce the lamps are lit. They\ndon’t mind me if I swim\ngently. I think they want\nto show me something.",
	FOLLOWED: "Where they went\n\nI swam after the lantern\nfish, right out and down,\nto stone lanterns on the\nsea bed. Who would light\na lantern down there?",
}

## The pages written so far, oldest first.
var written: Array[StringName] = []


## Whether it is new.
func write(page: StringName) -> bool:
	if written.has(page) or not WORDS.has(page):
		return false
	written.append(page)
	return true


func read_out() -> Array[String]:
	var words: Array[String] = []
	for page: StringName in written:
		words.append(WORDS[page])
	return words


func to_array() -> Array[String]:
	var kept: Array[String] = []
	for page: StringName in written:
		kept.append(String(page))
	return kept


func restore(kept: Variant) -> void:
	written.clear()
	if kept is Array:
		for page: Variant in kept:
			write(StringName(str(page)))
