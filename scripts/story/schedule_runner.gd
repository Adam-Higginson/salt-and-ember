@tool
class_name ScheduleRunner
extends Node
## Runs an NPC's day from its [ScheduleRow] children (#326): every second it
## looks down the rows, takes the LAST one that matches (flags and time of
## day), and if that sends them somewhere new, walks to a free [ActivitySpot]
## with the row's tag, claims it, and plays its animation.
##
## Add it as a child of an NPC ([Crewmate]) beside a [GroundWalker] and a
## [CrewAnimator]: `scenes/story/npc.tscn` has it ready. A conversation with
## the player holds them where they are. If every spot with the tag is taken,
## they keep what they were doing and try again a second later.
##
## [Islander] (the home island's routine) is not run by this; the shared part is
## [ActivitySpot].

## Emitted when they've set off for a new activity (or none): the debug log's
## hook. [param spot] is null for none.
signal activity_changed(npc: Node, activity: StringName, spot: ActivitySpot)

## The person this runs: the parent, found if unset.
@export var crewmate: Crewmate
## Their walker.
@export var walker: GroundWalker
## Their animator, to play the spot's animation.
@export var animator: CrewAnimator
## Seconds between looking at the rows.
@export var check_seconds: float = 1.0

## What they're doing now, as a tag ("" for nothing).
var activity: StringName = &"":
	get:
		return _activity
## The spot they've claimed, or null.
var spot: ActivitySpot = null:
	get:
		return _spot

var _activity: StringName = &""
var _spot: ActivitySpot = null
var _check_in: float = 0.0
## The idle they had before a spot changed it, while one has.
var _baseline_idle: StringName = &""
var _idle_changed: bool = false


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	if crewmate == null:
		crewmate = get_parent() as Crewmate
	if walker != null:
		walker.arrived.connect(_on_arrived)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_check_in -= delta
	# A cutscene is directing them: the rows wait (#328).
	if _check_in > 0.0 or _is_talking() or (crewmate != null and crewmate.directed):
		return
	_check_in = check_seconds
	refresh()


## The row that applies now: the LAST one that matches, or null.
func current_row() -> ScheduleRow:
	var minutes: int = Game.clock.minutes
	var found: ScheduleRow = null
	for child: Node in get_children():
		var row: ScheduleRow = child as ScheduleRow
		if row != null and row.matches(Game.dialogue, minutes):
			found = row
	return found


## Looks at the rows and, if they send them somewhere new, sets off. Returns
## whether the activity changed.
func refresh() -> bool:
	var row: ScheduleRow = current_row()
	var wanted: StringName = row.activity if row != null else &""
	if wanted == _activity:
		return false
	var next: ActivitySpot = null
	if wanted != &"":
		next = free_spot(wanted)
		if next == null:
			return false
	if next == null and _spot != null and walker != null:
		walker.stop()
	_restore_idle()
	_release()
	_activity = wanted
	_spot = next
	if _spot != null:
		_spot.claim(self)
		if walker != null:
			walker.walk_to(_spot)
	activity_changed.emit(crewmate if crewmate != null else get_parent(), _activity, _spot)
	return true


## The nearest spot with [param tag] that's free (or already theirs), or null.
func free_spot(tag: StringName) -> ActivitySpot:
	var from: Vector3 = _position()
	var best: ActivitySpot = null
	var best_distance: float = INF
	for node: Node in get_tree().get_nodes_in_group(ActivitySpot.GROUP):
		var candidate: ActivitySpot = node as ActivitySpot
		if candidate == null or candidate.activity != tag:
			continue
		if not candidate.is_free() and candidate.occupant != self:
			continue
		var distance: float = candidate.global_position.distance_to(from)
		if distance < best_distance:
			best = candidate
			best_distance = distance
	return best


func _get_configuration_warnings() -> PackedStringArray:
	var warnings: PackedStringArray = PackedStringArray()
	var rows: int = 0
	for child: Node in get_children():
		if child is ScheduleRow:
			rows += 1
	if rows == 0:
		warnings.append("No rows: add a ScheduleRow child to give them a day.")
	if walker == null:
		warnings.append("walker is empty: they can't walk to a spot.")
	return warnings


func _release() -> void:
	if _spot != null:
		_spot.release(self)
	_spot = null


func _position() -> Vector3:
	var body: Node3D = crewmate if crewmate != null else get_parent() as Node3D
	return body.global_position if body != null else Vector3.ZERO


func _on_arrived() -> void:
	if _spot == null or animator == null or _spot.animation == &"":
		return
	if not _idle_changed:
		_baseline_idle = animator.idle_animation
		_idle_changed = true
	animator.set_idle(_spot.animation)


# Gives back the idle they had before a spot's animation.
func _restore_idle() -> void:
	if _idle_changed and animator != null:
		animator.set_idle(_baseline_idle)
	_idle_changed = false


func _is_talking() -> bool:
	var conversation: Conversation = Conversation.find(self)
	return conversation != null and conversation.is_active() \
			and conversation.partner == crewmate
