class_name ClawshotIsland
extends HomeWaters
## The home island for free play with the chain launchers, and nothing else to do. It is
## the real island with its people, animals and side jobs. No voyage is chosen, so
## nothing here is saved. Open home_waters_clawshots.tscn and press F6.

## Where you begin, and what you're looking at.
const STARTS: Dictionary[StringName, Vector3] = {
	&"cottage": Vector3(-15.9, 14.4, 34.2),
	&"summit": Vector3(13.2, 31.2, 78.5),
	&"bell_stair": Vector3(0.5, 26.6, 43.4),
	&"jetty": Vector3(38.2, 1.05, 5.1),
}
const VIEWS: Dictionary[StringName, Vector3] = {
	&"cottage": Vector3(-7.7, 19.0, 36.0),
	&"summit": Vector3(8.2, 41.0, 80.0),
	&"bell_stair": Vector3(2.2, 32.0, 52.0),
	&"jetty": Vector3(32.7, 3.0, 16.6),
}

@export_enum("cottage", "summit", "bell_stair", "jetty") var start_at: String = "cottage"
@export var longer_chain: bool = false


func _enter_tree() -> void:
	var preset: BeatPreset = BeatPreset.new()
	preset.home_entry = BeatPreset.HomeEntry.ASHORE
	# Past the guided opening and before cooking, so nobody asks for anything.
	preset.flags = {
		&"home_shown_way": 1, &"home_journal_asked": 1, &"home_first_watch": 1,
		&"home_at_nells": 1, &"home_cottage_visit": 1, &"home_family_supper": 1,
		&"home_bees_told": 1, &"home_journal": 1, &"home_island_map": 1,
		&"home_roll_read": 1, &"home_beacon_lit": 1,
		Grapple.TOOL.owned_flag: 1, NetFishing.TOOL.owned_flag: 1,
	}
	if longer_chain:
		preset.flags[Grapple.LONG_CHAIN] = 1
	BeatStarter.prepare(preset, self, Game.dialogue, Game.quests)
	walk.first_watch = true
	walk.hand_over_seconds = 0.0
	title.exit_fade_seconds = 0.0
	super._enter_tree()


func _ready() -> void:
	super._ready()
	get_node(^"ClemComesAlong").set_physics_process(false)
	LentTool.take_up(walk.player, Grapple.TOOL)
	begin_at(StringName(start_at))
	_let_claws_pull.call_deferred()


# The island's own things, given to a claw to pull about. Only here: the island in the
# story keeps its barrels where they are.
func _let_claws_pull() -> void:
	for node: Node in find_children("Barrel_*", "StaticBody3D", true, false):
		LooseThing.from(node as StaticBody3D, 0.4)
	var tower: BellTower = get_tree().get_first_node_in_group(BellTower.GROUP) as BellTower
	if tower != null:
		ClawBells.on(tower)
	for mill: Node in get_tree().get_nodes_in_group(&"watermill"):
		var wheel: Node3D = mill.get_node_or_null(^"Wheel") as Node3D
		if wheel != null:
			ClawWheel.on(wheel, Vector3.RIGHT, 1.5)


# Nobody is sending you anywhere, so no note says where to go next. The note is made
# some while after the island is.
func _process(delta: float) -> void:
	super._process(delta)
	for slip: Node in walk.hud.get_children():
		if slip is ObjectiveSlip:
			(slip as ObjectiveSlip).scale = Vector2.ZERO


## Puts the player at one of [constant STARTS], standing still.
func begin_at(place: StringName) -> void:
	stand(STARTS[place], VIEWS[place])


func stand(at: Vector3, looking_at: Vector3) -> void:
	var hero: Player3D = walk.player
	hero.global_position = at
	hero.velocity = Vector3.ZERO
	hero.reset_motion()
	hero.face_towards(looking_at)
	hero.camera_rig.look_along((looking_at - at).slide(Vector3.UP).normalized())
	hero.reset_physics_interpolation()
