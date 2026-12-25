class_name SideJob
extends Node
## One optional job somebody on the island will pay you for (#300). Put one in
## the scene for each job, with its [member id], what it [member pays] and the
## item it [member takes_item] back. Nothing about any one job lives here, so
## a later island adds its jobs as more of these, plus a few lines of dialogue.
##
## A job's state is one saved flag, [code]job_<id>[/code], so a script can ask
## about it ([code]? job_crabs == 2[/code]) and the save keeps it:
## [codeblock]
## 0 NEW     nobody's asked you yet (or you haven't taken it)
## 1 TAKEN   you know what's wanted
## 2 DONE    what was wanted is done and the giver owes you
## 3 PAID    paid; it never pays twice
## [/codeblock]
## A job can be done before it's taken (you find the toy boat first).
##
## The giver's script says [code]set job_crabs = 1[/code] to give the job and
## the cue [code]@pay crabs[/code] when they pay (see [JobCues]); the things in
## the world ([Haul], [CrabPots]) call [method finish].

## Emitted when the job's state changes.
signal state_changed(state: State)
## Emitted when the job pays out.
signal paid(coins: int)

## The group every job is in, so cues and props can find one by its id.
const GROUP: StringName = &"side_jobs"

enum State { NEW, TAKEN, DONE, PAID }

## The job's name as scripts write it: [code]crabs[/code].
@export var id: StringName = &""
## What it pays, in coins.
@export var pays: int = 2
## An item the giver takes from your hands when it pays: its id, or empty.
@export var takes_item: StringName = &""

## What conversations remember. Tests set their own; otherwise
## [code]Game.dialogue[/code].
var dialogue: DialogueState = null
## The purse. Tests set their own; otherwise [code]Game.pockets[/code].
var pockets: Pockets = null


func _ready() -> void:
	add_to_group(GROUP)
	_use_the_game_unless_given()


## The flag the job's state is kept in.
func flag() -> StringName:
	return StringName("job_%s" % id)


## Where the job is now.
func state() -> State:
	_use_the_game_unless_given()
	var value: int = dialogue.value(flag())
	return clampi(value, State.NEW, State.PAID) as State


## Whether what's wanted is done and not yet paid.
func is_owed() -> bool:
	return state() == State.DONE


## The giver gives it to you. Only a new job can be taken.
func take() -> void:
	if state() == State.NEW:
		_write(State.TAKEN)


## What was wanted is done. Does nothing once the job's done or paid.
func finish() -> void:
	if state() == State.NEW or state() == State.TAKEN:
		_write(State.DONE)


## Pays the coins, once, if the job's done. Returns what was paid (0 if
## nothing was owed).
func pay() -> int:
	if not is_owed():
		return 0
	_write(State.PAID)
	pockets.earn(pays)
	paid.emit(pays)
	return pays


## The job with [param job_id] in [param tree], or null.
static func find(tree: SceneTree, job_id: StringName) -> SideJob:
	for node: Node in tree.get_nodes_in_group(GROUP):
		var job: SideJob = node as SideJob
		if job != null and job.id == job_id:
			return job
	return null


func _use_the_game_unless_given() -> void:
	if dialogue == null:
		dialogue = Game.dialogue
	if pockets == null:
		pockets = Game.pockets


func _write(next: State) -> void:
	dialogue.set_flag(flag(), next)
	state_changed.emit(next)
