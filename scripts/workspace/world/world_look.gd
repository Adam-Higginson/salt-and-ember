@tool
class_name WorldLook
extends RefCounted
## One light or weather a location can be shown in: what to preview in the 3D
## view, and what applying it changes in the location. Everything in it comes
## from the game's own looks; nothing is made up here.

## The groups a look belongs to, in the order they're listed.
const SKY: String = "Skies"
const EVENING: String = "Evening"
const TIME: String = "Time of day"
const WEATHER: String = "Weather"

## A stable id such as [code]evening:0_sunset[/code].
var id: String
var title: String
var group: String
## What is set, keyed "<part>:<property>" as an [EveningLook] is.
var values: Dictionary[String, Variant] = {}
## A whole environment that takes the scene's place, or null.
var environment: Environment = null
## What applying changes: [code][object, property, value][/code] entries.
var changes: Array[Array] = []
## What the preview can't show, in a sentence, or "".
var note: String = ""
## Applying it would change nothing the game shows; [member note] says why.
var blocked: bool = false


static func make(look_id: String, look_title: String, look_group: String) -> WorldLook:
	var look: WorldLook = WorldLook.new()
	look.id = look_id
	look.title = look_title
	look.group = look_group
	return look


## Adds a change to make on apply.
func change(object: Object, property: StringName, value: Variant) -> WorldLook:
	changes.append([object, property, value])
	return self


## Whether the location already has what applying would set.
func is_applied() -> bool:
	if changes.is_empty() or blocked:
		return false
	for each: Array in changes:
		var object: Object = each[0]
		var property: StringName = each[1]
		if not is_instance_valid(object) or not _same(object.get(property), each[2]):
			return false
	return true


static func _same(first: Variant, second: Variant) -> bool:
	if first is float and second is float:
		var a: float = first
		var b: float = second
		return is_equal_approx(a, b)
	if typeof(first) != typeof(second):
		return false
	return first == second
