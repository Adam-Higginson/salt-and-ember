class_name Tune
extends Resource
## A few notes an animal can pick up and sing back (#1238): the tower's bell, or a little song.
## One file each in [code]data/tunes/[/code]. Whatever plays it says so with [method sound], and
## every mimic near enough to hear ([EchoWren]) takes it in.
##
## What has been learnt is two story flags, so any save keeps it and any island can read it:
## [code]tune.<id>.learnt[/code] is the best version the player has heard sung, 0 to
## [constant WHOLE], and [code]tune.<id>.ready[/code] is how good a one the mimic could manage.

## The group of animals that copy tunes: [code]hear_tune(tune: Tune)[/code].
const MIMICS: StringName = &"mimics"
## The steps of learning one: the start of it, all of it with a note wrong, and right.
const START: int = 1
const WRONG: int = 2
const WHOLE: int = 3

## Names it in the flags.
@export var id: StringName = &""
## Each note against the first, as a pitch: 0.84 is a third lower.
@export var notes: PackedFloat32Array = [1.0]
## Seconds from the start of each note to the start of the next.
@export var gaps: PackedFloat32Array = []
## The note a mimic gets wrong before it gets it right, and what it sings there.
@export var slips_on: int = 1
@export var slips_to: float = 1.12


## [param tune] has just been played at [param at], and carries [param metres].
static func sound(tree: SceneTree, tune: Tune, at: Vector3, metres: float) -> void:
	for mimic: Node in tree.get_nodes_in_group(MIMICS):
		if (mimic as Node3D).global_position.distance_to(at) <= metres:
			mimic.call(&"hear_tune", tune)


func learnt() -> int:
	return Game.dialogue.value(_flag("learnt"))


func ready_for() -> int:
	return maxi(Game.dialogue.value(_flag("ready")), START)


## The tune has been heard again: one step more is ready, but never two ahead of what the
## player has listened to.
func study() -> void:
	if learnt() >= ready_for():
		Game.dialogue.set_flag(_flag("ready"), mini(learnt() + 1, WHOLE))


## The player has heard version [param version] sung. Returns whether that is the first time it
## was whole.
func perform(version: int) -> bool:
	if version <= learnt():
		return false
	Game.dialogue.set_flag(_flag("learnt"), version)
	return version == WHOLE


## The pitches of version [param version].
func sung(version: int) -> PackedFloat32Array:
	if version <= START:
		return notes.slice(0, maxi(notes.size() - 1, 1))
	var out: PackedFloat32Array = notes.duplicate()
	if version == WRONG and slips_on < out.size():
		out[slips_on] = slips_to
	return out


## Seconds from note [param index] to the one after it.
func gap_after(index: int) -> float:
	return gaps[mini(index, gaps.size() - 1)] if not gaps.is_empty() else 1.0


func _flag(part: String) -> StringName:
	return StringName("tune.%s.%s" % [id, part])
