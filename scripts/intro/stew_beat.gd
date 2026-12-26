class_name StewBeat
extends Node
## The stew at the jetty cottage (#299), the last errand of the evening at
## home. Once you have the fish and the herbs ([constant FISH_FLAG] and
## [constant HERBS_FLAG], set by the errand, #297) and the sundown bells have
## rung ([constant BELLS_FLAG], your cue to go home), the cottage door lets
## you in. Inside is your twin's kitchen (a small room of its own, out of sight
## from the island). The beat then runs in order:
## [br]- [b]HAND_OVER:[/b] your twin takes the fish and herbs ([code]home_stew_hand.dlg[/code]);
## [br]- [b]FILLET:[/b] the fish is on their board, their knife on your toolbar,
## and you fillet it once on the existing chop meter (the three cuts of
## [code]fillet_herring[/code], one chop-mode session). Any cut counts: nothing
## is graded here;
## [br]- [b]HERBS:[/b] the herbs are in your hands, and you put them in their pot;
## [br]- [b]DONE_TALK:[/b] your twin takes over ([code]home_stew_done.dlg[/code]:
## "Go on, I've got the salt to argue with. Back by supper.") and sets [constant STEW_FLAG],
## the flag [HomeWalk] waits for. Your hands are emptied (the dish, the fish
## and the knife all stay at home) and you're back on the doorstep.
## As you get into the boat, your twin waves from the door.
##
## It's a taste, not the tutorial: the lantern's soup aboard stays the real
## cooking lesson. So nothing fails and nothing is judged.
##
## Everything it moves is given to it as exports, and the steps are public
## functions, so a test can run the beat without the fades.

## Emitted whenever the beat moves on.
signal phase_changed(phase: Phase)
## Emitted once, when you're back on the doorstep with the stew made.
signal finished

## Where the beat is up to.
enum Phase {
	## The fish and herbs aren't both in hand yet; the door stays shut.
	WAITING,
	## You have them: the door will let you in.
	READY,
	## In the kitchen, handing them over.
	HAND_OVER,
	## Filleting the fish on the board.
	FILLET,
	## Putting the herbs in the pot.
	HERBS,
	## Your twin's last words.
	DONE_TALK,
	## Made. The door is shut for good.
	DONE,
}

## The flags the errand sets (the same names [HomeWalk] gates the boat on).
const FISH_FLAG: StringName = &"home_fish"
const HERBS_FLAG: StringName = &"home_herbs"
## The sundown bells' flag ([HomeErrand]): the stew waits for them.
const BELLS_FLAG: StringName = &"home_bells"
## The flag this beat sets when it's done.
const STEW_FLAG: StringName = &"home_stew"
## The talks, files in data/dialogue.
const HAND_TALK: StringName = &"home_stew_hand"
const DONE_TALK: StringName = &"home_stew_done"
## What the board's fish becomes.
const FILLET_ID: StringName = &"herring_fillet"
## How long to wait for the knife to come out of the fish before going on,
## at most, in seconds (chop mode lingers a moment after the last cut).
const SETTLE_SECONDS: float = 1.5

## You.
@export var player: Player3D
## The cottage door, outside: Interact to go in once it's time.
@export var door: Interactable3D
## Where you stand in the kitchen on coming in (faces its -Z).
@export var inside: Marker3D
## Where you stand on the doorstep when you come out (faces its -Z).
@export var outside: Marker3D
## The chopping board, in the kitchen: the fish goes on it.
@export var board: Counter3D
## The counter with the pot on it: the herbs go in.
@export var pot: Counter3D
## Your twin in the kitchen, and the one at the door outside. Only one is
## about at a time.
@export var kitchen_twin: Crewmate
@export var porch_twin: Crewmate
## The animator of your twin at the door, for the wave.
@export var porch_animator: CrewAnimator
## The world's conversation engine.
@export var conversation: Conversation
## The screen fade for going in and out. Without one the move is instant.
@export var fade: ScreenFade
## The walk ashore, whose boat you row out in. Without one, no wave.
@export var walk: HomeWalk
## Your twin's knife, lent for the fillet.
@export var knife: HandTool
## The fish on the board, and the herbs in your hands.
@export var fish: Item
@export var herbs: Item
## What your twin does at the door as you row off. The animation packs have
## no wave, so a gesturing idle stands in.
@export var wave_animation: StringName = &"Idle_Talking_Loop"
## How long each fade takes, in seconds.
@export var fade_seconds: float = 0.6
## Starts the beat as if the errand was done (sets both flags), for trying it
## without #297: tick it in the editor.
@export var debug_start: bool = false

