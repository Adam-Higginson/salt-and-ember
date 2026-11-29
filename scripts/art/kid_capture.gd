extends Node3D
## Photographs the kids (#278): both of them in both outfits, standing,
## walking and running, from all round, on a plain stage. Needs the art.
## Run scenes/tools/kid_capture.tscn (not headless) with
## [code]-- --out=<folder>[/code]; [code]--only=<prefix>[/code] takes only
## the shots whose names start so. Each shot is saved as kids_<name>.png.

const BOY: CharacterParts = preload("res://data/characters/kid_boy.tres")
const GIRL: CharacterParts = preload("res://data/characters/kid_girl.tres")
## Frames to wait for a pose and the camera to settle before a photograph.
const SETTLE: int = 12


## One photograph: where the camera is and looks, and how the kids stand.
class Shot:
	var name: String
	var from: Vector3
	var to: Vector3
	## An animation to hold every kid still in, and how far into it; empty
	## leaves them idling.
	var pose: StringName
	var at: float
	var fov: float
	## A hand close-up (#290): which kid (an index into the line-up), which
	## hand ("l" or "r"), where the camera sits from the hand (in the
	## world), and whether both hands hold a rod.
	var kid: int = -1
	var side: String = "l"
	var offset: Vector3 = Vector3.ZERO
	var holding: bool = false

	func _init(called: String, eye: Vector3, target: Vector3, held: StringName = &"",
			seconds: float = 0.0, angle: float = 40.0) -> void:
		name = called
		from = eye
		to = target
		pose = held
		at = seconds
		fov = angle

	## A close-up of a hand of the [param of_kid]th kid.
	static func hand(called: String, of_kid: int, hand_side: String, away: Vector3,
			held: StringName = &"", seconds: float = 0.0, rod: bool = false) -> Shot:
		var shot: Shot = Shot.new(called, Vector3.ZERO, Vector3.ZERO, held, seconds, 30.0)
		shot.kid = of_kid
		shot.side = hand_side
		shot.offset = away
		shot.holding = rod
		return shot


var _kids: Array[CharacterModel] = []
## A green sky and a flat magenta floor, so a hole in the clothes shows.
var _probe: bool = false
## Hide the bodies, leaving only the clothes.
var _no_body: bool = false
## Leave the kids in what their models were made in.
var _undressed: bool = false


