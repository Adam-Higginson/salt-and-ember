class_name HomeWalkSuite
extends GameTestSuite
## What the home walk suites share: the real island, with the title and the
## walk ashore hurried along, fresh for every test.
##
## They are separate suites so CI can run them side by side (#857).

const SCENE: String = "res://scenes/prototype/intro/home_waters.tscn"
# What the errand's stages before the boat wait for, in the quest's own words.
const ROUND: Array[StringName] = [&"home_at_nells", &"home_asked", &"home_fish", &"home_herbs",
		&"home_chain", &"home_bells", &"home_stew"]

var _runner: GdUnitSceneRunner = null
var _world: HomeWaters = null
var _walk: HomeWalk = null

var _stages_before_test: Array[QuestStage] = []
var _unticked_in_test: Array[Quest] = []


func before_test() -> void:
	var root: HomeWaters = (load(SCENE) as PackedScene).instantiate() as HomeWaters
	root.title.enabled = true
	root.title.settle_seconds = 0.1
	root.title.pullback_seconds = 0.4
	root.title.lettering_fade = 0.05
	var walk: HomeWalk = root.get_node(^"Walk") as HomeWalk
	walk.boarding_seconds = 0.3
	walk.hold_seconds = 0.5
	# The lantern's talk over the view has its own test; the rest don't wait for it.
	walk.view_talk = &""
	walk.hand_over_seconds = 0.3
	walk.wake_seconds = 0.2
	auto_free(root)
	_runner = scene_runner(root)
	hold_islanders_still(root)
	_world = root
	_walk = root.get_node(^"Walk") as HomeWalk
	_clear_the_round()


func after_test() -> void:
	for quest: Quest in _unticked_in_test:
		quest.holds_the_boat = true
	_unticked_in_test = []
	if not _stages_before_test.is_empty():
		(Game.quests.find(&"home_errand") as Quest).stages = _stages_before_test
		_stages_before_test = []
	Game.set_look(PlayerLook.Body.BOY)
	_clear_the_round()


func _clear_the_round() -> void:
	Game.dialogue.reset()


# Runs the title to the end: a button, the choice, the pull-back, the held
# view, and the swing into your own camera.
func _walk_ashore() -> void:
	_world.title.press()
	_world.title.choice.choose(PlayerLook.Body.BOY)
	await wait_for_signal(_walk.came_ashore, 8.0)
	await physics_ticks(_runner, 2)


func _do_the_round() -> void:
	for flag: StringName in ROUND:
		Game.dialogue.set_flag(flag)