## Where it's up to.
var phase: Phase = Phase.WAITING:
	get:
		return _phase

var _phase: Phase = Phase.WAITING
var _wired: bool = false
var _set_aside: Array[ItemInstance] = []


func _ready() -> void:
	if debug_start:
		Game.dialogue.set_flag(&"home_asked")
		Game.dialogue.set_flag(FISH_FLAG)
		Game.dialogue.set_flag(HERBS_FLAG)
		Game.dialogue.set_flag(BELLS_FLAG)
	if door != null:
		door.interacted.connect(func(_who: Player3D) -> void: enter())
		door.describe_interact = func(_who: Player3D) -> String: return prompt()
	if conversation != null:
		conversation.ended.connect(_on_talk_ended)
	Game.dialogue.flag_changed.connect(_on_flag_changed)
	if kitchen_twin != null:
		kitchen_twin.set_present(false)
	# The counters make their slots when they're ready, which may be after us.
	_wire.call_deferred()
	_refresh()


func _exit_tree() -> void:
	if Game.dialogue.flag_changed.is_connected(_on_flag_changed):
		Game.dialogue.flag_changed.disconnect(_on_flag_changed)


## What Interact on the door would do, for the HUD: "" while it's shut.
func prompt() -> String:
	return "Go in to your twin" if _phase == Phase.READY else ""


## Whether the fish and herbs are both in hand and the sundown bells have
## rung (their flags are set).
func has_everything() -> bool:
	if Game.dialogue.is_set(&"home_first_watch") and not Game.dialogue.is_set(&"home_reported"):
		return false
	return Game.dialogue.is_set(FISH_FLAG) and Game.dialogue.is_set(HERBS_FLAG) \
			and Game.dialogue.is_set(BELLS_FLAG)


## Goes in to the kitchen: the screen fades, you stand at the board and your
## twin takes the fish and herbs. Does nothing unless it's time ([constant
## Phase.READY]).
func enter() -> void:
	if _phase != Phase.READY:
		return
	# Unload the basket before borrowing the knife. Even a full toolbar
	# leaves space for both cooking steps. Keep each actual job item.
	for item: ItemInstance in player.toolbar.get_items():
		if item.item.id not in [&"herring", &"thyme", &"parsley"]:
			_set_aside.append(item)
	empty_hands()
	_set_phase(Phase.HAND_OVER)
	player.controls_enabled = false
	await _cover()
	porch_twin.set_present(false)
	kitchen_twin.set_present(true)
	Island.stand_at(player, inside)
	kitchen_twin.face_towards(player.global_position)
	await _uncover()
	if conversation == null or not conversation.begin(HAND_TALK, player, kitchen_twin):
		player.controls_enabled = true
		begin_fillet()


## Puts the fish on the board and your twin's knife in your hand: the fillet
## begins. (Run when the hand-over talk is over.)
func begin_fillet() -> void:
	if _phase != Phase.HAND_OVER:
		return
	_set_phase(Phase.FILLET)
	var on_board: ItemInstance = board.slot.get_item()
	if on_board != null and on_board.is_vessel():
		on_board.contents.add_item(ItemInstance.new(fish))
	player.toolbar.add_tool(knife)


## The fish is filleted: the herbs are in your hands, for the pot. (Run once
## the knife is out of the fish.)
func begin_herbs() -> void:
	if _phase != Phase.FILLET:
		return
	_set_phase(Phase.HERBS)
	if not player.toolbar.add(ItemInstance.new(herbs)):
		# The beat needs the herbs in hand to finish, so a failed add is worth shouting about
		# (found while investigating #455, withdrawn).
		push_error("StewBeat: no free toolbar slot for the pot herbs")
	_say("Herbs in the pot, then.")