func _ready() -> void:
	var out: String = "user://kids"
	var only: String = ""
	for option: String in OS.get_cmdline_user_args():
		if option.begins_with("--out="):
			out = option.trim_prefix("--out=")
		if option.begins_with("--only="):
			only = option.trim_prefix("--only=")
		if option == "--probe":
			_probe = true
		if option == "--no-body":
			_no_body = true
		if option == "--undressed":
			_undressed = true
	DirAccess.make_dir_recursive_absolute(out)
	_build_stage()
	# Left to right as the camera sees them from the front: the boy and the
	# girl every day, then the boy and the girl at sea.
	var looks: Array[CharacterParts] = [BOY, GIRL, BOY, GIRL]
	var outfits: Array[StringName] = [&"", &"", &"sea", &"sea"]
	for i: int in looks.size():
		var kid: CharacterModel = CharacterModel.new()
		kid.parts_override = looks[i]
		kid.outfit_name = outfits[i]
		kid.undressed = _undressed
		kid.position = Vector3(1.8 - 1.2 * i, 0.0, 0.0)
		add_child(kid)
		_kids.append(kid)
	var camera: Camera3D = Camera3D.new()
	add_child(camera)
	camera.make_current()
	# The kids face -Z, so the front is towards -Z.
	var shots: Array[Shot] = [
		Shot.new("lineup_front", Vector3(0.0, 0.95, -4.4), Vector3(0.0, 0.75, 0.0)),
		Shot.new("lineup_back", Vector3(0.0, 0.95, 4.4), Vector3(0.0, 0.75, 0.0)),
		Shot.new("lineup_quarter", Vector3(-2.6, 1.2, -3.6), Vector3(0.0, 0.75, 0.0)),
		Shot.new("lineup_side", Vector3(-5.0, 0.95, -0.4), Vector3(0.0, 0.75, 0.0)),
		Shot.new("lineup_walk", Vector3(-2.6, 1.2, -3.6), Vector3(0.0, 0.75, 0.0), &"Walk", 0.3),
		Shot.new("lineup_run", Vector3(-2.6, 1.2, -3.6), Vector3(0.0, 0.75, 0.0), &"Jog_Fwd", 0.2),
		Shot.new("lineup_run_side", Vector3(-5.0, 0.95, -0.4), Vector3(0.0, 0.75, 0.0), &"Jog_Fwd",
				0.45),
		Shot.new("faces", Vector3(0.0, 1.3, -2.6), Vector3(0.0, 1.25, 0.0), &"", 0.0, 34.0),
		Shot.new("close_boy", Vector3(1.8, 0.9, -2.0), Vector3(1.8, 0.75, 0.0), &"", 0.0, 40.0),
		Shot.new("close_girl", Vector3(0.6, 0.9, -2.0), Vector3(0.6, 0.75, 0.0), &"", 0.0, 40.0),
		Shot.new("close_boy_sea", Vector3(-0.6, 0.9, -2.0), Vector3(-0.6, 0.75, 0.0), &"", 0.0,
				40.0),
		Shot.new("close_girl_sea_back", Vector3(-1.8, 0.9, 2.0), Vector3(-1.8, 0.75, 0.0), &"",
				0.0, 40.0),
		Shot.new("lineup_slash", Vector3(-2.6, 1.2, -3.6), Vector3(0.0, 0.75, 0.0),
				&"Sword_Regular_A", 0.25),
		Shot.new("lineup_roll", Vector3(-5.0, 0.95, -0.4), Vector3(0.0, 0.6, 0.0), &"Roll", 0.5),
		Shot.new("lineup_shield", Vector3(-2.6, 1.2, -3.6), Vector3(0.0, 0.75, 0.0),
				&"Idle_Shield", 0.4),
		Shot.new("lineup_sitting", Vector3(-2.6, 1.2, -3.6), Vector3(0.0, 0.6, 0.0),
				&"Sitting_Idle", 0.4),
		# The girl at sea from behind, close: her braid against the coat.
		Shot.new("braid_idle", Vector3(-2.8, 1.3, 1.0), Vector3(-1.8, 1.1, 0.0), &"", 0.0, 34.0),
		Shot.new("braid_run", Vector3(-2.8, 1.3, 1.0), Vector3(-1.8, 1.05, 0.0), &"Jog_Fwd",
				0.45, 34.0),
		Shot.new("braid_slash", Vector3(-2.8, 1.3, 1.0), Vector3(-1.8, 1.05, 0.0),
				&"Sword_Regular_A", 0.25, 34.0),
		Shot.new("braid_back", Vector3(-1.8, 1.35, 1.4), Vector3(-1.8, 1.1, 0.0), &"Walk", 0.3,
				34.0),
	]
	# Hands, close: at rest, round a rod (as the rowing does with an oar's
	# handle), and in a pack's clips.
	for who: int in [0, 1, 2]:
		for hand_side: String in ["l", "r"]:
			var tag: String = "hands_%d%s" % [who, hand_side]
			var out_to: float = -0.45 if hand_side == "l" else 0.45
			shots.append(Shot.hand(tag + "_relaxed", who, hand_side, Vector3(out_to, 0.1, -0.45)))
			shots.append(Shot.hand(tag + "_grip", who, hand_side, Vector3(out_to, 0.25, -0.4),
					&"", 0.0, true))
			shots.append(Shot.hand(tag + "_sword", who, hand_side, Vector3(out_to, 0.1, -0.5),
					&"Sword_Regular_A", 0.25))
			shots.append(Shot.hand(tag + "_harvest", who, hand_side, Vector3(out_to, 0.1, -0.5),
					&"Farm_Harvest", 0.4))
	var rods: Array[Node3D] = []
	for frame: int in 30:
		await get_tree().process_frame
	for shot: Shot in shots:
		if not only.is_empty() and not shot.name.begins_with(only):
			continue
		for rod: Node3D in rods:
			rod.queue_free()
		rods.clear()
		for kid: CharacterModel in _kids:
			kid.grip = 0.0
			kid.set_process(true)
			if _no_body and kid.skeleton != null:
				for child: Node in kid.skeleton.get_children():
					if child is MeshInstance3D and not String(child.name).begins_with("Outfit_"):
						(child as MeshInstance3D).visible = false
			if shot.pose.is_empty():
				kid.play(CharacterModel.Pose.WALK)
				kid.play(CharacterModel.Pose.IDLE)
			else:
				kid.hold(shot.pose, shot.at)
		if shot.kid >= 0:
			var who: CharacterModel = _kids[shot.kid]
			if shot.holding:
				rods = _hold_rods(who)
			for frame: int in SETTLE:
				await get_tree().process_frame
			var hand: Node3D = who.left_hand if shot.side == "l" else who.right_hand
			var knuckles: Vector3 = hand.global_position
			shot.from = knuckles + shot.offset
			shot.to = knuckles
		camera.fov = shot.fov
		camera.position = shot.from
		camera.look_at(shot.to)
		for frame: int in SETTLE:
			await get_tree().process_frame
		var picture: Image = get_viewport().get_texture().get_image()
		picture.save_png("%s/kids_%s.png" % [out, shot.name])
	get_tree().quit()


# Puts a rod across in front of [param kid], at hand height, for both hands to
# hold (grip 1 reaches for it, as at an oar), and returns what it made.
func _hold_rods(kid: CharacterModel) -> Array[Node3D]:
	var made: Array[Node3D] = []
	var bar: MeshInstance3D = MeshInstance3D.new()
	var rod: CylinderMesh = CylinderMesh.new()
	rod.top_radius = 0.018
	rod.bottom_radius = 0.018
	rod.height = 0.8
	bar.mesh = rod
	bar.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	add_child(bar)
	bar.global_position = kid.global_position + Vector3(0.0, 0.95, -0.4)
	made.append(bar)
	for side: int in 2:
		var spot: Node3D = Node3D.new()
		add_child(spot)
		spot.global_position = bar.global_position + Vector3(0.16 if side == 1 else -0.16, 0, 0)
		made.append(spot)
		if side == 0:
			kid.grip_left = spot
		else:
			kid.grip_right = spot
	kid.grip = 1.0
	return made


# A floor, a sky and a warm key light.
func _build_stage() -> void:
	var world: WorldEnvironment = WorldEnvironment.new()
	var environment: Environment = Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.0, 1.0, 0.0) if _probe else Color(0.62, 0.66, 0.7)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.75, 0.78, 0.85)
	environment.ambient_light_energy = 0.6
	world.environment = environment
	add_child(world)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40.0, -150.0, 0.0)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	add_child(sun)
	var floor_mesh: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(20.0, 20.0)
	floor_mesh.mesh = plane
	var paint: StandardMaterial3D = StandardMaterial3D.new()
	paint.albedo_color = Color(1.0, 0.0, 1.0) if _probe else Color(0.55, 0.5, 0.44)
	if _probe:
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	floor_mesh.material_override = paint
	add_child(floor_mesh)
