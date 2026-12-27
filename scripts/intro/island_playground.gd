extends HomeWaters
## F6-only free play. Use the real island, including its inhabitants, grip
## placement, shore guard and optional jobs. No voyage is selected or saved.

const MillRun = preload("res://scripts/intro/mill_run.gd")
const FirstWatch = preload("res://scripts/intro/first_watch.gd")
const STARTS: Array[Vector3] = [
	Vector3(-15.9, 14.4, 34.2), Vector3(0.5, 26.6, 43.4),
	Vector3(13.2, 31.2, 78.5), Vector3(38.2, 1.05, 5.1),
]
const RINGS: Array[NodePath] = [
	^"Launchers/Grips/AboveTheMill", ^"Launchers/Grips/OnTheStair",
	^"Launchers/Grips/BackToTheSummit", ^"SideJobs/RockRing",
]

## Switch off for the previous playground with the same movement and starts.
@export var mill_circuit: bool = true
## Each start faces a ring in reach of the ordinary chain.
@export_enum("Mill", "Bell stair", "Summit ridge", "Jetty") var start_at: int = 0
## Switch off to compare the original landing against this shelf clear of the cliff.
@export var clear_mill_landing: bool = true
@export var longer_chain: bool = false
## Multipliers on the current game defaults. Leave at one for the baseline.
@export_range(0.5, 1.5, 0.05) var run_scale: float = 1.0
@export_range(0.5, 1.5, 0.05) var sprint_scale: float = 1.0
@export_range(0.5, 1.5, 0.05) var jump_scale: float = 1.0


func _enter_tree() -> void:
	var preset: BeatPreset = BeatPreset.new()
	preset.home_entry = BeatPreset.HomeEntry.ASHORE
	# Past the opening guides, before cooking. Leave the ingredients unfound
	# and skip the guided tour, even after visiting Nell.
	preset.flags = {
		&"home_shown_way": 1, &"home_journal_asked": 1,
		&"home_first_watch": 1, &"home_at_nells": 1, &"home_cottage_visit": 1,
		&"home_family_supper": 1, &"home_bees_told": 1, &"home_journal": 1,
		&"home_island_map": 1, &"home_roll_read": 1, &"home_beacon_lit": 1,
		Grapple.TOOL.owned_flag: 1, NetFishing.TOOL.owned_flag: 1,
	}
	if longer_chain:
		preset.flags[Grapple.LONG_CHAIN] = 1
	BeatStarter.prepare(preset, self, Game.dialogue, Game.quests)
	walk.first_watch = true
	walk.hand_over_seconds = 0.0
	title.exit_fade_seconds = 0.0
	(get_node(^"Islanders/FirstWatch") as FirstWatch).show_objective = false
	super._enter_tree()


func _ready() -> void:
	super._ready()
	get_node(^"ClemComesAlong").set_physics_process(false)
	if clear_mill_landing:
		# The usual pull grazes the cliff and leaves you sliding down it.
		var shelf: Marker3D = $Launchers/Grips/AboveTheMill/Landing
		shelf.global_position += Vector3(-1.0, 0.0, -1.6)
	var hero: Player3D = walk.player
	hero.speed *= run_scale
	hero.sprint_factor *= sprint_scale
	hero.jump_height *= jump_scale
	var grip: Grip = get_node(RINGS[start_at]) as Grip
	var at: Vector3 = STARTS[start_at]
	hero.global_position = at
	hero.velocity = Vector3.ZERO
	hero.face_towards(grip.ring())
	hero.camera_rig.look_along((grip.ring() - at).slide(Vector3.UP).normalized())
	hero.reset_physics_interpolation()
	LentTool.take_up(hero, Grapple.TOOL)
	if mill_circuit:
		var course: MillRun = MillRun.new()
		course.name = "MillRun"
		course.player = hero
		add_child(course)