## The herbs are in the pot: your twin's last words, then it's over.
func begin_done_talk() -> void:
	if _phase != Phase.HERBS:
		return
	_set_phase(Phase.DONE_TALK)
	if conversation == null or not conversation.begin(DONE_TALK, player, kitchen_twin):
		finish()


## Your twin has taken over: the flag is set, your hands are emptied and you
## step back out to the doorstep.
func finish() -> void:
	if _phase != Phase.DONE_TALK:
		return
	Game.dialogue.set_flag(STEW_FLAG)
	empty_hands()
	for item: ItemInstance in _set_aside:
		player.toolbar.add(item)
	_set_aside.clear()
	player.controls_enabled = false
	await _cover()
	kitchen_twin.set_present(false)
	porch_twin.set_present(true)
	Island.stand_at(player, outside)
	porch_twin.face_towards(player.global_position)
	player.controls_enabled = true
	await _uncover()
	_set_phase(Phase.DONE)
	finished.emit()


## Empties the toolbar, tools and food: nothing from the stew goes with you.
## (Pockets are another matter: the purse and the shell aren't on it.)
func empty_hands() -> void:
	for slot: int in Toolbar.SLOT_COUNT:
		while player.toolbar.take_item(slot) != null:
			pass
		player.toolbar.set_tool(slot, null)


## Your twin waves from the door, if the stew is made.
func wave() -> void:
	if _phase != Phase.DONE or porch_twin == null:
		return
	if walk != null and walk.boat != null:
		porch_twin.face_towards(walk.boat.global_position)
	if porch_animator != null:
		porch_animator.set_idle(wave_animation)


# Connects what needs the counters' slots, once they exist.
func _wire() -> void:
	if _wired or board == null or pot == null or board.slot == null or pot.slot == null:
		return
	_wired = true
	board.slot.food_made.connect(_on_food_made)
	pot.slot.changed.connect(_on_pot_changed)
	if walk != null:
		walk.boarding_begun.connect(wave)


func _on_flag_changed(flag: StringName, _value: int) -> void:
	if flag == FISH_FLAG or flag == HERBS_FLAG or flag == BELLS_FLAG or flag == STEW_FLAG \
			or flag == &"home_reported":
		_refresh()


# Works out whether the door should open from the flags, while the beat
# hasn't begun (or has been done, on a game loaded after it).
func _refresh() -> void:
	if _phase == Phase.WAITING or _phase == Phase.READY:
		if Game.dialogue.is_set(STEW_FLAG):
			_set_phase(Phase.DONE)
		else:
			_set_phase(Phase.READY if has_everything() else Phase.WAITING)


func _on_talk_ended(tree_id: StringName) -> void:
	if tree_id == HAND_TALK:
		begin_fillet()
	elif tree_id == DONE_TALK:
		finish()


func _on_food_made(result: ItemInstance) -> void:
	if _phase != Phase.FILLET or result.item.id != FILLET_ID:
		return
	# Chop mode lingers a moment after the last cut: wait for it to let go.
	var waited: float = 0.0
	while board.is_chopping() and waited < SETTLE_SECONDS and is_inside_tree():
		await get_tree().process_frame
		waited += get_process_delta_time()
	begin_herbs()


func _on_pot_changed() -> void:
	if _phase != Phase.HERBS:
		return
	var in_pot: ItemInstance = pot.slot.get_item()
	if in_pot == null or not in_pot.is_vessel():
		return
	for food: ItemInstance in in_pot.contents.get_contents():
		if food.item == herbs:
			begin_done_talk()
			return


func _set_phase(to: Phase) -> void:
	if _phase == to and to != Phase.WAITING:
		return
	_phase = to
	if door != null:
		door.enabled = to == Phase.READY
	phase_changed.emit(to)


func _say(words: String) -> void:
	if kitchen_twin != null and kitchen_twin.head != null:
		kitchen_twin.head.say(words)


func _cover() -> void:
	if fade != null:
		await fade.fade_out(fade_seconds)


func _uncover() -> void:
	if fade != null:
		await fade.fade_in(fade_seconds)
