@tool
class_name CharacterModel
extends Node3D
## The player's body: a Quaternius character put together from pack files
## and animated, standing in for the greybox capsule when the files are there.
## Or, when the look has one ([member CharacterParts.whole]), a whole Meshy
## character in its outfit, playing its own clips ([method _build_whole]).
##
## Which character depends on who the player is ([member GameState.look]):
## [member boy] or [member girl], each a [CharacterParts] list of files. They
## all share one humanoid skeleton, so this
## - loads the outfit, which brings the skeleton,
## - adds the head (cut off a base character's body, as the outfits want),
##   the hair and the eyebrows onto that same skeleton,
## - copies the animations from the [member animation_files] onto it
##   (rotations only, so the animation library's mannequin doesn't stretch our
##   proportions), and
## - makes them younger: a bigger head on a shorter body.
## Then each frame it picks what to play from what the player is doing: idle,
## walk, charge or parry ([method pose_for]). A cut of the knife plays as a
## one-off action ([method act]): its stretch of its animation, sped up to fit
## the cut, then its recovery if nothing else follows.
##
## The files live in the gitignored assets/third_party/. If any are missing
## (a fresh clone, CI), the [member stand_ins] stay and nothing else changes:
## gameplay never depends on the model. The look is rebuilt if it changes.

## Emitted after the model is built or taken down. [param shown] says
## whether the character is showing (true) or the greybox is (false).
signal dressed(shown: bool)
## Hand props that stay level can now use the final animated wrist.
signal hands_placed
## Emitted when a whole character's skeleton is wired up (built, or made
## again by a new outfit): what adds its own modifiers to [member skeleton]
## adds them again then ([RowingRig]).
signal rigged

## What the player can be doing, each with its own animation.
enum Pose {
	IDLE,
	WALK,
	## A cut of the knife (each cut names its own animation).
	STRIKE,
	PARRY,
	## Holding the knife ready while a fillet charges.
	CHARGE,
	## Coming back to rest after the last cut of a chain.
	RECOVER,
	## A sidehop, backflip or roll.
	DODGE,
	JUMP,
	## Taking a blow, or thrown by one.
	HURT,
}

## The toe joints, which the feet are planted by.
const TOE_BONES: PackedStringArray = ["ball_l", "ball_r"]
## The bones the head is cut from the base character's body by.
const HEAD_BONES: PackedStringArray = ["Head", "neck_01"]
## Bones whose position the animations may move (the whole body's sway and
## bob). Every other bone only turns, keeping our proportions.
const MOVING_BONES: PackedStringArray = ["root", "pelvis"]
const GroundedFeet: GDScript = preload("res://scripts/art/grounded_feet.gd")
const StairFeet = preload("res://scripts/art/stair_feet.gd")
## How a whole character's hand bone is scaled holding something (it has
## no finger bones to curl): shorter along the fingers and a little broader,
## it reads as a fist.
const GRIP_FIST: Vector3 = Vector3(1.08, 0.85, 1.08)
## How far a whole character's hand bends down at the wrist round a handle,
## in radians, the fingers draped round its far side (see [member ArmReach.wrist_curl]).
const GRIP_CURL: float = 0.9
## The animation library's name on the [AnimationPlayer].
const LIBRARY: StringName = &"moves"
## Our own hand-made moves with contacts solved to the point (tools/anim/story_clips.py),
## for whole characters. Named with it in front: story/Door_Open.
const STORY_LIBRARY: StringName = &"story"
const STORY_MOVES: AnimationLibrary = preload("res://data/art/story_moves.tres")
## Story moves whose legs only stand: the boots still find the ground under each.
const STOOD_CLIPS: Array[StringName] = [&"story/Lamp_Show", &"story/Lamp_Wait"]
## The still pose held while holding something up, made from a moment of
## [member hold_up_animation] (see [method still_of]).
const HOLD_UP_STILL: StringName = &"Hold_Up_Still"
## The whole character's (Meshy's) name for each bone this script and its
## helpers ask for by the packs' names.
const WHOLE_BONES: Dictionary[String, String] = {
	"ball_l": "LeftToeBase", "ball_r": "RightToeBase",
	"hand_l": "LeftHand", "hand_r": "RightHand",
	"lowerarm_l": "LeftForeArm", "lowerarm_r": "RightForeArm",
	"upperarm_l": "LeftArm", "upperarm_r": "RightArm",
	"clavicle_l": "LeftShoulder", "clavicle_r": "RightShoulder",
	"pelvis": "Hips",
	"spine_01": "Spine02", "spine_02": "Spine01", "spine_03": "Spine", "neck_01": "neck",
	"thigh_l": "LeftUpLeg", "thigh_r": "RightUpLeg",
	"calf_l": "LeftLeg", "calf_r": "RightLeg",
	"foot_l": "LeftFoot", "foot_r": "RightFoot",
}
## The same bones by the humanoid's names (Godot's SkeletonProfileHumanoid):
## a whole character retargeted on import has these (the kids, #278).
const PROFILE_BONES: Dictionary[String, String] = {
	"ball_l": "LeftToes", "ball_r": "RightToes",
	"hand_l": "LeftHand", "hand_r": "RightHand",
	"lowerarm_l": "LeftLowerArm", "lowerarm_r": "RightLowerArm",
	"upperarm_l": "LeftUpperArm", "upperarm_r": "RightUpperArm",
	"clavicle_l": "LeftShoulder", "clavicle_r": "RightShoulder",
	"pelvis": "Hips",
	"spine_01": "Spine", "spine_02": "Chest", "spine_03": "UpperChest", "neck_01": "Neck",
	"thigh_l": "LeftUpperLeg", "thigh_r": "RightUpperLeg",
	"calf_l": "LeftLowerLeg", "calf_r": "RightLowerLeg",
	"foot_l": "LeftFoot", "foot_r": "RightFoot",
}
## The finger bones of a whole character that has them (the kids' rigs have
## them added, #290), by the packs' names for them: the humanoid's names.
const PROFILE_FINGERS: Dictionary[String, String] = {
	"index_01_l": "LeftIndexProximal", "index_02_l": "LeftIndexIntermediate",
	"index_03_l": "LeftIndexDistal", "middle_01_l": "LeftMiddleProximal",
	"middle_02_l": "LeftMiddleIntermediate", "middle_03_l": "LeftMiddleDistal",
	"ring_01_l": "LeftRingProximal", "ring_02_l": "LeftRingIntermediate",
	"ring_03_l": "LeftRingDistal", "pinky_01_l": "LeftLittleProximal",
	"pinky_02_l": "LeftLittleIntermediate", "pinky_03_l": "LeftLittleDistal",
	"thumb_01_l": "LeftThumbMetacarpal", "thumb_02_l": "LeftThumbProximal",
	"thumb_03_l": "LeftThumbDistal", "index_01_r": "RightIndexProximal",
	"index_02_r": "RightIndexIntermediate", "index_03_r": "RightIndexDistal",
	"middle_01_r": "RightMiddleProximal", "middle_02_r": "RightMiddleIntermediate",
	"middle_03_r": "RightMiddleDistal", "ring_01_r": "RightRingProximal",
	"ring_02_r": "RightRingIntermediate", "ring_03_r": "RightRingDistal",
	"pinky_01_r": "RightLittleProximal", "pinky_02_r": "RightLittleIntermediate",
	"pinky_03_r": "RightLittleDistal", "thumb_01_r": "RightThumbMetacarpal",
	"thumb_02_r": "RightThumbProximal", "thumb_03_r": "RightThumbDistal",
}
## How far a whole character's closed hand is bent when nothing is held, a
## relaxed grip (a Meshy clip has no finger tracks), as a share of [constant ArmReach.RESTING_CURL].
const RELAXED_GRIP: float = 1.0
## How fast fingers left bent come back to rest once nothing moves them.
const FINGER_EASE: float = 12.0
## A finger left bent this far, in radians, or further has the whole relaxed grip to settle into
## from the start. One left straighter is given it a little at a time.
const WELL_BENT: float = 0.5
## Which way each finger bone of a whole character turns to close, in its own
## space, and its curl at a full grip, in radians (tuned by eye, #290).
const FINGER_CURL_AXIS: Vector3 = Vector3(1, 0, 0)
const THUMB_CURL_AXIS: Vector3 = Vector3(1, 0, 0)
const FINGER_CURL: float = 0.95
const THUMB_CURL: float = 0.6
## Poses a whole character has no clip for, made here ([method _pose_clip])
## and filed under the names the game asks for: hanging limp (the castaway
## underwater) and lying flat on its back (asleep in the bunk).
const LIMP_NAMES: PackedStringArray = ["Zombie_Idle", "Swim_Idle"]
const LYING_NAMES: PackedStringArray = ["LayToIdle", "Sleep"]
## Falling off something high, round and round until there is ground, and coming down from at least
## [constant LONG_DROP] metres (tools/anim/fall_clips.py).
const FALLING: StringName = &"Drop_Down"
const LANDING: StringName = &"Land_Crouch"
const LONG_DROP: float = 1.6
## Getting up onto a ledge: the clips for it, and how high a ledge each is made for, in metres
## (tools/anim/fall_clips.py).
const LEDGES: Dictionary[StringName, float] = {
	&"Ledge_Low": 0.42, &"Ledge_Mid": 0.72, &"Ledge_High": 1.0}
## Being thrown: how much of the clip is flying and landing, and how long that takes. Then
## getting up: where that clip starts to rise, and how long the scramble takes.
const THROWN: Vector2 = Vector2(0.47, 0.36)
const GET_UP: Vector2 = Vector2(0.42, 0.34)
## How long a character with a clip of their own for it takes to get up. The player has control again
## before it is over, and moving off cuts it short.
const UP_AGAIN: float = 0.62
## How long before the middle of a step its foot comes down out of a leap, as a share of the clip.
const LEAP_LANDS: float = 0.1
## How the packs' hands sit at rest, in the skeleton's space (which way each
## hand bone's own x, y and z point, and which way the forearm runs): held
## things are placed for these, so a whole character's hands are turned to
## match ([method _hand_fix]).
const PACK_HAND_RIGHT: Basis = Basis(Vector3(0, 1, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1))
const PACK_HAND_LEFT: Basis = Basis(Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1))
const PACK_FOREARM_RIGHT: Vector3 = Vector3(-1, 0, 0)
const PACK_FOREARM_LEFT: Vector3 = Vector3(1, 0, 0)
## The look a whole character is drawn with.
const WHOLE_STYLE: CharacterStyle = preload("res://data/art/styles/character.tres")
## How the clips of the twins together on the bench begin (#865). They are
## Sitting_Idle with the back, head and arms moved (tools/anim/bench_clips.py),
## so they take the same corrections as it does.
const BENCH_CLIPS: String = "Bench_"
## The seated clips that share one stance ([member CharacterParts.seated_feet]).
const SEATED_CLIPS: Array[StringName] = [&"Sitting_Enter", &"Sitting_Idle", &"Sitting_Exit",
		&"Sitting_Talking", &"Sitting_Exit_Lap", &"Arrive_Sit_Thigh", &"Arrive_Sit_Lap"]
## How the names of clips with their own hands laid on the thighs end: [code]_Thigh[/code] as made
## for a grown-up's (tools/anim/bench_clips.py), [code]_Lap[/code] as fitted to each twin's own
## trousers (tools/anim/lap_fit.py, #1068).
const HANDS_LAID: PackedStringArray = ["_Thigh", "_Lap"]
## A foot that a clip carries further than this, in metres, takes a step of its own there.
const OWN_STEP: float = 0.05
## Clips that begin or end on a walk, with the body turned another way from the
## character's own (tools/anim/opening_clips.py): they go in and out through
## [PoseCarry] rather than a blend.
const CARRIED_CLIPS: PackedStringArray = ["Arrive_", "Follow_"]
## The frying pan held up in front of a blow, for those with a clip made for it. The others
## play [member parry_animation], made for a shield.
const PAN_PARRY: StringName = &"Raise_Pan"
## A whole character's clips that play once; every other loops.
const ONCE_CLIPS: PackedStringArray = ["Bench_Nudge", "Bench_Breath", "Arrive_", "Follow_",
		"Land_Crouch", "Climb_Over", "Ledge_", "Go_Down", "Dip_", "Pour_", "Heave_", "Raise_Pan", "Flare_Flinch",
		"Cap_Take", "Cap_Hang", "Lurch_To_Him", "Reach_Use", "Stand_Him_Up", "Sword_Regular", "Sword_Heavy", "Roll",
		"Backflip", "Leap_",
		"Jump", "NinjaJump", "Sitting_Enter", "Sitting_Exit", "Wave",
		"Take_Up", "Get_Up", "Death", "Hit_", "Drink_", "React_",
		"Tend_Bed_Down", "Tend_Bed_Up", "Hammer_Low_Down", "Hammer_Low_Up",
		"Sleep_Down", "Sleep_Up", "Write_Down", "Write_Up", "Spyglass_Down", "Spyglass_Up",
		"Rail_Lean_Down", "Rail_Lean_Up", "Salute", "Report", "Receive", "Tug_Jacket",
		"Check_Compass", "Sitting_Eat_Down", "Sitting_Eat_Up", "Sitting_Drink_Down",
		"Sitting_Drink_Up", "Bench_Drink_Down", "Bench_Drink_Up", "Read_Letter_Down",
		"Read_Letter_Up", "Mend_Net_Seated_Down",
		"Mend_Net_Seated_Up", "Warm_Hands_Down", "Warm_Hands_Up", "Stir_Pot_Down",
		"Stir_Pot_Up", "Telescope_Down", "Telescope_Up", "Lamp_Signal_Down", "Lamp_Signal_Up",
		"Lamp_Oil_Down", "Lamp_Oil_Up", "Flag_Signal_Down", "Flag_Signal_Up",
		"Carry_Crate_Down", "Carry_Crate_Up", "Cap_Hang", "Cap_Take"]
## The garrison's work that is made where its own [code]_Down[/code] leaves them, as is the
## [code]_Up[/code] that follows it (tools/anim/watch_clips.py).
const FROM_DOWN: Array[StringName] = [
	&"Sitting_Eat", &"Sitting_Drink", &"Bench_Drink", &"Write", &"Read_Letter", &"Mend_Net_Seated",
	&"Warm_Hands",
	&"Stir_Pot", &"Spyglass", &"Telescope", &"Rail_Lean", &"Lamp_Signal", &"Lamp_Oil", &"Flag_Signal",
	&"Carry_Crate",
]
## Borrowed clips that make fists of hands holding nothing: their finger tracks
## are left out, so sitting down, standing up and getting up off the floor keep
## loose hands.
const LOOSE_HANDED: Array[StringName] = [&"Sitting_Enter", &"Sitting_Exit", &"LayToIdle"]
## How much of the thumb's fold is kept from a clip made on somebody else's hand.
const THUMB_SHARE: float = 0.5
## Where the clips made on their own person's hands are: their grips play as they were made.
const OWN_HANDED: PackedStringArray = ["/clips/approved/", "/characters/watch/clips/"]
## Our own clips for the back, the head and the right arm (tools/anim/island_clips.py):
## the legs and the left arm stay as the character's own [code]Idle[/code] has them.
const OVER_STANDING: Array[StringName] = [
	&"Wave", &"Water_Beds", &"Take_Up", &"Sweep", &"Paint",
]
## Gestures made by somebody with their hands in their back pockets: on anybody wider they go
## through the clothes, and it doesn't come round. When the left arm leaves the person's own way
## of standing, has left it, starts back and is back, in seconds. Then the right.
const LEFT_ARM_OUT: Dictionary[StringName, Vector4] = {
	&"Talk_with_Left_Hand_Raised": Vector4(0.1, 0.65, 3.25, 3.85),
}
const RIGHT_ARM_OUT: Dictionary[StringName, Vector4] = {
	&"Talk_with_Left_Hand_Raised": Vector4(1.25, 1.7, 3.3, 3.85),
}
## Down to something low, or in towards something at chest height, to pick it up
## (tools/anim/react/reach_clips.py): from their own stance, on their own two feet.
const FROM_STANDING: Array[StringName] = [&"Stoop", &"Stoop_Low", &"Reach"]
## Our own clips that work both arms and were made with the boots off the ground: the legs
## come from [code]Idle[/code] too, and the clip's own sway of the hips goes over them.
const OVER_STANDING_LEGS: Array[StringName] = [&"Pull_Rope", &"Mend_Net", &"Pick_Beans", &"Hammer"]
## Down on the knees for a job, and up again (tools/anim/island_clips.py): the one leaves
## their own stance, the other comes back to it, and each takes this long over it.
const TO_THE_KNEES: Array[StringName] = [&"Tend_Bed_Down", &"Hammer_Low_Down"]
const OFF_THE_KNEES: Array[StringName] = [&"Tend_Bed_Up", &"Hammer_Low_Up"]
const STANCE_SECONDS: float = 0.35
## How long the end of one of those takes to come back to its first pose.
const LOOP_CLOSE_SECONDS: float = 0.5
## How many keys a second the hips and legs are given when a clip sways them.
const SWAY_FPS: float = 30.0
## How high the hips are that a backflip turns about, in metres, when the
## skeleton doesn't say.
const FLIP_PIVOT_HEIGHT: float = 0.7

## Whether characters are built from the packs at all. Tests turn it off,
## so they run the same with or without the pack files (as in CI), and
## quickly; the character's own tests turn it back on with small stand-in
## files.
static var packs_enabled: bool = true

## The heads already cut from base characters' bodies, by file and mesh, so
## changing look doesn't cut them again.
static var _heads: Dictionary[String, ArrayMesh] = {}

## The boy's parts.
@export var boy: CharacterParts
## The girl's parts.
@export var girl: CharacterParts
## Files holding the animations, on the same skeleton (the Universal
## Animation Library). Later files win when two have the same animation.
@export_file("*.glb", "*.gltf") var animation_files: PackedStringArray = []
## How far through a chop (see [method pose_chop]) the knife meets the board.
const CHOP_CONTACT: float = 0.44
## How much lower than its poise the knife hand goes at contact on food lying flat, so the
## blade is in it. Taller food meets the blade on the way down.
const CHOP_SINKS: float = 0.034
## How a cook's hand is held over the board: its back, the way of its fingers and its index
## side, from the board (tools/anim/board_grip.py solves the fingers for it).
const BOARD_HAND: Basis = Basis(Vector3(0.9397, -0.3420, 0.0000),
		Vector3(-0.2962, -0.8138, -0.5000), Vector3(0.1710, 0.4698, -0.8660))
## Where the middle of the knife's handle is over the board with the edge down on it.
const BOARD_HANDLE: Vector3 = Vector3(0.025, 0.057, 0.1415)
## How fast the arms go up to the board and come away from it, in goes a second.
const BOARD_TAKES: float = 4.5
const BOARD_LEAVES: float = 3.6
## Where the other wrist goes, from the board: its fingers resting on the food, behind the blade.
const CHOP_GUIDE: Vector3 = Vector3(-0.075, 0.08, 0.015)
## The same on food lying flat.
const CHOP_GUIDE_FLAT: Vector3 = Vector3(-0.075, 0.04, 0.015)

## The animation for each [enum Pose].
@export var idle_animation: StringName = &"Idle"
@export var walk_animation: StringName = &"Walk"
## The animation for walking quickly: at [member run_from] metres per second
## or faster, the walk becomes this.
@export var run_animation: StringName = &"Jog_Fwd"
## What the player's run becomes when they sprint, if the character has it (else the run, played faster).
@export var sprint_animation: StringName = &"Sprint"
## The walking speed, in metres per second, from which the walk is a run.
@export var run_from: float = 3.0
@export_range(0.0, 15.0) var bank_degrees: float = 9.0
## How far a sprint tips them forward, in degrees. The sprint's own clip leans for itself.
@export_range(0.0, 12.0) var sprint_lean: float = 6.0
## The animation for a cut whose own animation isn't in the library.
@export var strike_animation: StringName = &"Sword_Regular_A"
@export var parry_animation: StringName = &"Idle_Shield"
## The animation held while the fillet charges: knife ready.
@export var charge_animation: StringName = &"Sword_Idle"
## How fast a recovery after a cut plays, against normal speed.
@export var recovery_speed: float = 1.4
## Greybox meshes to hide while the character shows.
@export var stand_ins: Array[VisualInstance3D] = []
## The player whose doings pick the pose. Without one it idles.
@export var player: Player3D
## How big the head is, against the body: above 1 reads younger.
@export var head_scale: float = 1.18
## The whole character's size: below 1 is shorter, younger.
@export var body_scale: float = 0.85
## Seconds to blend from one animation into the next.
@export var blend_seconds: float = 0.12

## Stepping backwards, so the walk plays in reverse.
var backing: bool = false
## How far under the body the floor is, in metres, while something carries it: getting out of a
## bed the boots are down before the body is, and must not be lifted to where it is.
var floor_below: float = 0.0
## An animation to be held still on instead of idling, [member held_at]
## seconds in: someone asleep ([code]LayToIdle[/code] at 0 is lying flat).
## Empty to idle as usual.
@export var held_animation: StringName = &""
@export var held_at: float = 0.0
## Show the character in the editor, so you can place and pose them (#326).
## The nodes it builds are never saved into the scene (they have no owner), so
## no third-party mesh ends up in a .tscn.
@export var show_in_editor: bool = false:
	set(value):
		show_in_editor = value
		if is_inside_tree() and Engine.is_editor_hint():
			dress()
## In the editor: which kid to show (the game picks by the player's look).
@export var editor_body: PlayerLook.Body = PlayerLook.Body.BOY:
	set(value):
		editor_body = value
		if is_inside_tree() and Engine.is_editor_hint():
			dress()
## In the editor: the animation to hold (a name in the model's clips: Sit,
## Idle...), [member editor_pose_at] seconds in. Empty shows the idle.
@export var editor_pose: StringName = &"":
	set(value):
		editor_pose = value
		if is_inside_tree() and Engine.is_editor_hint():
			dress()
@export var editor_pose_at: float = 0.0:
	set(value):
		editor_pose_at = value
		if is_inside_tree() and Engine.is_editor_hint():
			dress()
## Whether the character's eyes are shut: asleep, or out cold. A clip can
## move it.
@export var eyes_shut: bool = false:
	set(value):
		eyes_shut = value
		_show_eyes()
## Something for the left arm to reach for. Optional.
@export var reach_for: Node3D
## How far the left arm has lifted towards [member reach_for], leaving the
## rest of the body as it is: 0 not at all, 1 reaching (see [ArmReach]). A
## clip can move it.
@export_range(0.0, 1.0) var reach: float = 0.0:
	set(value):
		reach = clampf(value, 0.0, 1.0)
		if _arm != null:
			_arm.amount = reach
## How far the left hand has closed, holding something: 0 as the animation
## has it, 1 holding (see [ArmReach]). A clip can move it.
@export_range(0.0, 1.0) var hand_grip: float = 0.0:
	set(value):
		hand_grip = clampf(value, 0.0, 1.0)
		if _arm != null:
			_arm.grip = hand_grip
## How far both arms are raised over the head, holding something up for all
## to see (a treasure from a chest): 0 as the animation has them, 1 held up.
## A character with a [member hold_up_animation] (a Meshy cheer) strikes
## that pose as it rises, and goes back to standing as it falls; one
## without lifts its arms straight up ([ArmReach]), the hands open.
@export_range(0.0, 1.0) var hold_up: float = 0.0:
	set(value):
		var was: float = hold_up
		hold_up = clampf(value, 0.0, 1.0)
		var posed: bool = has_hold_up_pose()
		for arm: ArmReach in _lifts:
			arm.amount = 0.0 if posed else hold_up
		if posed and hold_up > was and not _held_up:
			_strike_hold_up(true)
		elif posed and hold_up < was and _held_up:
			_strike_hold_up(false)
## Things for the hands to hold while they're free (the Animation Lab's
## knife and board; rowing has its own [RowingRig], #291): the left hand reaches for [member grip_left], the right
## for [member grip_right], as far as [member grip] (0 not at all, 1
## holding). Holding something up wins over them.
@export var grip_left: Node3D
@export var grip_right: Node3D
## How far above a grip's point the middle of the palm rests, in metres: the
## palm on top of the handle, round it.
@export var grip_lift: float = 0.025
## How far the fingers close round a grip, as a share of a full grip: less
## round something thick (an oar's shaft), so the fingertips rest on it and
## don't curl through it.
@export_range(0.0, 1.0) var finger_grip: float = 1.0
@export_range(0.0, 1.0) var grip: float = 0.0:
	set(value):
		grip = clampf(value, 0.0, 1.0)
		if grip <= 0.0:
			_relax_left_hand(true)
			_relax_right_hand(true)
		if grip <= 0.0 and hold_up <= 0.0:
			for arm: ArmReach in _lifts:
				arm.amount = 0.0
				arm.grip = 0.0
## Whether it walks when there's no [member player] to follow: a figure a
## script moves (you climbing the buoy, #278).
@export var walks: bool = false
## World speed supplied by CrewAnimator while a person walks a route.
var walking_speed: float = 0.0
## Where the hands meet when held up, above the head, in metres: how high
## over the head bone, how far in front of it, and how far apart the hands are.
@export var hold_up_height: float = 0.6
@export var hold_up_forward: float = 0.14
@export var hold_up_spread: float = 0.17
## The clip whose pose is held while holding something up (the whole
## character's "Cheer with Both Hands"), how far into it, in seconds,
## and how long the arms take to go up into it and come down from it.
@export var hold_up_animation: StringName = &"Hold_Up"
## The stance at a chopping board (#207): leaning in over it, head down, the
## left hand steadying the food. Hold the stance and drive each cut by hand
## in place of the idle while [member chopping]; a Meshy text-to-motion clip
## on the whole character, so the greybox and packs keep their idle.
@export var chop_animation: StringName = &"Chop"
@export var hold_up_at: float = 0.3
@export var hold_up_blend: float = 0.6
## Something for the head to turn towards. Optional.
@export var watch: Node3D
## How far the head has turned towards [member watch], leaving the rest of
## the body as it is: 0 not at all, 1 looking at it (see [HeadLook]). A clip
## can move it.
@export_range(0.0, 1.0) var head_turn: float = 0.0:
	set(value):
		head_turn = clampf(value, 0.0, 1.0)
		if _head != null:
			_head.amount = head_turn
## Where a turn started, where it is heading, how long it takes and how far
## through it is (see [method turn_head]). Zero seconds means nothing is
## turning and [member head_turn] is left alone.
var _head_turn_from: float = 0.0
var _head_turn_goal: float = 0.0
var _head_turn_seconds: float = 0.0
var _head_turn_gone: float = 0.0
## How much the legs hang as they do in water instead of standing: 0 the
## animation's own legs, 1 floating (see [FloatingLegs]).
@export_range(0.0, 1.0) var afloat: float = 0.0:
	set(value):
		afloat = clampf(value, 0.0, 1.0)
		if _legs != null:
			_legs.amount = afloat
## Parts to build instead of the player's own look ([member boy] or
## [member girl]), e.g. for a preview.
@export var parts_override: CharacterParts
## Looks being tried in place of the cast's own, by the cast file they stand in for
## (the console's [code]look[/code]). Never saved; empty in the game players have.
static var tried_looks: Dictionary[String, CharacterParts] = {}
## Leave a whole character's clothes off, so it shows in what its model
## was made in (the kids' vests and shorts): the castaway, pulled from the sea.
@export var undressed: bool = false
## Which of a whole character's outfits it wears ([method
## CharacterParts.outfit_named]): empty for every day, &"sea" for the sea
## coat and boots. Changing it changes clothes at once.
@export var outfit_name: StringName = &"":
	set(value):
		outfit_name = value
		_change_outfit()

## A clip shown at one moment, chosen each frame by whoever times it (the
## rowing, #291: [RowerFigure] shows the stroke where the boat has it), in
## place of the pose's animation. Empty plays the pose as usual.
var shown_clip: StringName = &""
## Whether a twin has taken their scarf off, for bed. Set by whoever puts
## them to bed and dresses them; nothing is saved, so a load that puts them to
## bed again takes it off again.
var scarf_off: bool = false:
	set(value):
		scarf_off = value
		_show_scarf()
## How many seconds into [member shown_clip] to show.
var shown_at: float = 0.0
## How long one [member shown_clip] takes to become the next, in seconds. 0 cuts.
var shown_fade: float = 0.0
var _shown_from: Array[Transform3D] = []
var _shown_left: float = 0.0
var _shown_was: int = 0
## How far the boots rise onto a pull-out step while the player is rooted.
var board_lift: float = 0.0:
	set(value):
		board_lift = value
		position.y = value
## How far they are drawn forward over a board ([Counter3D]), in metres. It wears off by itself
## once they stop [member chopping].
var board_lean: float = 0.0:
	set(value):
		board_lean = value
		position.z = -value
## Whether the character stands at a chopping board, chopping: the idle
## becomes the [member chop_animation]. Set by the board ([Counter3D]).
var chopping: bool = false:
	set(value):
		if chopping and not value and _chop_arm != null:
			_leave_board()
		chopping = value
## The character, or null while the greybox shows.
var character: Node3D = null
## The character's skeleton, or null.
var skeleton: Skeleton3D = null
## The pose being played.
var pose: Pose = Pose.IDLE
## The character's right hand, which holds the knife, or null.
var right_hand: Node3D = null
## The character's left hand, which holds the pan, or null.
var left_hand: Node3D = null
## A mount between the shoulders, following the upper spine, or null. Its
## axes are the character's own as it stands at rest: +X to its right, +Z
## behind it. The slung frying pan hangs from it.
var back: Node3D = null
## A mount at the middle of the hips, with the same axes as [member back], or
## null. The lamp hangs beside it.
var belt: Node3D = null
## How soaked this character is by the rain (#747); made in [method _ready],
## null in the editor.
var soaking: Soaking = null
## The prints they leave in soft ground (#1210).
var treads: Treads = null

var _animator: AnimationPlayer = null
## Whether the character showing is a whole one (Meshy), and its parts.
var _whole: bool = false
## Whether the hold-up pose is struck (see [member hold_up]).
var _held_up: bool = false
var _whole_parts: CharacterParts = null
var _scarf_bodies: Array[MeshInstance3D] = []
## A whole character's moves, made once per build.
var _whole_moves: AnimationLibrary = null
## The whole character's own name for each bone asked for by the packs'
## name: a Meshy rig's ([constant WHOLE_BONES]) or, retargeted on import,
## the humanoid's ([constant PROFILE_BONES]).
var _whole_bones: Dictionary[String, String] = WHOLE_BONES
# Whether the whole character's hands have finger bones (see [constant PROFILE_FINGERS]).
var _has_fingers: bool = false
# Every finger bone, and those on their way back to rest (shared with the arms).
var _finger_joints: PackedInt32Array = []
var _easing: Dictionary[int, bool] = {}
# How much of the resting curl each finger bone has (shared with the arms, [member ArmReach.resting]).
var _resting: Dictionary[int, float] = {}
# The finger bones each clip moves, looked up once.
var _clip_fingers: Dictionary[Animation, Dictionary] = {}
## A whole character's body meshes with its loose hair marked, by the mesh
## as loaded (see [method _with_hair_marked]).
var _hair_marked: Dictionary[ArrayMesh, ArrayMesh] = {}
## The same, with its hair handed to the hair chains' bones (see
## [method _rig_hair]), by the mesh it was made from.
var _hair_rigged: Dictionary[ArrayMesh, ArrayMesh] = {}
# Both kinds, shared between characters who are the same model, by what they were
# made from. Only weakly held: a mesh lasts as long as somebody is wearing it.
static var _hair_made: Dictionary[Array, WeakRef] = {}
# The hair chains' bones on the skeleton being wired, chain by chain, and
# the body skin's head bind they were placed by (see [method _rig_hair]).
var _hair_bones: Array[PackedInt32Array] = []
var _hair_head_bind: Transform3D = Transform3D.IDENTITY
## How each of a whole character's hand nodes is turned from its hand bone.
var _hand_fixes: Dictionary[Node3D, Basis] = {}
# Where each was last put, in the skeleton's space (see [method hand_now]).
var _hands_lie: Dictionary[Node3D, Transform3D] = {}
var _hand_bones: Dictionary[Node3D, int] = {}
## A whole character's meshes and its hips bone, for the rounded shading's
## line (which follows the body as it lies down or bends).
var _whole_meshes: Array[MeshInstance3D] = []
## A whole character's body meshes its closed eyes are drawn on, and its
## head bone: they're drawn in the head bone's space.
var _eye_bodies: Array[MeshInstance3D] = []
var _whole_head: int = -1
var _whole_hips: int = -1
## What lifts the left arm when it reaches.
var _arm: ArmReach = null
## What lifts both arms when something is held up: the left, then the right.
var _lifts: Array[ArmReach] = []
## What brings the right arm (the knife hand) down in a chop at the board.
var _chop_arm: ArmReach = null
var _chop_lean: float = 0.0
## How much of the pose at the board is left while the arms come away from it, and where they
## had been, from the body: the knife hand, its wrist and the guide hand.
var _board_left: float = 0.0
var _board_hand: Transform3D = Transform3D.IDENTITY
var _board_guide: Vector3 = Vector3.ZERO
var _board_turn: Basis = Basis.IDENTITY
var _board_pivot: Vector3 = Vector3.ZERO
## What turns the head when it watches something.
var _head: HeadLook = null
## Only on somebody who has [constant CARRIED_CLIPS].
var _carry: PoseCarry = null
## What lets the legs hang when afloat.
var _legs: FloatingLegs = null
var _duellist: Duellist = null
var _carried: CarriedStack3D = null
## How high a toe joint is when its boot's sole is on the floor, in metres
## above this node: measured from the rest pose when the character is built.
var _toe_height: float = 0.0
## How fast the walk and run animations move their feet, played at normal
## speed, in metres per second: the speed each was made for. Measured when
## built; 0 if there's no such animation.
var _stride_speed: float = 0.0
var _run_stride_speed: float = 0.0
var _sprint_stride_speed: float = 0.0
# Where in each of those clips the left foot is on the ground (the middle of it), as a share of the
# clip: a change of pace carries on with the same foot down.
var _foot_down: Dictionary[StringName, float] = {}
## Seconds left of the action playing (see [method act]), or 0.
var _act_left: float = 0.0
var _act_duration: float = 0.0
# How long the next stance takes to blend in, when an action was cut short, or -1.
var _next_blend: float = -1.0
## How fast the action plays, against normal speed.
var _act_speed: float = 1.0
## The recovery to play when the cut playing ends, if nothing follows it.
var _recovery: StringName = &""
## Whether a cutscene is holding a pose (see [method direct]), and whether it
## hands back to the idle when it's played once.
var _directed: bool = false
var _directed_to_idle: bool = false
## The clip a pose is playing, and how it looped before the pose.
var _directed_clip: Animation = null
var _directed_loop: Animation.LoopMode = Animation.LOOP_NONE
var _airborne: bool = false
var _stride_change: StrideChange = StrideChange.new()
var _stride_scale: float = 1.0
var _brace_left: float = 0.0
var _brace_point: Vector3 = Vector3.ZERO
# Getting up onto a ledge with a clip of their own, and how much higher the ledge is than it's made for.
var _on_ledge: bool = false
var _ledge_over: float = 0.0
var _landing_left: float = 0.0
var _landing_weight: float = 0.0
var _feet: GroundedFeet
## What puts the boots on the treads of a staircase (see [StairFlight]).
var _stairs: StairFeet
var _stair_phase: float = 0.0
var _posture: PlayablePosture
var _keeper_blow: bool
var _recoil_left: float = 0.0
var _blow: Vector3 = Vector3.ZERO
# Flat on their back, and still to get up.
var _floored: bool = false
var _hop_side: float = 0.0
# The clip of the jump under way, until they walk on from it.
var _leapt: StringName = &""
# How hard the dodge under way will land (0 to 1), until it does. 0 for one along the ground.
var _dodge_hop: float = 0.0
var _knees: LandingBend


func _ready() -> void:
	if Engine.is_editor_hint():
		# Only the preview runs in the editor: no player, no game state.
		set_process(false)
		dress()
		return
	if player != null:
		_duellist = player.get_node_or_null("Duellist") as Duellist
		_carried = player.get_node_or_null("CarriedStack") as CarriedStack3D
	if _duellist != null:
		_duellist.cut_started.connect(_on_cut_started)
		_duellist.hurt.connect(_on_hurt)
	if player != null:
		player.dodged.connect(_on_dodged)
		player.landed.connect(_on_landed)
		player.mantle_started.connect(_on_mantle_started)
	if not Engine.is_editor_hint():
		Game.look_changed.connect(func(_body: PlayerLook.Body) -> void: dress())
	soaking = Soaking.new()
	soaking.name = "Soaking"
	soaking.body = self
	add_child(soaking)
	dressed.connect(func(_shown: bool) -> void: soaking.redress())
	rigged.connect(soaking.redress)
	treads = Traces.give_person(self)
	dress()


## Moves the clip under way on by [param seconds] at once, for a body that has been at rest where
## nobody could see it ([UnseenPeople]).
func make_up(seconds: float) -> void:
	if soaking != null:
		soaking.catch_up(seconds)
	if _animator != null and seconds > 0.0 and _animator.is_playing():
		_animator.advance(seconds)


func _process(delta: float) -> void:
	if not chopping and board_lift > 0.0:
		board_lift = move_toward(board_lift, 0.0, delta * 0.85)
	if not chopping and board_lean > 0.0:
		board_lean = move_toward(board_lean, 0.0, delta * 0.85)
	if not chopping and _board_left > 0.0:
		_come_off_board(delta)
	# Before the animator check: turning the head is a number easing towards
	# another number, and has no reason to wait for a body that can animate.
	if _head_turn_seconds > 0.0:
		_head_turn_gone = minf(_head_turn_gone + delta, _head_turn_seconds)
		var eased: float = smoothstep(0.0, 1.0, _head_turn_gone / _head_turn_seconds)
		head_turn = lerpf(_head_turn_from, _head_turn_goal, eased)
		if _head != null:
			_head.progress = eased
		if _head_turn_gone >= _head_turn_seconds:
			_head_turn_seconds = 0.0
	if _animator == null:
		return
	_ease_fingers(delta)
	if player != null:
		_move_body(delta)
		if _has_fingers and _duellist != null and _chop_arm != null:
			_shape_hands(delta)
	plant_feet()
	_turn_for_flip()
	if _arm != null and is_instance_valid(reach_for):
		_arm.target = reach_for.global_position
		if _arm.sleeve_clearance > 0.0:
			_arm.elbow_pole = skeleton.global_basis * Vector3(1.0, -0.65, -0.15)
	if _head != null and is_instance_valid(watch):
		# A person's origin is at their feet, so watching one used to aim the
		# head at the ground in front of them. look_point follows the watched
		# body's animated Head bone, and leaves a Marker3D exactly where it is.
		_head.target = FacePerformer.look_point(watch)
	if hold_up > 0.0:
		_aim_lifts()
	elif grip > 0.0:
		_aim_grips()
	if _directed:
		_follow_directed()
		return
	if not shown_clip.is_empty() and not _held_up and _show_clip():
		return
	# Holding something up, the pose stays struck whatever else happens.
	if _held_up:
		_animator.speed_scale = 1.0
		return
	if _recoil_left > 0.0 and player != null and player.is_stumbling() and _act_left <= 0.0:
		play(Pose.IDLE)
		_animator.speed_scale = 1.0
		return
	var walking: bool = player.travel.length() > 0.12 if player != null else walks
	if _stride_change.pivoting() and player != null and player.is_walking:
		walking = true
	if player != null and _airborne and pose == Pose.JUMP:
		if not _animator.is_playing():
			_keep_falling()
		return
	var charging: bool = _duellist != null and _duellist.is_charging()
	var parrying: bool = _duellist != null and _duellist.showing_pan()
	var wanted: Pose = pose_for(walking, false, parrying, charging)
	# A dodge through the air ends just before it touches down: stay ready for the ground.
	if _dodge_hop > 0.0 and pose == Pose.DODGE and _act_left <= delta \
			and not player.is_on_floor() and not player.falling:
		_act_left = 0.0
		return
	if _act_left > 0.0:
		_act_left -= delta
		if _floored and _act_left <= 0.0 and _duellist != null and is_instance_valid(
				_duellist.chainkeeper) and _duellist.chainkeeper.charge_airborne:
			_act_left = 0.001
			_animator.speed_scale = 0.0
			return
		# A recovery gives way to anything else the player does.
		var interrupted: bool = wanted != Pose.IDLE and (pose == Pose.RECOVER \
				or (pose == Pose.HURT and not player.is_stumbling()))
		if _act_left > 0.0 and not interrupted:
			_animator.speed_scale = _act_speed
			return
		_act_left = 0.0
		var up: bool = _floored and pose == Pose.HURT and not interrupted
		_floored = false
		if up and (act(&"Get_Up", 0.0, 0.0, UP_AGAIN, Pose.HURT, 0.45)
				or act(&"LayToIdle", GET_UP.x, 1.0, GET_UP.y, Pose.HURT, 0.45)):
			return
		var recovery: StringName = _recovery
		_recovery = &""
		if pose == Pose.STRIKE and wanted == Pose.IDLE and not recovery.is_empty() \
				and act(recovery, 0.0, 0.0, clip_length(recovery) / recovery_speed,
						Pose.RECOVER):
			return
	play(wanted)
	# Walk in step: the walk plays as fast as the feet must go to keep up.
	var speed: float = player.travel.length() if player != null else walking_speed
	_animator.speed_scale = walk_playback(speed, stride_speed() * _stride_scale) if pose == Pose.WALK else 1.0
	if backing and pose == Pose.WALK:
		_animator.speed_scale *= -1.0
	if pose == Pose.WALK and is_instance_valid(_stairs) and _stairs.is_on() and _stairs.gait.striding:
		_keep_step(delta)
	if chopping and _animator.current_animation == "%s/%s" % [LIBRARY, chop_animation]:
		_animator.speed_scale = 0.0
	elif pose == Pose.IDLE and idle_animation == &"Idle" and _whole_parts != null \
			and _whole_parts.quiet_idle:
		_animator.speed_scale = 0.81 + float(_whole_parts.whole.hash() % 21) * 0.01


# The player's fingers round the knife, pan or whatever is carried. Directed
# lifts, reaches and story grips stay in charge of the hands, and so does a
# scene's clip that moves them. A thing still in the hand stays gripped when a
# scene takes control; only the empty hands' own shape waits for it back.
func _shape_hands(delta: float) -> void:
	var open: bool = hold_up <= 0.0 and grip <= 0.0 and not chopping and _brace_left <= 0.0
	var free: bool = open and not _directed and player.controls_enabled \
			and shown_clip.is_empty() and not is_instance_valid(reach_for)
	var carrying: bool = _carried != null and _carried.shown() != null \
			and _carried.shown().is_visible_in_tree()
	var knife: bool = _duellist.knife.visible
	var right: StringName = &""
	if open and knife and (free or not _clip_moves("Right")):
		right = _whole_parts.knife_hand if _whole_parts != null else &"knife"
	elif free:
		right = &"rest_Right"
	var held: StringName = &""
	if _duellist.showing_pan() or (_carried != null and _carried.has_handle() and (free or carrying)):
		held = _whole_parts.pan_hand if _whole_parts != null else &"pan"
	elif carrying:
		held = &"carry"
	var left: StringName = &""
	if open and not held.is_empty() and not is_instance_valid(reach_for) \
			and (free or not _clip_moves("Left")):
		left = held
	elif free:
		left = &"rest_Left"
	# The hand that pulls the cork has its own fingers, once the clip is blended in.
	var pulls: bool = _act_left > 0.0 and _act_duration - _act_left > 0.12 \
			and String(current_clip()).begins_with("Drink_")
	if chopping:
		if _holds_as_a_cook():
			_chop_arm.shape_hand(skeleton, _whole_parts.board_hand, delta)
		else:
			_chop_arm.shape_board_hand(skeleton, delta)
	elif right == &"rest_Right" and not pulls and _run_shapes("Right"):
		_chop_arm.follow_clip(skeleton, delta)
	else:
		_chop_arm.shape_hand(skeleton, right if not pulls else &"", delta)
	if left == &"rest_Left" and hand_grip <= 0.0 and _run_shapes("Left"):
		_arm.follow_clip(skeleton, delta)
	else:
		_arm.shape_hand(skeleton, left if hand_grip <= 0.0 else &"", delta)


# Whether they're at a run whose clip shuts the hand named [param side]: empty, it stays a runner's
# hand instead of resting loose (#1006).
func _run_shapes(side: String) -> bool:
	return current_clip() in [run_animation, sprint_animation] and _clip_moves(side)


# The finger bones the clip that's up moves, and whether it gives them a shape of their own
# or only holds them at rest: none, with no clip.
func _fingers_moved() -> Dictionary:
	if _animator == null or _animator.assigned_animation.is_empty():
		return {}
	var clip: Animation = _animator.get_animation(_animator.assigned_animation)
	if not _clip_fingers.has(clip):
		var moved: Dictionary[int, bool] = {}
		for track: int in clip.get_track_count():
			var bone: int = skeleton.find_bone(clip.track_get_path(track).get_concatenated_subnames())
			if clip.track_get_type(track) == Animation.TYPE_ROTATION_3D and _finger_joints.has(bone):
				moved[bone] = _leaves_rest(clip, track, bone)
		_clip_fingers[clip] = moved
	return _clip_fingers[clip]


# Whether [param track] ever takes [param bone] off its rest pose.
func _leaves_rest(clip: Animation, track: int, bone: int) -> bool:
	var rest: Quaternion = skeleton.get_bone_rest(bone).basis.get_rotation_quaternion()
	for key: int in clip.track_get_key_count(track):
		var turn: Quaternion = clip.track_get_key_value(track, key)
		if turn.angle_to(rest) > 0.01:
			return true
	return false


# Whether the clip that's up moves any finger of the hand named [param side].
func _clip_moves(side: String) -> bool:
	for bone: int in _fingers_moved():
		if skeleton.get_bone_name(bone).begins_with(side):
			return true
	return false


# A clip with no finger tracks leaves the fingers however the last one had them,
# fists and all. Eases those back to rest, where the arms' relaxed grip takes
# over (see [member ArmReach.easing]). Anything that holds something shapes the
# hand afterwards, in its own skeleton modifier.
# A finger the clip does shape loses that grip altogether, over the same moment. It can't go by
# where the finger is: one that only passes its rest on the way somewhere else was curled up for
# that one frame (#1006).
func _ease_fingers(delta: float) -> void:
	if _finger_joints.is_empty():
		return
	var moved: Dictionary = _fingers_moved()
	var blend: float = 1.0 - exp(-FINGER_EASE * delta)
	_easing.clear()
	for bone: int in _finger_joints:
		var shaped: bool = moved.get(bone, false)
		var wanted: float = 0.0 if shaped else 1.0
		var share: float = _resting.get(bone, wanted)
		if not shaped and share < 1.0:
			share = maxf(share, minf(skeleton.get_bone_pose_rotation(bone).angle_to(
					skeleton.get_bone_rest(bone).basis.get_rotation_quaternion()) / WELL_BENT, 1.0))
		share = lerpf(share, wanted, blend)
		_resting[bone] = wanted if absf(share - wanted) < 0.005 else share
		if moved.has(bone):
			continue
		var rest: Quaternion = skeleton.get_bone_rest(bone).basis.get_rotation_quaternion()
		var now: Quaternion = skeleton.get_bone_pose_rotation(bone)
		if now.angle_to(rest) > 0.01:
			_easing[bone] = true
			skeleton.set_bone_pose_rotation(bone, now.slerp(rest, blend))
		elif not now.is_equal_approx(rest):
			skeleton.set_bone_pose_rotation(bone, rest)


# Tilt the artwork only. The collision capsule and interaction reach stay upright.
func _move_body(delta: float) -> void:
	var motion: Vector3 = player.travel
	var change: Vector3 = player.acceleration
	var in_air: bool = player.jumping or player.falling
	var tilt: Vector3 = Vector3.ZERO
	if player.controls_enabled and not _directed and not player.is_dodging() and not _held_up:
		if in_air and not _airborne and not _floored:
			_recovery = &""
			if not _leap(motion.length()):
				var start: float = 0.0 if player.jumping else 0.18
				act(&"Jump_Start", start, 0.5 - start, 2.0 * player.rise_seconds, Pose.JUMP)
		elif _airborne and not in_air and pose == Pose.JUMP:
			_act_left = 0.0
		if player.is_on_floor() and not player.is_stumbling():
			var local: Vector3 = get_parent_node_3d().global_basis.inverse() * change
			var run: float = smoothstep(player.speed, player.speed * maxf(1.01, player.sprint_factor),
					motion.length())
			tilt.x = deg_to_rad(clampf(local.z * 0.18, -5.0, 4.0) 
					- (0.0 if is_sprinting() else run * sprint_lean))
			tilt.z = -deg_to_rad(bank_degrees) * clampf(local.x / 32.0, -1.0, 1.0)
			tilt.y = tilt.z * 0.6
			var grade: float = -player.get_floor_normal().dot(motion.normalized())
			# The clips for stairs lean for themselves.
			tilt.x -= clampf(grade * 0.28, -0.12, 0.18) * smoothstep(0.15, 2.0, motion.length()) \
					* (1.0 - _on_stairs())
	var exploring: bool = player.controls_enabled and not _directed and not _held_up \
			and not player.is_dodging() and not player.is_stumbling() and _brace_left <= 0.0 \
			and shown_clip.is_empty() and not is_instance_valid(player.lock_target) \
			and not is_instance_valid(reach_for) and (_duellist == null or (not _duellist.is_charging() \
			and not _duellist.showing_pan()))
	var locked: bool = is_instance_valid(player.lock_target) and player.controls_enabled \
			and not _directed and not _held_up and not in_air and not player.is_dodging() \
			and not player.is_stumbling() and _act_left <= 0.0 and player.is_on_floor() \
			and shown_clip.is_empty() and not is_instance_valid(reach_for)
	var scale_goal: float = 1.0
	if exploring and player.is_on_floor() and not in_air and _act_left <= 0.0:
		var forward: Vector3 = -get_parent_node_3d().global_basis.z
		_stride_change.advance(delta, motion, player.facing if player.is_walking else Vector3.ZERO,
				forward.signed_angle_to(player.facing, Vector3.UP), run_from)
		if not _stride_change.pivoting():
			scale_goal = slope_stride(motion, player.get_floor_normal())
	else:
		_stride_change.reset(player.is_walking)
	if is_instance_valid(_feet):
		# Change reach and cadence together so the stance foot keeps pace.
		_stride_scale = lerpf(_stride_scale, scale_goal, 1.0 - exp(-12.0 * delta))
		_feet.stride_scale = _stride_scale
		var circling: bool = locked and motion.length() > 0.12 and is_instance_valid(_posture)
		_feet.steering = motion.normalized() if circling else Vector3.ZERO
		_feet.plant = _stride_change.outside_foot()
		_feet.pressure = _stride_change.weight()
		var walking_about: bool = player.controls_enabled and not _directed and not _held_up \
				and not player.is_dodging() and not in_air and _brace_left <= 0.0 \
				and not player.is_stumbling() and _act_left <= 0.0 and shown_clip.is_empty()
		# A scene that only stands them somewhere leaves the boots on the slope there.
		# Asked of the clip assigned: a held one is no longer "current" once it has ended.
		var stood: bool = _directed and STOOD_CLIPS.has(StringName(_animator.assigned_animation))
		_feet.enabled = walking_about or stood
		if is_instance_valid(_stairs):
			_stairs.advance(delta, _feet.enabled and not circling, step_cycle())
			_feet.influence = 1.0 - _on_stairs()
	if _dodge_hop > 0.0 and not player.is_dodging():
		if player.is_on_floor():
			_land(_dodge_hop)
		if in_air or player.is_on_floor():
			_dodge_hop = 0.0
	_landing_left = maxf(0.0, _landing_left - delta)
	var bend: float = sin(PI * pow(_landing_left / 0.28, 2.0)) * _landing_weight
	if _directed or player.jumping or not player.controls_enabled:
		bend = 0.0
	tilt.x -= 0.16 * bend + _chop_lean
	# Compress over the planted foot, then unwind into the next stride.
	var weight: float = _stride_change.weight()
	match _stride_change.kind:
		StrideChange.Kind.PUSH:
			tilt.x -= 0.11 * weight
			bend = maxf(bend, 0.33 * weight)
		StrideChange.Kind.PIVOT:
			tilt.y += _stride_change.side * 0.18 * weight
			bend = maxf(bend, 0.54 * weight)
		StrideChange.Kind.BRAKE:
			tilt.x += 0.12 * weight
			bend = maxf(bend, 0.46 * weight)
	var tuck: float = 0.0
	if exploring and in_air and pose == Pose.JUMP:
		# Open the knees again on descent, even on drops longer than the jump clip.
		var lift: float = player.velocity.y * player.rise_seconds / (2.0 * player.jump_height)
		var gathers: bool = player.jumping and _leapt.is_empty()
		tuck = 0.34 * (1.0 - smoothstep(0.0, 0.95, absf(lift))) if gathers else 0.0
		tilt.x = -0.12 * clampf(lift, -0.5, 1.0) - 0.06 * smoothstep(0.0, 4.0, motion.length())
	_recoil_left = maxf(0.0, _recoil_left - delta)
	var recoil: float = sin(PI * pow(_recoil_left / 0.30, 2.0)) if player.is_stumbling() else 0.0
	var directional: bool = _recoil_left > 0.0 and not _blow.is_zero_approx()
	var hop: float = _hop_side * sin(PI * player.dodge_progress()) if player.is_dodging() else 0.0
	if is_instance_valid(_posture):
		_posture.enabled = player.controls_enabled and not _directed and not _held_up \
				and not chopping and not is_instance_valid(reach_for) and shown_clip.is_empty() \
				and _brace_left <= 0.0 and afloat <= 0.0 and (pose != Pose.DODGE or player.is_dodging())
		_posture.hop = hop
		_posture.straighten = 1.0 - _on_stairs()
		var ready: bool = locked and pose in [Pose.IDLE, Pose.WALK] and recoil <= 0.0
		_posture.guard_weight = move_toward(_posture.guard_weight, 1.0 if ready else 0.0,
				delta * (8.0 if ready else 18.0))
		_posture.recoil = 0.0 if directional else recoil
		_posture.stance = lerpf(_posture.stance, 1.0 if locked else 0.0, 1.0 - exp(-20.0 * delta))
		_layer_motion(delta, in_air, weight, bend)
		if _posture.enabled:
			bend = maxf(bend, maxf(0.23 * _posture.stance, 0.42 * recoil))
			tilt.z -= 0.12 * hop
			tilt.y += 0.24 * _posture.recoil
	if is_instance_valid(_knees):
		_knees.amount = bend + tuck
	position.y = board_lift - 0.105 * bend * bend
	if _brace_left > 0.0 and _arm != null:
		_brace_left = maxf(0.0, _brace_left - delta)
		if _directed or is_instance_valid(reach_for) or not player.controls_enabled:
			_brace_left = 0.0
		if _on_ledge:
			_climb_on()
		else:
			var brace: float = sin(PI * _brace_left / Player3D.MANTLE_SECONDS)
			tilt.x -= 0.22 * brace
			_arm.amount = lerpf(reach, 1.0, brace)
			_arm.target = _brace_point
	_airborne = in_air
	rotation = rotation.lerp(tilt, 1.0 - exp(-15.0 * delta))


## The parts this is built from when the player is [param look]: the [member
## parts_override] if there is one.
func chosen_parts(look: PlayerLook.Body) -> CharacterParts:
	if parts_override != null:
		return tried_looks.get(parts_override.resource_path, parts_override)
	return girl if look == PlayerLook.Body.GIRL else boy


# Offset the playing clip, leaving its root, planted feet and gameplay clock untouched.
func _layer_motion(delta: float, in_air: bool, weight: float, bend: float) -> void:
	var layer: PlayablePosture = _posture
	layer.begin_frame()
	if not layer.enabled or grip > 0.0 or hold_up > 0.0 or hand_grip > 0.0:
		layer.clear_motion()
		return
	var through: float = 1.0 - _act_left / maxf(0.001, _act_duration)
	var keeper: Chainkeeper = _duellist.chainkeeper if _duellist != null else null
	if is_instance_valid(keeper) and keeper.charge_airborne and _floored:
		var fall: StringName = &"lift_ahead" if keeper.phase == &"punch" else &"charge_ahead"
		layer.sample(fall, clampf(through, 0.0, 1.0), 1.0, PlayablePosture.IMPACTS)
	elif is_instance_valid(keeper) and keeper.haul_time() >= 0.0 and not player.is_dodging():
		layer.react("hook", keeper.haul_time() / 0.9, keeper.global_position - player.global_position)
	elif _recoil_left > 0.0 and not _blow.is_zero_approx():
		layer.react("cross" if _keeper_blow else "blow", 1.0 - _recoil_left / 0.30, _blow)
	elif layer.recoil > 0.0:
		layer.sample(&"recoil", 0.0, layer.recoil)
	elif player.is_dodging():
		if _hop_side != 0.0:
			layer.sample(&"hop", 0.0, layer.hop)
		else:
			layer.sample(&"roll", player.dodge_progress())
	elif in_air and pose == Pose.JUMP:
		var rise: float = player.velocity.y * player.rise_seconds / (2.0 * player.jump_height)
		layer.sample(&"air", clampf(0.5 - rise * 0.44, 0.0, 1.0))
	elif pose == Pose.STRIKE and _act_left > 0.0:
		var cut: StringName = &"finish"
		if _animator.current_animation.ends_with("Regular_A"):
			cut = &"cut_a"
		elif _animator.current_animation.ends_with("Regular_B"):
			cut = &"cut_b"
		layer.sample(cut, through)
	elif pose == Pose.RECOVER and _act_left > 0.0:
		layer.sample(&"recover", through)
	elif pose == Pose.PARRY:
		# What a shield's clip lacks: the one made for the pan has it already.
		if clip_length(PAN_PARRY) <= 0.0:
			layer.sample(&"parry")
	elif pose == Pose.CHARGE:
		layer.sample(&"guard")
	else:
		if pose == Pose.WALK and _animator.is_playing():
			var length: float = maxf(0.001, _animator.current_animation_length)
			var cycle: float = _animator.current_animation_position / length
			var gait: StringName = &"run" if is_running() else &"walk"
			# With the knife out it rides low, the blade ahead: swung like an empty hand, it points
			# at their own throat.
			if is_running() and _on_stairs() <= 0.0 and _duellist != null \
					and _duellist.knife.visible:
				gait = &"sprint_knife" if is_sprinting() else &"run_knife"
			layer.sample(gait, cycle, 1.0 - layer.guard_weight)
		layer.sample(&"guard", 0.0, layer.guard_weight)
		if _landing_left > 0.0:
			layer.sample(&"land", 0.0, bend)
		match _stride_change.kind:
			StrideChange.Kind.PUSH:
				layer.sample(&"push", 0.0, weight)
			StrideChange.Kind.BRAKE:
				layer.sample(&"brake", 0.0, weight)
			StrideChange.Kind.PIVOT:
				layer.sample(&"turn", 0.0, weight * _stride_change.side)
	layer.blend_motion(delta)


## Builds the character for who the player is now. Returns whether it's
## showing; if any file is missing the greybox shows instead.
func dress() -> bool:
	_undress()
	var editing: bool = Engine.is_editor_hint()
	if editing and not show_in_editor:
		_show_stand_ins(true)
		return false
	var parts: CharacterParts = chosen_parts(editor_body if editing else Game.look)
	if not packs_enabled or parts == null or not parts.is_complete():
		_show_stand_ins(true)
		dressed.emit(false)
		return false
	_build(parts)
	_show_stand_ins(false)
	dressed.emit(true)
	return true


## Raises the character so the lower foot's sole is never below the floor.
## The animations come from a skeleton with other proportions, so without
## this the boots sink into the ground in some poses. It only ever lifts:
## running has moments with both feet in the air, and pulling the body down
## then would drag the feet along the ground.
func plant_feet() -> void:
	if skeleton == null:
		return
	# Partway up a ledge a boot still down at the bottom is well under where the body is,
	# and once they are up the game sets them down the last few centimetres.
	if _on_ledge and String(current_clip()).begins_with("Ledge_") \
			and clip_time() < Player3D.MANTLE_SECONDS + 0.05:
		character.position.y = 0.0
		return
	var lowest: float = INF
	for toe_bone: String in TOE_BONES:
		var bone: int = skeleton.find_bone(_bone(toe_bone))
		if bone < 0:
			return
		var toe: Vector3 = skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin
		lowest = minf(lowest, to_local(toe).y)
	# On stairs each boot is put on its own tread, and the hips over them.
	var sole: float = _toe_height - floor_below
	character.position.y = clampf(character.position.y + sole - lowest, 0.0, 0.2) \
			* (1.0 - _on_stairs())


## How high the lower foot's sole is above the floor, in metres: 0 when
## planted, never below. For tests.
func sole_height() -> float:
	if skeleton == null:
		return 0.0
	var lowest: float = INF
	for toe_bone: String in TOE_BONES:
		var bone: int = skeleton.find_bone(_bone(toe_bone))
		var toe: Vector3 = skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin
		lowest = minf(lowest, to_local(toe).y)
	return lowest - _toe_height


## Plays the animation for [param next], blending from the last, unless it's
## already playing.
func play(next: Pose) -> void:
	if _animator == null:
		return
	_wake_hair()
	var anim: StringName = animation_for(next)
	var full: StringName = StringName("%s/%s" % [LIBRARY, anim])
	if not _animator.has_animation(full):
		return
	if next == pose and _animator.current_animation == String(full):
		return
	var cycle: float = step_cycle()
	var leaving: bool = next == Pose.WALK and pose == Pose.WALK \
			and "/Stairs_" in _animator.current_animation
	var was: StringName = StringName(_animator.current_animation.get_file())
	var changing_pace: bool = next == Pose.WALK and pose == Pose.WALK and cycle >= 0.0 \
			and _foot_down.has(was) and _foot_down.has(anim)
	var leapt: StringName = _leapt
	_leapt = &""
	pose = next
	if anim == chop_animation:
		_animator.get_animation(full).loop_mode = Animation.LOOP_LINEAR
	var climbing: bool = next == Pose.WALK and is_instance_valid(_stairs) and _stairs.is_on()
	# A blend runs at the clip's speed, and the ones for stairs play fast.
	var blend: float = blend_seconds if _next_blend < 0.0 else _next_blend
	_next_blend = -1.0
	_animator.play(full, blend * (StairFeet.BLEND if climbing else 1.0))
	if climbing or leaving:
		# Onto the stairs, off them or between their clips, on the same foot.
		_animator.seek((_stairs.gait.phase if cycle < 0.0 else cycle)
				* _animator.current_animation_length)
	elif next == Pose.WALK and leapt in [&"Leap_Left", &"Leap_Right"] and _foot_down.has(anim):
		# Out of a leap onto the foot that led, just before the middle of its step.
		var down: float = _foot_down[anim] + (0.0 if leapt == &"Leap_Left" else 0.5)
		_animator.seek(fposmod(down - LEAP_LANDS, 1.0) * _animator.current_animation_length)
	elif changing_pace:
		_animator.seek(fposmod(cycle - _foot_down[was] + _foot_down[anim], 1.0)
				* _animator.current_animation_length)
	if anim == &"Idle" and _whole_parts != null and _whole_parts.quiet_idle:
		var phase: float = float(_whole_parts.whole.hash() % 997) / 997.0
		_animator.seek(phase * _animator.current_animation_length)


## Plays a one-off action as [param as_pose]: [param length] seconds of the
## animation [param anim_name] from [param from] seconds in (all of the rest
## of it if [param length] is 0), sped up or slowed down to take
## [param seconds]. Nothing else plays until it's done. Returns whether it
## played (not without a character or that animation). [param blend] is how much of
## the clip it takes to blend in, if not [member blend_seconds].
func act(anim_name: StringName, from: float, length: float, seconds: float,
		as_pose: Pose, blend: float = -1.0) -> bool:
	if _animator == null or seconds <= 0.0:
		return false
	var full: StringName = StringName("%s/%s" % [LIBRARY, anim_name])
	if not _animator.has_animation(full):
		return false
	_wake_hair()
	if _whole and not _whole_parts.whole_from_packs.has(String(anim_name)):
		# The stretch was chosen for the packs' animation of this name; a
		# whole character's own clip is played from start to finish (unless
		# it is the packs' own, retargeted).
		from = 0.0
		length = 0.0
	var span: float = length if length > 0.0 else _animator.get_animation(full).length - from
	_animator.play(full, blend_seconds if blend < 0.0 else blend)
	_animator.seek(from, true)
	_act_speed = maxf(span, 0.01) / seconds
	_animator.speed_scale = _act_speed
	_act_left = seconds
	_act_duration = seconds
	_next_blend = -1.0
	pose = as_pose
	return true


## Whether holding something up strikes a pose from a clip (see
## [member hold_up]), not lifting the arms straight up.
func has_hold_up_pose() -> bool:
	return _animator != null and _animator.has_animation("%s/%s" % [LIBRARY, HOLD_UP_STILL])


## A clip that holds [param clip] still [param at] seconds in: every track
## keeps the one value it has then, looping, so it can be blended into and
## out of like any other move.
static func still_of(clip: Animation, at: float) -> Animation:
	var still: Animation = Animation.new()
	still.length = 0.1
	still.loop_mode = Animation.LOOP_LINEAR
	var when: float = clampf(at, 0.0, clip.length)
	for track: int in clip.get_track_count():
		var kind: Animation.TrackType = clip.track_get_type(track)
		var copy: int = still.add_track(kind)
		still.track_set_path(copy, clip.track_get_path(track))
		match kind:
			Animation.TYPE_POSITION_3D:
				still.position_track_insert_key(copy, 0.0,
						clip.position_track_interpolate(track, when))
			Animation.TYPE_ROTATION_3D:
				still.rotation_track_insert_key(copy, 0.0,
						clip.rotation_track_interpolate(track, when))
			Animation.TYPE_SCALE_3D:
				still.scale_track_insert_key(copy, 0.0, clip.scale_track_interpolate(track, when))
			Animation.TYPE_BLEND_SHAPE:
				still.blend_shape_track_insert_key(copy, 0.0,
						clip.blend_shape_track_interpolate(track, when))
			Animation.TYPE_VALUE:
				still.track_insert_key(copy, 0.0, clip.value_track_interpolate(track, when))
			_:
				still.remove_track(copy)
	return still


## Teaches a whole character the clip [param anim_name] from the file [param path],
## for something only one place needs. Returns whether they know it now.
func learn(anim_name: StringName, path: String) -> bool:
	if not _whole or _animator == null:
		return false
	var library: AnimationLibrary = _animator.get_animation_library(LIBRARY)
	if library.has_animation(anim_name):
		return true
	var source: Node = (load(path) as PackedScene).instantiate()
	var clip: Animation = whole_clip(source, anim_name, "")
	source.free()
	var hips: int = skeleton.find_bone(_bone("pelvis"))
	if clip == null or hips < 0:
		return false
	var motion: float = skeleton.motion_scale if skeleton.motion_scale > 0.0 else 1.0
	_fit_whole_clip(clip, skeleton.get_bone_rest(hips).origin, motion)
	_proportion(clip, _whole_parts)
	return library.add_animation(anim_name, clip) == OK


## The animation [param anim_name], or null.
func clip_of(anim_name: StringName) -> Animation:
	var full: StringName = StringName("%s/%s" % [LIBRARY, anim_name])
	return _animator.get_animation(full) \
			if _animator != null and _animator.has_animation(full) else null


## How long the animation [param anim_name] is, in seconds, or 0 if there's
## no such animation.
func clip_length(anim_name: StringName) -> float:
	var full: StringName = _full_name(anim_name)
	if _animator == null or not _animator.has_animation(full):
		return 0.0
	return _animator.get_animation(full).length


## How far into the animation playing now it is, in seconds.
func clip_time() -> float:
	if _animator == null or _animator.current_animation == "":
		return 0.0
	return _animator.current_animation_position


# A move's name in whichever library it names, or the character's own.
func _full_name(anim_name: StringName) -> StringName:
	return anim_name if anim_name.contains("/") \
			else StringName("%s/%s" % [LIBRARY, anim_name])


## The name of the animation playing now, or &"" if none is.
func current_clip() -> StringName:
	if _animator == null:
		return &""
	return StringName(String(_animator.current_animation).trim_prefix(LIBRARY + "/"))


## [param anim_name] with an arm that's holding something left as the
## [code]Idle[/code] has it, so what's in the hand isn't swung through them.
## Returns the name to play: [param anim_name] itself if neither hand is full.
func keeping_hands(anim_name: StringName, left: bool, right: bool) -> StringName:
	if not (left or right) or _animator == null or not _animator.has_animation_library(LIBRARY):
		return anim_name
	var library: AnimationLibrary = _animator.get_animation_library(LIBRARY)
	var name_kept: StringName = StringName("%s_keeping%s%s" % [anim_name,
			"L" if left else "", "R" if right else ""])
	if library.has_animation(name_kept):
		return name_kept
	if not library.has_animation(anim_name) or not library.has_animation(&"Idle"):
		return anim_name
	var idle: Animation = library.get_animation(&"Idle")
	var kept: Animation = library.get_animation(anim_name).duplicate() as Animation
	for track: int in kept.get_track_count():
		if kept.track_get_type(track) != Animation.TYPE_ROTATION_3D:
			continue
		var path: NodePath = kept.track_get_path(track)
		var bone: String = path.get_concatenated_subnames()
		if not _is_arm(path) or not ((left and bone.begins_with("Left")) \
				or (right and bone.begins_with("Right"))):
			continue
		var source: int = idle.find_track(path, Animation.TYPE_ROTATION_3D)
		if source < 0 or idle.track_get_key_count(source) == 0:
			continue
		for key: int in kept.track_get_key_count(track):
			kept.track_set_key_value(track, key, idle.track_get_key_value(source, 0))
	library.add_animation(name_kept, kept)
	return name_kept


## Holds the character still [param at] seconds into the animation
## [param anim_name], until something else plays.
## Returns whether there's such an animation.
func hold(anim_name: StringName, at: float) -> bool:
	var full: StringName = StringName("%s/%s" % [LIBRARY, anim_name])
	if _animator == null or not _animator.has_animation(full):
		return false
	_animator.play(full, 0.0)
	_animator.seek(at, true)
	_animator.pause()
	set_process(false)
	_ease_fingers(100.0)
	# A still is a still: the hair rests as the model has it, not mid-swing
	# from the jump into the pose or stirring in the wind.
	_settle_hair(true)
	return true


## Cuts [param anim_name] short, if it's the action playing (see [method act]).
## [param blend] is how long the next stance takes to blend in, if not [member blend_seconds].
func stop_acting(anim_name: StringName, blend: float = -1.0) -> void:
	if _act_left > 0.0 and current_clip() == anim_name:
		_act_left = 0.0
		_next_blend = blend


## Whether an action is playing (see [method act]).
func is_acting() -> bool:
	return _act_left > 0.0


## A cutscene's pose (#328): plays the animation [param anim_name] by name and
## keeps the move driver (walk, idle, strike) from playing over it. [param mode]
## is &"" to play it once and go back to idle, &"hold" to play it once and
## freeze on its last frame, or &"loop" to go round. The pose lasts until
## [method direct] is called again or [method release_pose]. Returns whether
## it started (not without a character or that animation). For a loop that is best joined part
## way round, [param from] is how many seconds in to start and [param over] how long to take
## getting there, if not [member blend_seconds].
func direct(anim_name: StringName, mode: StringName = &"", from: float = 0.0,
		over: float = -1.0) -> bool:
	var full: StringName = _full_name(anim_name)
	if _animator == null or not _animator.has_animation(full):
		return false
	_restore_loop()
	_wake_hair()
	var clip: Animation = _animator.get_animation(full)
	# The clip is shared with whatever else plays it, so its own looping is
	# put back when the pose is over.
	_directed_clip = clip
	_directed_loop = clip.loop_mode
	clip.loop_mode = Animation.LOOP_LINEAR if mode == &"loop" else Animation.LOOP_NONE
	_act_left = 0.0
	_directed = true
	_directed_to_idle = mode != &"hold" and mode != &"loop"
	_animator.speed_scale = 1.0
	# Give the hands time to come together after sitting down.
	var clasp: bool = anim_name == &"Sitting_Talking" \
			and _animator.assigned_animation == StringName("%s/Sitting_Enter" % LIBRARY)
	# So do two people leaning on each other: they sit up, they don't snap up.
	var leaning: bool = _is_twins_bench(anim_name) \
			or _is_twins_bench(_animator.assigned_animation.trim_prefix("%s/" % LIBRARY))
	var blend: float = 0.42 if clasp or leaning else blend_seconds
	# Sitting down runs on into it while the weight is still settling.
	if leaning and _animator.assigned_animation == StringName("%s/Sitting_Enter" % LIBRARY):
		blend = 0.65
	if over >= 0.0:
		blend = over
	if _is_carried(anim_name):
		_start_carry()
		# Stopping forgets the blend: the carry does that.
		_animator.stop(true)
		blend = 0.0
	_animator.play(full, blend)
	if from > 0.0:
		_animator.seek(from, true)
	return true


## Stops the directed clip where it is until it is directed again. The pose holds while
## the hair goes on moving, unlike [method hold].
func still_direct() -> void:
	if _directed and _animator != null:
		_animator.speed_scale = 0.0


## Puts a clip played by [method direct] where it is [param elapsed] seconds
## after it started, with no blend into it: for a film joined part way (#602).
func settle_direct(elapsed: float) -> void:
	if not _directed or _animator == null or _animator.assigned_animation.is_empty():
		return
	var clip: StringName = _animator.assigned_animation
	var animation: Animation = _animator.get_animation(clip)
	var at: float = fposmod(elapsed, animation.length) \
			if animation.loop_mode == Animation.LOOP_LINEAR else minf(elapsed, animation.length)
	# Stopping is what forgets the blend; the clip is then started where it was.
	_animator.stop(true)
	_animator.play(clip, 0.0)
	_animator.seek(at, true)
	if _carry != null:
		_carry.forget()
	_settle_hair(false)


## Turns the head towards [member watch], from the clip's own head (0) to
## looking straight at it (1), over [param seconds], easing in and out the way
## a head does. A head that reaches its new angle in a single frame reads as a
## machine, so give this a moment rather than setting [member head_turn].
func turn_head(to: float, seconds: float = 0.0) -> void:
	var goal: float = clampf(to, 0.0, 1.0)
	if _head != null:
		_head.upright = is_instance_valid(watch) and goal > 0.0
		_head.progress = 1.0
		if seconds > 0.0:
			_head.previous_target = _head.target
			if head_turn <= 0.0 and is_instance_valid(watch):
				_head.previous_target = FacePerformer.look_point(watch)
			_head.progress = 0.0
	if seconds <= 0.0:
		_head_turn_seconds = 0.0
		head_turn = goal
		return
	_head_turn_from = head_turn
	_head_turn_goal = goal
	_head_turn_seconds = seconds
	_head_turn_gone = 0.0


## Gives the move driver the character back after [method direct]. [param over] is how long the
## next stance takes to blend in, if not [member blend_seconds].
func release_pose(over: float = -1.0) -> void:
	if over >= 0.0:
		_next_blend = over
	if is_carried():
		_start_carry()
	_directed = false
	_restore_loop()


## Whether something holds both hands, as a scene does to pour from a pot.
## Whatever was in them is put away until they're free.
func both_hands_taken() -> bool:
	if skeleton == null:
		return false
	var sides: Dictionary[String, bool] = {}
	for node: Node in skeleton.get_children():
		var hold: HandHold = node as HandHold
		if hold != null and hold.amount > 0.0 and not hold.is_queued_for_deletion():
			sides[hold.side] = true
	return sides.size() == 2


## Whether a cutscene is holding the character in a pose (see [method direct]).
func is_directed() -> bool:
	return _directed


## Whether a hand is out to a door or a lock, with nothing else in it (see
## [method Player3D.reach_out]).
func is_reaching_out() -> bool:
	return _act_left > 0.0 and _animator != null \
			and _animator.current_animation == "%s/Reach_Use" % LIBRARY


## The centre of a closed grip in the hand node's axes. Wrist origins differ
## even on the two playable rigs. Measure from the middle knuckle instead.
func palm_contact(left: bool) -> Vector3:
	var hand: Node3D = left_hand if left else right_hand
	if not _has_fingers or not _hand_bones.has(hand):
		return Vector3.ZERO
	var index: int = skeleton.find_bone(_bone("middle_01_l" if left else "middle_01_r"))
	var wrist: int = _hand_bones[hand]
	if index < 0 or wrist < 0:
		return Vector3.ZERO
	var root: Transform3D = skeleton.global_transform
	var at: Transform3D = root * skeleton.get_bone_global_rest(wrist)
	var knuckle: Vector3 = root * skeleton.get_bone_global_rest(index).origin
	var axes: Basis = at.basis.orthonormalized() * _hand_fixes[hand]
	return axes.inverse() * (knuckle - at.origin) \
			+ Vector3(0.019 if left else -0.019, -0.016, -0.006)


## Where the middle of the knife's handle lies in the right hand's space, closed on as
## this body's own hand does. Zero for a figure without fingers.
func knife_contact() -> Vector3:
	var palm: Vector3 = palm_contact(false)
	return palm if palm.is_zero_approx() or _whole_parts == null else palm + _whole_parts.knife_seat


## The same for the handle of a pan in the left hand.
func pan_contact() -> Vector3:
	var palm: Vector3 = palm_contact(true)
	return palm if palm.is_zero_approx() or _whole_parts == null else palm + _whole_parts.pan_seat


## Where [param hand] (a hand, [member back] or [member belt]) is on the body as it stands this
## moment. The player's are only put there as the body is drawn, so straight after the player is
## moved or turned they are still where they were (#1102).
func hand_now(hand: Node3D) -> Transform3D:
	if not _hands_lie.has(hand) or not is_instance_valid(skeleton) \
			or not skeleton.is_inside_tree():
		return hand.global_transform
	return skeleton.global_transform * _hands_lie[hand]


## Whether walking is quick enough to be a run (see [member run_from]), and
## there's a run to play. A figure with no [member player] goes by the
## [member walking_speed] it's given: Clem leading you at a run.
func is_running() -> bool:
	if _run_stride_speed <= 0.0:
		return false
	if player == null:
		return walks and walking_speed >= run_from
	if is_instance_valid(_posture) and is_instance_valid(player.lock_target) \
			and not player.is_sprinting():
		return false
	var pace: float = player.travel.length() if not player.travel.is_zero_approx() else player.move_speed
	return pace >= run_from or _stride_change.pivoting()


## Whether the player's run is a sprint, and there's a sprint to play. It waits until they're nearer
## to full tilt than to the run: its stride is too long for less.
func is_sprinting() -> bool:
	if _sprint_stride_speed <= 0.0 or player == null or not player.is_sprinting() or not is_running():
		return false
	return player.travel.length() > player.speed * lerpf(1.0, player.sprint_factor, 0.5)


## The animation played for [param of].
func animation_for(of: Pose) -> StringName:
	match of:
		Pose.WALK:
			if is_instance_valid(_stairs) and _stairs.is_on() and _animator != null:
				var climbing: StringName = _stairs.clip()
				if _animator.has_animation("%s/%s" % [LIBRARY, climbing]):
					return climbing
			if is_sprinting():
				return sprint_animation
			# A quick walk is a run, if there's a run to play.
			if is_running() and _animator != null \
					and _animator.has_animation("%s/%s" % [LIBRARY, run_animation]):
				return run_animation
			return walk_animation
		Pose.STRIKE:
			return strike_animation
		Pose.PARRY:
			return PAN_PARRY if clip_length(PAN_PARRY) > 0.0 else parry_animation
		Pose.CHARGE:
			return charge_animation
	if chopping and _animator != null \
			and _animator.has_animation("%s/%s" % [LIBRARY, chop_animation]):
		return chop_animation
	return idle_animation


## How fast to play the walk so its feet keep pace with walking at
## [param speed] metres per second, for a walk made for [param clip_speed]:
## faster than normal for a quicker walk, slower for a slower one. 1 if the
## walk's speed isn't known.
static func walk_playback(speed: float, clip_speed: float) -> float:
	if clip_speed <= 0.0 or speed <= 0.0:
		return 1.0
	return clampf(speed / clip_speed, 0.3, 4.0)


## The speed the walk (or the run, when running) was made for, in metres
## per second (see [method walk_playback]). 0 without a character or a walk.
func stride_speed() -> float:
	if is_sprinting():
		return _sprint_stride_speed
	return _run_stride_speed if is_running() else _stride_speed


# From here the arms come away from the board, instead of being somewhere else a frame later.
func _leave_board() -> void:
	var here: Transform3D = global_transform.orthonormalized().affine_inverse()
	_board_left = _chop_arm.amount
	_board_hand = here * Transform3D(_chop_arm.wrist_basis, _chop_arm.target)
	_board_guide = here * _arm.target
	if _head != null:
		_head.amount = head_turn
	_arm.grip = hand_grip
	if _board_left <= 0.0:
		_come_off_board(0.0)


func _come_off_board(delta: float) -> void:
	_board_left = move_toward(_board_left, 0.0, delta * BOARD_LEAVES)
	# Whatever else wants the arms has them at once.
	if _directed or reach > 0.0 or hold_up > 0.0 or grip > 0.0 or _brace_left > 0.0 \
			or is_instance_valid(reach_for):
		_board_left = 0.0
	var weight: float = smoothstep(0.0, 1.0, _board_left)
	var here: Transform3D = global_transform.orthonormalized()
	_chop_lean = move_toward(_chop_lean, 0.0, delta * 0.2) if weight > 0.0 else 0.0
	_chop_arm.amount = weight
	_chop_arm.target = here * _board_hand.origin
	_chop_arm.wrist_basis = here.basis * _board_hand.basis
	_arm.amount = maxf(weight, reach)
	_arm.target = here * _board_guide
	if is_instance_valid(_duellist):
		_duellist.board_grip(Basis.IDENTITY.slerp(_board_turn, weight),
				palm_contact(false).lerp(_board_pivot, weight))
	if weight <= 0.0:
		_chop_arm.elbow_pole = Vector3.ZERO
		_chop_arm.orient_wrist = false
		_chop_arm.forearm_twist = 0.0
		_arm.elbow_pole = Vector3.ZERO
		_arm.palm_down = false


## Whether this body has a cook's hold on the knife made for its own hand.
func _holds_as_a_cook() -> bool:
	return _whole_parts != null and not _whole_parts.board_hand.is_empty()


## Keep the knife poised between cuts. The board can move with the ship.
func pose_chop(board: Node3D, through: float, delta: float, flat: bool = false) -> void:
	if _chop_arm == null or not chopping:
		return
	var lift: float = smoothstep(0.0, 0.21, through)
	var strike: float = clampf((through - 0.21) / (CHOP_CONTACT - 0.21), 0.0, 1.0)
	var return_up: float = smoothstep(0.50, 0.93, through)
	var arc: float = 0.46 + 0.54 * lift - strike * strike + 0.46 * return_up
	var weight: float = minf(1.0, _chop_arm.amount + delta * BOARD_TAKES)
	if board_lift > 0.0 and _head != null:
		_head.target = board.global_position
		_head.amount = 0.57 * weight
	_chop_lean = (0.055 - 0.035 * arc) * weight
	var frame: Basis = board.global_basis.orthonormalized()
	# Keep the blade running away from the player, on the right of the
	# curled guide hand. Rock the heel higher than the tip on the lift.
	_chop_arm.amount = weight
	_chop_arm.elbow_pole = frame * Vector3(0.5, 0.32, 0.88)
	# Down through what's on the board at the bottom of the stroke, not stopping over it.
	_chop_arm.target = board.to_global(Vector3(0.042,
			0.054 + 0.15 * arc - (CHOP_SINKS if flat else 0.0) * (1.0 - arc), 0.184 + 0.012 * arc))
	_chop_arm.orient_wrist = true
	var fix: Basis = _hand_fixes.get(right_hand, Basis.IDENTITY)
	# One grip for the whole stroke. Move the hand and blade together so
	# lifting the elbow doesn't twist the handle inside the fingers.
	var grip_pose: Basis = Basis.from_euler(Vector3(-0.70, -0.76, 0.82))
	var palm: Vector3 = palm_contact(false)
	var rock: Basis = Basis(Vector3.RIGHT, -0.085 * arc)
	if _holds_as_a_cook():
		grip_pose = BOARD_HAND.orthonormalized()
		palm = _whole_parts.board_palm
		_chop_arm.forearm_twist = 0.8
		_chop_arm.elbow_pole = frame * Vector3(0.4, 1.0, 0.3)
		var handle: Vector3 = BOARD_HANDLE + Vector3(0.0,
				0.15 * arc - (CHOP_SINKS if flat else 0.0) * (1.0 - arc), 0.012 * arc)
		_chop_arm.target = board.to_global(handle) - frame * rock * grip_pose * palm
	_chop_arm.wrist_basis = frame * rock * grip_pose * fix.inverse()
	if _duellist != null:
		_board_turn = grip_pose.inverse() * Basis(Vector3.RIGHT, -PI)
		_board_pivot = palm
		_duellist.board_grip(Basis.IDENTITY.slerp(_board_turn, weight),
				palm_contact(false).lerp(palm, weight))
	_arm.amount = weight
	_arm.elbow_pole = frame * Vector3(-0.55, -0.6, 1.0)
	_arm.palm_down = true
	_arm.grip = 0.62 * weight
	_arm.target = board.to_global(CHOP_GUIDE_FLAT if flat else CHOP_GUIDE)


## Where the treasure sits while it's held up: between the two hands as
## they really are (the arms reach towards [method hold_up_point] but stop
## where their length does), a little above them. Without hands, the
## [method hold_up_point].
func held_point() -> Vector3:
	if right_hand == null or left_hand == null:
		return hold_up_point()
	var between: Vector3 = (right_hand.global_position + left_hand.global_position) / 2.0
	return between + Vector3.UP * 0.08


## Where something held up is held, in the world: above the head, a little
## in front (see [member hold_up]). Without a character, over the greybox.
func hold_up_point() -> Vector3:
	var forward: Vector3 = -global_basis.z.normalized()
	if skeleton == null:
		return global_position + Vector3.UP * 2.0 + forward * hold_up_forward
	var head: int = skeleton.find_bone("Head")
	if head == -1:
		return global_position + Vector3.UP * 2.0 + forward * hold_up_forward
	var at: Vector3 = skeleton.global_transform * skeleton.get_bone_global_pose(head).origin
	return at + Vector3.UP * hold_up_height + forward * hold_up_forward


## What to play: a strike, a charge or a parry wins over walking, and
## walking over standing still.
static func pose_for(walking: bool, striking: bool, parrying: bool,
		charging: bool = false) -> Pose:
	if striking:
		return Pose.STRIKE
	if charging:
		return Pose.CHARGE
	if parrying:
		return Pose.PARRY
	if walking:
		return Pose.WALK
	return Pose.IDLE


## The parts of [param body] moved mostly by the [param keep] bones: the
## head and neck off a whole body. A triangle is kept if every corner's
## strongest bone is one of them. [param skin] names the bones.
static func cut_out(body: ArrayMesh, skin: Skin, keep: PackedStringArray) -> ArrayMesh:
	var cut: ArrayMesh = ArrayMesh.new()
	for surface: int in body.get_surface_count():
		var arrays: Array = body.surface_get_arrays(surface)
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		if bones.is_empty() or vertices.is_empty():
			continue
		@warning_ignore("integer_division")
		var per_vertex: int = bones.size() / vertices.size()
		# Which vertices are mostly moved by a kept bone.
		var kept_vertex: PackedByteArray = []
		kept_vertex.resize(vertices.size())
		for vertex: int in vertices.size():
			var strongest: int = 0
			for k: int in per_vertex:
				if weights[vertex * per_vertex + k] > weights[vertex * per_vertex + strongest]:
					strongest = k
			var bind: int = bones[vertex * per_vertex + strongest]
			kept_vertex[vertex] = 1 if keep.has(String(skin.get_bind_name(bind))) else 0
		var kept: PackedInt32Array = []
		for corner: int in range(0, indices.size(), 3):
			var a: int = indices[corner]
			var b: int = indices[corner + 1]
			var c: int = indices[corner + 2]
			if kept_vertex[a] == 1 and kept_vertex[b] == 1 and kept_vertex[c] == 1:
				kept.append_array([a, b, c])
		if kept.is_empty():
			continue
		arrays[Mesh.ARRAY_INDEX] = kept
		# Extra per-vertex data the packs carry and we don't draw.
		for custom: int in [Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_CUSTOM2,
				Mesh.ARRAY_CUSTOM3]:
			arrays[custom] = null
		var flags: int = body.surface_get_format(surface) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		cut.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
		cut.surface_set_material(cut.get_surface_count() - 1, body.surface_get_material(surface))
	return cut


## A copy of [param animation] that moves the skeleton at [param skeleton_path]
## (from the [AnimationPlayer]'s root), with only rotations, plus positions
## for the [constant MOVING_BONES]. Those positions are multiplied by
## [param height_ratio]: our hips' height over the animated skeleton's, so a
## body with longer legs isn't pushed into the floor (or lifted off it).
static func retarget(animation: Animation, skeleton_path: NodePath,
		height_ratio: float = 1.0) -> Animation:
	var copy: Animation = animation.duplicate(true) as Animation
	for track: int in range(copy.get_track_count() - 1, -1, -1):
		var path: NodePath = copy.track_get_path(track)
		var bone: String = String(path.get_concatenated_subnames())
		var kind: Animation.TrackType = copy.track_get_type(track)
		var keeps: bool = kind == Animation.TYPE_ROTATION_3D \
				or (kind == Animation.TYPE_POSITION_3D and MOVING_BONES.has(bone))
		if bone.is_empty() or not keeps:
			copy.remove_track(track)
			continue
		copy.track_set_path(track, NodePath("%s:%s" % [skeleton_path, bone]))
		if kind == Animation.TYPE_POSITION_3D and height_ratio != 1.0:
			for key: int in copy.track_get_key_count(track):
				var at: Vector3 = copy.track_get_key_value(track, key)
				copy.track_set_key_value(track, key, at * height_ratio)
	return copy


## A whole character's (Meshy's) name for the bone the packs call
## [param pack_name]; the name itself if it has no other.
static func whole_bone(pack_name: String) -> String:
	if WHOLE_BONES.has(pack_name):
		return WHOLE_BONES[pack_name]
	return pack_name


## Gives the body meshes among [param meshes] (not the clothes, whose
## names start "Outfit_") [param eyes] to draw shut. Returns the meshes
## they're on, which need telling where the head is; none without eyes.
static func draw_closed_eyes(meshes: Array[MeshInstance3D], eyes: ClosedEyes) -> Array[MeshInstance3D]:
	var drawn: Array[MeshInstance3D] = []
	if eyes == null:
		return drawn
	for mesh_node: MeshInstance3D in meshes:
		if String(mesh_node.name).begins_with("Outfit_") or mesh_node.mesh == null:
			continue
		for surface: int in mesh_node.mesh.get_surface_count():
			var material: ShaderMaterial = mesh_node.get_active_material(surface) as ShaderMaterial
			if material != null:
				eyes.apply(material)
		drawn.append(mesh_node)
	return drawn


## What a whole character built from [param parts] wears: the outfit
## called [param called] (its everyday one if it has none by that name), or
## nothing over what its model was made in when [param bare].
static func outfit_for(parts: CharacterParts, bare: bool,
		called: StringName = &"") -> CharacterOutfit:
	return null if bare else parts.outfit_named(called)


## The model a whole character built from [param parts] is drawn from,
## wearing [param outfit]: the outfit's own, if it's a whole model of its own
## and its file is there ([method CharacterOutfit.is_model]), or else the
## character's body ([member CharacterParts.whole]).
static func model_for(parts: CharacterParts, outfit: CharacterOutfit) -> String:
	if outfit != null and outfit.is_model():
		return outfit.model
	return parts.whole


## The pieces put on the model [method model_for] picks: the outfit's, or
## none on an outfit that is a model of its own.
static func pieces_for(outfit: CharacterOutfit) -> CharacterOutfit:
	if outfit != null and outfit.is_model():
		return null
	return outfit


## A copy of the clip for the animation [param anim_name] in [param source]
## (an instanced animation file): the clip called [param wanted]; with none
## wanted, the clip of the animation's own name, or else the file's first
## clip. Null if there's no such clip.
static func whole_clip(source: Node, anim_name: StringName, wanted: String) -> Animation:
	var first: Animation = null
	for found: Node in source.find_children("*", "AnimationPlayer", true, false):
		var animator: AnimationPlayer = found as AnimationPlayer
		for clip_name: StringName in animator.get_animation_list():
			if clip_name == &"RESET":
				continue
			var named: bool = String(clip_name) == wanted if not wanted.is_empty() \
					else clip_name == anim_name
			if named:
				return animator.get_animation(clip_name).duplicate(true) as Animation
			if first == null and wanted.is_empty():
				first = animator.get_animation(clip_name)
	return first.duplicate(true) as Animation if first != null else null


## A copy of [param body] whose points inside [param box] (in the mesh's own
## space) have no red in their vertex colour, and every other point is
## white: the loose hair an outfit that tucks hair in hides (see
## [member CharacterParts.whole_loose_hair]).
static func mark_loose_hair(body: ArrayMesh, box: AABB, twin_detail: bool = false) -> ArrayMesh:
	var marked: ArrayMesh = ArrayMesh.new()
	# The face's shapes (blink, mouth) must survive the copy.
	for shape: int in body.get_blend_shape_count():
		marked.add_blend_shape(body.get_blend_shape_name(shape))
	marked.blend_shape_mode = body.blend_shape_mode
	for surface: int in body.get_surface_count():
		var arrays: Array = body.surface_get_arrays(surface)
		var shapes: Array = body.surface_get_blend_shape_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var colours: PackedColorArray = PackedColorArray()
		colours.resize(vertices.size())
		for at: int in vertices.size():
			colours[at] = Color.BLACK if box.has_point(vertices[at]) else Color.WHITE
		if twin_detail:
			var surface_name: String = body.surface_get_name(surface)
			if surface_name == "Material_0" or surface_name.contains("Face_00_SKIN"):
				_mark_twin(vertices, colours, surface_name != "Material_0")
		arrays[Mesh.ARRAY_COLOR] = colours
		var flags: int = body.surface_get_format(surface) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		marked.add_surface_from_arrays(body.surface_get_primitive_type(surface), arrays, shapes, {},
				flags)
		marked.surface_set_material(surface, body.surface_get_material(surface))
		marked.surface_set_name(surface, body.surface_get_name(surface))
	return marked


# Rest coordinates stay attached to the skin through every pose and expression.
# Keep red for tucked hair. Green controls flex, blue bounds the scarf. On the
# separate face surface use GBA for the cheek plane and front mask instead.
static func _mark_twin(vertices: PackedVector3Array, colours: PackedColorArray,
		face_skin: bool) -> void:
	for i: int in vertices.size():
		var v: Vector3 = vertices[i]
		if face_skin:
			colours[i] = Color(1.0, clampf(0.5 + v.x * 4.0, 0.0, 1.0),
					clampf(0.5 + (v.y - 1.22) * 5.0, 0.0, 1.0), smoothstep(0.01, 0.05, v.z))
			continue
		var crown: float = smoothstep(1.33, 1.45, v.y)
		var fringe: float = smoothstep(0.072, 0.115, v.z) * smoothstep(1.24, 1.29, v.y)
		var locks: float = smoothstep(0.095, 0.15, absf(v.x)) * smoothstep(1.145, 1.21, v.y)
		var nape: float = smoothstep(0.082, 0.105, -v.z) * smoothstep(1.15, 1.18, v.y)
		nape *= 1.0 - smoothstep(1.18, 1.27, v.y)
		var flex: float = maxf(maxf(crown, nape), maxf(locks, fringe)) * 0.58
		var scarf: float = smoothstep(0.98, 1.015, v.y) * (1.0 - smoothstep(1.14, 1.16, v.y))
		colours[i] = Color(colours[i].r, flex, scarf, 1.0)


## Whether a whole character's clip for the animation [param anim_name] plays
## once (a strike or a tumble) and doesn't loop.
static func plays_once(anim_name: StringName) -> bool:
	for start: String in ONCE_CLIPS:
		if String(anim_name).begins_with(start):
			return true
	return false


## How high [param rig]'s hips are at rest, or 0 if it has none.
static func hip_height(rig: Skeleton3D) -> float:
	var hips: int = rig.find_bone("pelvis")
	return rig.get_bone_global_rest(hips).origin.y if hips >= 0 else 0.0


func _build(parts: CharacterParts) -> void:
	if parts.is_whole():
		_build_whole(parts)
		return
	character = (load(parts.outfit) as PackedScene).instantiate() as Node3D
	add_child(character)
	# The packs face +Z; our forward is -Z.
	character.rotation.y = PI
	character.scale = Vector3.ONE * body_scale
	skeleton = character.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	# Measured on the outfit alone: its boots are what stand on the floor.
	_toe_height = _rest_toe_height()
	_fit_knees()
	_add_head(parts.head_from)
	if not parts.hair.is_empty():
		_add_meshes(parts.hair, parts.hair_colour)
	if not parts.eyebrows.is_empty():
		_add_meshes(parts.eyebrows, parts.hair_colour)
	skeleton.set_bone_pose_scale(skeleton.find_bone("Head"), Vector3.ONE * head_scale)
	_animator = AnimationPlayer.new()
	character.add_child(_animator)
	_animator.add_animation_library(LIBRARY, _library(_animator.get_node(_animator.root_node)))
	# The charge's stance is held as long as the button is: round and round.
	var stance: StringName = StringName("%s/%s" % [LIBRARY, charge_animation])
	if _animator.has_animation(stance):
		_animator.get_animation(stance).loop_mode = Animation.LOOP_LINEAR
	right_hand = _hand("hand_r")
	left_hand = _hand("hand_l")
	var spine: BoneAttachment3D = _hand("spine_03")
	back = Node3D.new()
	back.name = "Back"
	spine.add_child(back)
	back.basis = _upright_fix(skeleton.find_bone("spine_03"))
	belt = Node3D.new()
	belt.name = "Belt"
	_hand("pelvis").add_child(belt)
	belt.basis = _upright_fix(skeleton.find_bone("pelvis"))
	_stride_speed = _measure_stride(walk_animation)
	_run_stride_speed = _measure_stride(run_animation)
	_sprint_stride_speed = _measure_stride(sprint_animation)
	_show_eyes()
	_arm = ArmReach.new()
	_arm.name = "ArmReach"
	_arm.amount = reach
	_arm.grip = hand_grip
	skeleton.add_child(_arm)
	_lifts.clear()
	for side: String in ["_l", "_r"]:
		var lift: ArmReach = ArmReach.new()
		lift.name = "HoldUp" + side.to_upper()
		lift.upper_bone = StringName("upperarm" + side)
		lift.lower_bone = StringName("lowerarm" + side)
		lift.hand_bone = StringName("hand" + side)
		lift.shoulder_bone = StringName("clavicle" + side)
		lift.side = side
		lift.amount = hold_up
		skeleton.add_child(lift)
		_lifts.append(lift)
	_chop_arm = ArmReach.new()
	_chop_arm.name = "ChopArm"
	_chop_arm.upper_bone = &"upperarm_r"
	_chop_arm.lower_bone = &"lowerarm_r"
	_chop_arm.hand_bone = &"hand_r"
	_chop_arm.side = "_r"
	_chop_arm.shoulder_bone = &"clavicle_r"
	_chop_arm.shoulder_share = 0.15
	_give_fingers(_chop_arm, RELAXED_GRIP)
	skeleton.add_child(_chop_arm)
	_head = HeadLook.new()
	_head.name = "HeadLook"
	_head.amount = head_turn
	skeleton.add_child(_head)
	_legs = FloatingLegs.new()
	_legs.name = "FloatingLegs"
	_legs.amount = afloat
	skeleton.add_child(_legs)
	pose = Pose.IDLE
	play(Pose.IDLE)
	_hold_chosen()


## The bone this character's skeleton has for [param pack_name], the packs'
## name for it ([code]upperarm_l[/code]).
func bone_name(pack_name: String) -> String:
	return _bone(pack_name)


## The skeleton's own name for each finger bone, by the packs' name, if it
## has finger bones (#290); empty if it hasn't.
func finger_bones() -> Dictionary[String, String]:
	var none: Dictionary[String, String] = {}
	return _whole_bones if _has_fingers else none


# The bone a whole character has for [param pack_name], the packs' name for
# it; the name itself for a character built from the packs.
func _bone(pack_name: String) -> String:
	if not _whole:
		return pack_name
	return _whole_bones[pack_name] if _whole_bones.has(pack_name) else pack_name


# Builds a whole character (a Meshy model): a [ThirdPartyModel] draws it in
# its outfit, and this plays its own clips on it. Its model can be dressed
# again while the game runs (a new outfit, the painted look switching on),
# which makes a new skeleton: [method _hook_whole] wires this to whichever is
# showing. Its hands are nodes of ours that follow the hand bones, so what
# they hold outlives the model being dressed again.
func _build_whole(parts: CharacterParts) -> void:
	_whole = true
	_whole_parts = parts
	var dresser: ThirdPartyModel = ThirdPartyModel.new()
	dresser.name = "Whole"
	var wearing: CharacterOutfit = outfit_for(parts, undressed, outfit_name)
	dresser.path = model_for(parts, wearing)
	dresser.outfit = pieces_for(wearing)
	# Always stylised: the body under the clothes is only left undrawn by the
	# stylised look's shader, so drawn as made its feet show through its boots.
	dresser.style = _whole_parts.whole_style if _whole_parts.whole_style != null else WHOLE_STYLE
	# Meshy models face +Z; our forward is -Z.
	dresser.rotation.y = PI
	dresser.scale = Vector3.ONE * parts.whole_scale
	character = dresser
	add_child(dresser)
	right_hand = _whole_hand("HandR")
	left_hand = _whole_hand("HandL")
	back = _whole_hand("Back")
	belt = _whole_hand("Belt")
	dresser.dressed.connect(func(_shown: bool) -> void: _hook_whole())
	_hook_whole()
	pose = Pose.IDLE
	play(Pose.IDLE)
	_hold_chosen()


func _whole_hand(called: String) -> Node3D:
	var hand: Node3D = Node3D.new()
	hand.name = called
	# The hand is put where the wrist is drawn, each time it's drawn (see [method
	# _place_hands]). Smoothing it again, or going along with a body that is
	# smoothed, would trail what it holds behind the fingers.
	if player != null:
		hand.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		hand.top_level = true
	add_child(hand)
	_hand_fixes[hand] = Basis.IDENTITY
	_hand_bones[hand] = -1
	return hand


# Tells [param reach] about the whole character's finger bones, if it has
# them: what they're called, which way they close, and how relaxed the hand
# rests ([constant RELAXED_GRIP]) with a clip that doesn't move the fingers.
func _give_fingers(arm: ArmReach, relaxed: float) -> void:
	if not _has_fingers:
		return
	arm.finger_names = _whole_bones
	# The finger bones close about their own +X.
	arm.curl_axis = FINGER_CURL_AXIS
	arm.thumb_axis = THUMB_CURL_AXIS
	arm.finger_curl = FINGER_CURL
	arm.thumb_curl = THUMB_CURL
	arm.relaxed_grip = relaxed
	arm.easing = _easing
	arm.resting = _resting


# A character whose head has blend shapes (a VRoid head) gets a [ShapeFace], so
# its cutscenes can give it moods and gazes (#415). One is enough: it finds the
# shapes again when the character is dressed afresh.
func _wire_face(personal: ShaderMaterial) -> void:
	var mouth: ShaderMaterial = personal if _whole_parts.fern_mouth else null
	var eyes: ShaderMaterial = personal if _whole_parts.eye_shape.x > 0.0 else null
	if Engine.is_editor_hint():
		return
	var existing: ShapeFace = get_node_or_null("Face") as ShapeFace
	if existing != null:
		existing.mouth_material = mouth
		existing.eye_material = eyes
		return
	if not ShapeFace.has_shapes(skeleton):
		return
	var face: ShapeFace = ShapeFace.new()
	face.name = "Face"
	face.model = self
	face.mouth_material = mouth
	face.eye_material = eyes
	if _whole_parts != null and _whole_parts.quiet_idle:
		face.quiet_rest(_whole_parts.whole.hash())
	add_child(face)


# Wires this to the whole character's model as it now stands: its skeleton,
# an animator with its moves, its hands and what moves its arms and head.
func _hook_whole() -> void:
	var dresser: ThirdPartyModel = character as ThirdPartyModel
	if dresser == null or dresser.model == null:
		return
	var skeletons: Array[Node] = dresser.model.find_children("*", "Skeleton3D", true, false)
	if skeletons.is_empty():
		return
	# Already wired to this very skeleton (the model says it's dressed more
	# than once as it puts its outfit on).
	if skeletons[0] == skeleton and is_instance_valid(_animator):
		return
	skeleton = skeletons[0] as Skeleton3D
	# Retargeted on import, its bones have the humanoid's names.
	_whole_bones = PROFILE_BONES if skeleton.find_bone(PROFILE_BONES["upperarm_l"]) >= 0 \
			else WHOLE_BONES
	_has_fingers = _whole_bones == PROFILE_BONES \
			and skeleton.find_bone(PROFILE_FINGERS["index_01_l"]) >= 0
	if _has_fingers:
		var with_fingers: Dictionary[String, String] = PROFILE_BONES.duplicate()
		with_fingers.merge(PROFILE_FINGERS)
		_whole_bones = with_fingers
	_finger_joints.clear()
	_clip_fingers.clear()
	_easing.clear()
	_resting.clear()
	if _has_fingers:
		for bone_called: String in PROFILE_FINGERS.values():
			var joint: int = skeleton.find_bone(bone_called)
			if joint >= 0:
				_finger_joints.append(joint)
	_toe_height = _whole_parts.sole_depth
	if _toe_height <= 0.0:
		_toe_height = _rest_toe_height()
	# Match the player controller's boot offset without changing the seated cast.
	if player != null and _has_fingers:
		_toe_height = minf(_toe_height, 0.041)
	_fit_knees()
	_animator = AnimationPlayer.new()
	dresser.model.add_child(_animator)
	if _whole_moves == null:
		_whole_moves = _whole_library(_whole_parts)
	_animator.add_animation_library(LIBRARY, _whole_moves)
	_animator.add_animation_library(STORY_LIBRARY, STORY_MOVES)
	if is_instance_valid(_posture) and _whole_moves.has_animation(charge_animation):
		_posture.read_guard(_whole_moves.get_animation(charge_animation), skeleton)
	_hand_bones[right_hand] = skeleton.find_bone(_bone("hand_r"))
	_hand_bones[left_hand] = skeleton.find_bone(_bone("hand_l"))
	_hand_bones[back] = skeleton.find_bone(_bone("spine_03"))
	_hand_fixes[back] = _upright_fix(_hand_bones[back])
	_hand_bones[belt] = skeleton.find_bone(_bone("pelvis"))
	_hand_fixes[belt] = _upright_fix(_hand_bones[belt])
	_hand_fixes[right_hand] = _hand_fix("_r", PACK_HAND_RIGHT, PACK_FOREARM_RIGHT)
	_hand_fixes[left_hand] = _hand_fix("_l", PACK_HAND_LEFT, PACK_FOREARM_LEFT)
	skeleton.skeleton_updated.connect(_place_hands)
	_place_hands()
	_stride_speed = _measure_stride(walk_animation)
	_run_stride_speed = _measure_stride(run_animation)
	_sprint_stride_speed = _measure_stride(sprint_animation)
	_add_carry()
	_arm = ArmReach.new()
	_arm.name = "ArmReach"
	_arm.upper_bone = StringName(_bone("upperarm_l"))
	_arm.lower_bone = StringName(_bone("lowerarm_l"))
	_arm.hand_bone = StringName(_bone("hand_l"))
	# The shoulder rises into a reach, as a real one does.
	_arm.shoulder_bone = StringName(_bone("clavicle_l"))
	_arm.amount = reach
	_arm.grip = hand_grip
	_arm.sleeve_clearance = _whole_parts.sleeve_clearance
	_arm.chest_bone = StringName(_bone("spine_03"))
	_give_fingers(_arm, RELAXED_GRIP)
	skeleton.add_child(_arm)
	_lifts.clear()
	for side: String in ["_l", "_r"]:
		var lift: ArmReach = ArmReach.new()
		lift.name = "HoldUp" + side.to_upper()
		_give_fingers(lift, 0.0)
		lift.upper_bone = StringName(_bone("upperarm" + side))
		lift.lower_bone = StringName(_bone("lowerarm" + side))
		lift.hand_bone = StringName(_bone("hand" + side))
		lift.shoulder_bone = StringName(_bone("clavicle" + side))
		lift.side = side
		lift.amount = hold_up
		skeleton.add_child(lift)
		_lifts.append(lift)
	_chop_arm = ArmReach.new()
	_chop_arm.name = "ChopArm"
	_chop_arm.upper_bone = StringName(_bone("upperarm_r"))
	_chop_arm.lower_bone = StringName(_bone("lowerarm_r"))
	_chop_arm.hand_bone = StringName(_bone("hand_r"))
	_chop_arm.side = "_r"
	_chop_arm.shoulder_bone = StringName(_bone("clavicle_r"))
	_chop_arm.shoulder_share = 0.15
	_chop_arm.sleeve_clearance = _whole_parts.sleeve_clearance
	_chop_arm.chest_bone = StringName(_bone("spine_03"))
	_give_fingers(_chop_arm, RELAXED_GRIP)
	skeleton.add_child(_chop_arm)
	_head = HeadLook.new()
	_head.name = "HeadLook"
	_head.amount = head_turn
	skeleton.add_child(_head)
	_legs = FloatingLegs.new()
	_legs.name = "FloatingLegs"
	_legs.bones = _whole_bones
	_legs.amount = afloat
	skeleton.add_child(_legs)
	_show_eyes()
	# Lit as a smooth round form (one clean shadow edge on lumpy clothes),
	# with no one light burning it out.
	_whole_meshes.clear()
	_whole_hips = skeleton.find_bone(_bone("pelvis"))
	var personal: ShaderMaterial = null
	# The hair is on the body's own mesh, its biggest: not the tucked-in
	# face or neck.
	var hair_body: MeshInstance3D = null
	for found: Node in dresser.model.find_children("*", "MeshInstance3D", true, false):
		var mesh_node: MeshInstance3D = found as MeshInstance3D
		mesh_node.set_instance_shader_parameter(&"round_form", 0.75)
		mesh_node.set_instance_shader_parameter(&"light_cap", 0.85)
		mesh_node.set_instance_shader_parameter(&"surface", Vector4(_whole_parts.surface_gloss, 0.0, 0.0, 0.0))
		if _whole_parts.two_sided_cloth:
			mesh_node.set_instance_shader_parameter(&"cloth", 1.0)
		_push_sun_shadow(mesh_node, _whole_parts.sun_shadow_push)
		_whole_meshes.append(mesh_node)
		# The hair's box is measured on the body; an outfit's own model has
		# other points.
		var is_body: bool = dresser.path == _whole_parts.whole \
				and not String(mesh_node.name).begins_with("Outfit_")
		var mark_hair: bool = _whole_parts.whole_loose_hair.has_volume() or _whole_parts.twin_detail
		if is_body and _whole_parts.clothing_fit != CharacterParts.ClothingFit.ORIGINAL:
			_fit_clothing(mesh_node, _whole_parts.clothing_fit)
		if is_body and mesh_node.mesh is ArrayMesh and (
				_whole_parts.fern_mouth or _whole_parts.soften_smile_at > 0.0
				or _whole_parts.eye_shape.x > 0.0):
			personal = _prepare_face(mesh_node)
		if is_body and mark_hair and mesh_node.mesh is ArrayMesh:
			mesh_node.mesh = _with_hair_marked(mesh_node.mesh as ArrayMesh,
					_whole_parts.whole_loose_hair)
			if _whole_parts.twin_detail:
				_apply_twin_detail(mesh_node)
		if is_body and mesh_node.mesh is ArrayMesh and (hair_body == null
				or _points_in(mesh_node.mesh as ArrayMesh) > _points_in(hair_body.mesh as ArrayMesh)):
			hair_body = mesh_node
	if _swings_its_own_bones():
		_hair_bones = HairRig.own_bones(skeleton, _whole_parts.hair_chains)
		var skull: int = skeleton.find_bone(_bone("Head"))
		if skull >= 0:
			_hair_head_bind = skeleton.get_bone_global_rest(skull).affine_inverse()
	elif hair_body != null:
		_rig_hair(hair_body)
	var detail: CreatureDetail = _add_creature_detail()
	_add_hair_springs()
	_mark_twin_head()
	_whole_head = skeleton.find_bone(_bone("Head"))
	_eye_bodies = draw_closed_eyes(_whole_meshes,
			_whole_parts.whole_closed_eyes if _whole_head >= 0 else null)
	# Pick up whatever was playing on the new animator.
	var was: Pose = pose
	pose = Pose.IDLE
	play(was if _act_left <= 0.0 else Pose.IDLE)
	_wire_face(personal)
	# Only now is there a face for the ears to follow.
	if detail != null:
		detail.face = get_node_or_null("Face") as ShapeFace
	rigged.emit()


# The import straightened the skeleton but left opposing bends in the
# apron and a half-turn in Fern's cuffs. Match just those binds to the
# upright skeleton on a private skin. Preserve the head and legs.
func _fit_clothing(node: MeshInstance3D, fit: CharacterParts.ClothingFit) -> void:
	if node.skin == null:
		return
	var skin: Skin = node.skin.duplicate() as Skin
	for index: int in skin.get_bind_count():
		var joint: String = String(skin.get_bind_name(index))
		var bone: int = skeleton.find_bone(joint)
		if bone < 0:
			continue
		var bind: Transform3D = skeleton.get_bone_global_rest(bone)
		if fit == CharacterParts.ClothingFit.JACKET:
			# The source jacket is cut below the imported shoulder line.
			if joint.ends_with("Arm") or joint.ends_with("Hand"):
				bind.origin.y -= 0.145
			elif joint.ends_with("Shoulder"):
				bind.origin.y -= 0.09
			elif joint == "UpperChest":
				bind.origin.y -= 0.07
			elif joint not in ["Hips", "Spine", "Chest"]:
				continue
		elif joint not in ["Hips", "Spine", "Chest", "UpperChest"]:
			continue
		skin.set_bind_pose(index, bind.affine_inverse())
	for hand: String in ["LeftHand", "RightHand"]:
		_fingers_follow(node.skin, skin, hand)
	node.skin = skin


# Fitting the clothes can turn a hand's skin over on its bone (Fern's by 166
# degrees), which would leave the finger joints outside the fingers. Puts each
# joint of [param hand] back inside its own finger, pointing along it and still
# bending towards the palm (#885). [param was] and [param now] are the skin
# before and after fitting.
func _fingers_follow(was: Skin, now: Skin, hand: String) -> void:
	var binds: Dictionary[String, int] = {}
	for index: int in was.get_bind_count():
		binds[String(was.get_bind_name(index))] = index
	var at: int = skeleton.find_bone(hand)
	if at < 0 or not binds.has(hand) \
			or was.get_bind_pose(binds[hand]).is_equal_approx(now.get_bind_pose(binds[hand])):
		return
	# Where the hand's skin sits now, which the skin of its fingers must match.
	var sits: Transform3D = skeleton.get_bone_global_rest(at) * now.get_bind_pose(binds[hand])
	var palm: Dictionary[int, Vector3] = {}
	for bone: int in skeleton.get_bone_count():
		palm[bone] = skeleton.get_bone_global_rest(bone).basis.z
	# A parent always comes before its children, so each rest is set on a settled one.
	for bone: int in skeleton.get_bone_count():
		var joint: String = skeleton.get_bone_name(bone)
		if not binds.has(joint) or not joint.begins_with(hand.trim_suffix("Hand")) \
				or joint not in PROFILE_FINGERS.values():
			continue
		var parent: Transform3D = skeleton.get_bone_global_rest(skeleton.get_bone_parent(bone))
		var start: Vector3 = sits * was.get_bind_pose(binds[joint]).affine_inverse().origin
		var along: Vector3 = parent.basis.y
		for child: int in skeleton.get_bone_children(bone):
			var next: String = skeleton.get_bone_name(child)
			if binds.has(next):
				along = sits * was.get_bind_pose(binds[next]).affine_inverse().origin - start
		along = along.normalized()
		var side: Vector3 = along.cross(palm[bone]).normalized()
		var rest: Transform3D = Transform3D(Basis(side, along, side.cross(along)), start)
		skeleton.set_bone_rest(bone, parent.affine_inverse() * rest)
		skeleton.reset_bone_pose(bone)
		now.set_bind_pose(binds[joint], rest.affine_inverse() * sits)


# Relax just the corners in the original skin. Relative shapes store deltas,
# while absolute shapes need the same displacement as the base mesh.
static func _relax_smile(points: PackedVector3Array, shapes: Array, height: float) -> void:
	for index: int in points.size():
		var point: Vector3 = points[index]
		var x: float = absf(point.x)
		var y: float = absf(point.y - height)
		if point.z <= 0.035 or x >= 0.060 or y >= 0.034:
			continue
		var amount: float = smoothstep(0.035, 0.065, point.z) \
				* (1.0 - smoothstep(0.039, 0.060, x)) * (1.0 - smoothstep(0.012, 0.034, y))
		var drop: float = 0.005 * smoothstep(0.002, 0.041, x)
		var shift: Vector3 = Vector3(-point.x * 0.07, 0.0005 - drop, 0.0) * amount
		points[index] += shift
		for shape: Array in shapes:
			shape[Mesh.ARRAY_VERTEX][index] += shift


# The map spans 192 mm around Nell's eye line. Alpha holds depth in mm.
# Only absolute targets need moving with the base. Relative targets are deltas.
static func _sculpt_face(points: PackedVector3Array, plane: PackedVector2Array,
		shapes: Array, relief: Image) -> void:
	var size: Vector2 = Vector2(relief.get_size())
	var bounds: Rect2 = Rect2(Vector2.ZERO, size)
	for index: int in plane.size():
		var uv: Vector2 = (plane[index] * 1000.0 - Vector2(0, 1395)) / 192.0 + Vector2(0.5, 0.5)
		var pixel: Vector2 = uv * size
		if not bounds.has_point(pixel):
			continue
		var depth: float = relief.get_pixelv(Vector2i(pixel)).a * 0.001
		points[index].z += depth
		for shape: Array in shapes:
			shape[Mesh.ARRAY_VERTEX][index].z += depth


# Store rest coordinates on the painted skin. They follow the lids and lips
# through every expression. Keep the back of the head outside the paint.
func _prepare_face(node: MeshInstance3D) -> ShaderMaterial:
	var skin: ArrayMesh = node.mesh as ArrayMesh
	if skin.get_surface_count() == 0 or node.find_blend_shape_by_name(ShapeFace.SPEECH_SHAPE) < 0:
		return null
	var original: ShaderMaterial = node.get_active_material(0) as ShaderMaterial
	var eyes: bool = _whole_parts.eye_shape.x > 0.0
	if (eyes or _whole_parts.fern_mouth) and original == null:
		return null
	var arrays: Array = skin.surface_get_arrays(0)
	var shapes: Array = skin.surface_get_blend_shape_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var plane: PackedVector2Array = []
	if _whole_parts.fern_mouth or eyes:
		for point: Vector3 in points:
			var local: Vector2 = Vector2(point.x, point.y)
			plane.append(local if point.z > 0.0 else Vector2(0.0, -1.0))
		arrays[Mesh.ARRAY_TEX_UV2] = plane
	var absolute: bool = skin.blend_shape_mode == Mesh.BLEND_SHAPE_MODE_NORMALIZED
	if not _whole_parts.fern_mouth and _whole_parts.soften_smile_at > 0.0:
		_relax_smile(points, shapes if absolute else [], _whole_parts.soften_smile_at)
	var relief: Image
	var path: String = _whole_parts.face_relief
	if eyes and not path.is_empty() and ResourceLoader.exists(path):
		relief = load(path) as Image
		if relief != null:
			_sculpt_face(points, plane, shapes if absolute else [], relief)
	arrays[Mesh.ARRAY_VERTEX] = points
	var marked: ArrayMesh = ArrayMesh.new()
	for index: int in skin.get_blend_shape_count():
		marked.add_blend_shape(skin.get_blend_shape_name(index))
	marked.blend_shape_mode = skin.blend_shape_mode
	for surface: int in skin.get_surface_count():
		var data: Array = arrays if surface == 0 else skin.surface_get_arrays(surface)
		var flags: int = skin.surface_get_format(surface) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		var targets: Array = shapes if surface == 0 else skin.surface_get_blend_shape_arrays(surface)
		marked.add_surface_from_arrays(skin.surface_get_primitive_type(surface), data, targets, {}, flags)
		marked.surface_set_material(surface, skin.surface_get_material(surface))
		marked.surface_set_name(surface, skin.surface_get_name(surface))
	node.mesh = marked
	if not eyes and not _whole_parts.fern_mouth:
		return null
	var personal: ShaderMaterial = original.duplicate() as ShaderMaterial
	if _whole_parts.fern_mouth:
		personal.set_shader_parameter(&"fern_opening", 0.0)
	if eyes:
		personal.set_shader_parameter(&"eye_centres", _whole_parts.eye_centres)
		personal.set_shader_parameter(&"eye_shape", _whole_parts.eye_shape)
		personal.set_shader_parameter(&"iris_colour", _whole_parts.iris_colour)
	if relief != null:
		personal.set_shader_parameter(&"face_relief", ImageTexture.create_from_image(relief))
		personal.set_shader_parameter(&"has_face_relief", true)
	node.set_surface_override_material(0, personal)
	return personal


# Gives [param node]'s hair the bones of the character's hair chains (#710,
# [HairRig]): the bones on the skeleton, binds on a copy of its skin and the
# hair points handed over to them. Never a mesh with face shapes: the moving
# face is never hair.
func _rig_hair(node: MeshInstance3D) -> void:
	var chains: Array[HairChain] = _whole_parts.hair_chains
	var body: ArrayMesh = node.mesh as ArrayMesh
	if chains.is_empty() or node.skin == null or body == null or body.get_blend_shape_count() > 0:
		return
	var head_bind: int = HairRig.find_bind(node.skin, _bone("Head"))
	var head: int = skeleton.find_bone(_bone("Head"))
	if head_bind < 0 or head < 0:
		return
	var bind: Transform3D = node.skin.get_bind_pose(head_bind)
	var first: int = node.skin.get_bind_count()
	_hair_bones = HairRig.add_bones(skeleton, head, bind, chains)
	_hair_head_bind = bind
	node.skin = HairRig.extend_skin(node.skin, bind, chains)
	if not _hair_rigged.has(body):
		_hair_rigged[body] = _shared_hair([body.get_instance_id(), first, chains, head_bind,
				_whole_parts.hair_skull_centre, _whole_parts.hair_skull_radius],
				func() -> ArrayMesh:
					return HairRig.reweight(body, first, chains, head_bind,
							_whole_parts.hair_skull_centre, _whole_parts.hair_skull_radius))
	node.mesh = _hair_rigged[body]


## For somebody put or turned somewhere in one go, so their hair doesn't fly after them.
func settle_hair() -> void:
	_settle_hair(false)


# Puts the hair back at rest after the body jumps to a pose, so it doesn't
# whip across the jump; and stops it swinging at all when [param still].
func _settle_hair(still: bool) -> void:
	var springs: HairSprings = skeleton.get_node_or_null("HairSprings") as HairSprings \
			if skeleton != null else null
	if springs == null:
		return
	springs.settle()
	if still:
		springs.active = false


# Lets the hair swing again after a held pose ([method hold]), starting from
# rest as the body stands now, when the character moves on.
func _wake_hair() -> void:
	var springs: HairSprings = skeleton.get_node_or_null("HairSprings") as HairSprings \
			if skeleton != null else null
	if springs == null or springs.active:
		return
	springs.active = true
	springs.settle()


# How many points [param mesh] has, all its surfaces together.
static func _points_in(mesh: ArrayMesh) -> int:
	var count: int = 0
	for surface: int in mesh.get_surface_count():
		count += mesh.surface_get_array_len(surface)
	return count


# Swings the hair chains [method _rig_hair] made, after every other bone
# modifier, so the hair follows the turned head.
func _add_hair_springs() -> void:
	if _hair_bones.is_empty() or skeleton == null:
		return
	var springs: HairSprings = HairSprings.new()
	springs.name = "HairSprings"
	skeleton.add_child(springs)
	var head: int = skeleton.find_bone(_bone("Head"))
	springs.configure(_whole_parts.hair_chains, _hair_bones, head,
			_hair_head_bind * _whole_parts.hair_skull_centre, _whole_parts.hair_skull_radius)
	_rest_springs_on(springs, _whole_parts.hair_rests_on)
	var worn: CharacterOutfit = _whole_parts.outfit_named(outfit_name)
	if worn != null and not undressed:
		_rest_springs_on(springs, worn.hair_rests_on)
	_hair_bones = []


# Ears and whiskers, for one of the creature folk (#1146). Null for anybody else.
func _add_creature_detail() -> CreatureDetail:
	if not CreatureDetail.suits(skeleton):
		return null
	var detail: CreatureDetail = CreatureDetail.new()
	detail.name = "CreatureDetail"
	for mesh: MeshInstance3D in _whole_meshes:
		if String(mesh.name).begins_with("Whiskers"):
			detail.whiskers.append(mesh)
		for i: int in mesh.get_surface_override_material_count():
			var drawn: Material = mesh.get_active_material(i)
			if FurredStyle.is_fur(drawn):
				detail.look_after(drawn as ShaderMaterial)
	skeleton.add_child(detail)
	return detail


func _rest_springs_on(springs: HairSprings, balls: Dictionary[StringName, Vector4]) -> void:
	for called: StringName in balls:
		var ball: Vector4 = balls[called]
		var bone: int = skeleton.find_bone(_bone(called))
		if bone >= 0:
			springs.rest_on(bone, skeleton.get_bone_global_rest(bone).affine_inverse()
					* Vector3(ball.x, ball.y, ball.z), ball.w)


# Whether what swings on this character came with bones of its own (a headscarf's loose
# ends) rather than being hair to give bones to.
func _swings_its_own_bones() -> bool:
	return not _whole_parts.hair_chains.is_empty() \
			and not _whole_parts.hair_chains[0].bones_called.is_empty()


# A twin's body has the scarf in it, so it is the one mesh told.
func _show_scarf() -> void:
	for body: MeshInstance3D in _scarf_bodies:
		if is_instance_valid(body):
			var shape: ArrayMesh = body.mesh as ArrayMesh
			for surface: int in shape.get_surface_count():
				var mat: ShaderMaterial = body.get_active_material(surface) as ShaderMaterial
				if mat != null and shape.surface_get_name(surface) == "Material_0":
					mat.set_shader_parameter(&"scarf_off", 1.0 if scarf_off else 0.0)


# Tells a twin's body which of its skin's bones hang off the head, for the wet
# highlight on their hair (#1033). Read once the hair has bones of its own, which
# hang off the head too.
func _mark_twin_head() -> void:
	for body: MeshInstance3D in _scarf_bodies:
		if not is_instance_valid(body):
			continue
		var head: Vector2i = ThirdPartyModel.face_bones(body)
		var shape: ArrayMesh = body.mesh as ArrayMesh
		for surface: int in shape.get_surface_count():
			var mat: ShaderMaterial = body.get_active_material(surface) as ShaderMaterial
			if mat != null and shape.surface_get_name(surface) == "Material_0":
				mat.set_shader_parameter(&"face_bones", head)


# Tells [param node]'s materials, this character's own, how far to put the head
# from the sun in its shadows.
func _push_sun_shadow(node: MeshInstance3D, metres: float) -> void:
	if metres <= 0.0 or node.mesh == null:
		return
	for surface: int in node.mesh.get_surface_count():
		var material: ShaderMaterial = node.get_active_material(surface) as ShaderMaterial
		if material != null:
			material.set_shader_parameter(&"sun_shadow_push", metres)


func _apply_twin_detail(node: MeshInstance3D) -> void:
	_scarf_bodies.append(node)
	_show_scarf()
	var mesh: ArrayMesh = node.mesh as ArrayMesh
	for surface: int in mesh.get_surface_count():
		var mat: ShaderMaterial = node.get_active_material(surface) as ShaderMaterial
		if mat == null:
			continue
		var surface_name: String = mesh.surface_get_name(surface)
		if surface_name == "Material_0":
			mat.set_shader_parameter(&"twin_body", true)
			mat.set_shader_parameter(&"scarf_dye", _whole_parts.scarf_dye)
		elif surface_name.contains("Face_00_SKIN"):
			mat.set_shader_parameter(&"twin_cheeks", true)


# [param body] with its loose hair in [param box] marked, made once for
# this character, so changing clothes doesn't mark it again. (Kept here, and only
# lent to others: a mesh kept past the end of the game is reported as leaked.)
func _with_hair_marked(body: ArrayMesh, box: AABB) -> ArrayMesh:
	if not _hair_marked.has(body):
		var twin: bool = _whole_parts.twin_detail
		_hair_marked[body] = _shared_hair([body.get_instance_id(), box, twin],
				func() -> ArrayMesh: return mark_loose_hair(body, box, twin))
	return _hair_marked[body]


# The mesh another character already has for [param made_from], or a new one from
# [param make]. Several twins stand about the opening, and each took a third of a
# second to do again (#964). [param made_from] starts with the source mesh's id.
static func _shared_hair(made_from: Array, make: Callable) -> ArrayMesh:
	var known: WeakRef = _hair_made.get(made_from, null)
	var mesh: ArrayMesh = null
	if known != null:
		mesh = known.get_ref()
	if mesh == null:
		mesh = make.call()
		_hair_made[made_from] = weakref(mesh)
	return mesh


## Everything about the hair of whoever is about now, to hold on to while one place gives
## way to the next: the same people are often in both, and it's slow to make again (#982).
static func hair_about() -> Array[Resource]:
	var held: Array[Resource] = []
	for made_from: Array in _hair_made:
		var mesh: ArrayMesh = _hair_made[made_from].get_ref()
		if mesh == null:
			continue
		held.append(mesh)
		# It's found again by the mesh it was made from, so that must stay too.
		var source_id: int = made_from[0]
		var source: ArrayMesh = instance_from_id(source_id) as ArrayMesh
		if source != null:
			held.append(source)
	return held


# How a whole character's hand node is turned from its hand bone, so that
# it sits as the packs' hand does: the packs' hand, swung from the way their
# forearm runs to the way this one's does.
func _hand_fix(side: String, pack_hand: Basis, pack_forearm: Vector3) -> Basis:
	var hand: int = skeleton.find_bone(_bone("hand" + side))
	var elbow: int = skeleton.find_bone(_bone("lowerarm" + side))
	if hand < 0 or elbow < 0:
		return Basis.IDENTITY
	var rest: Transform3D = skeleton.get_bone_global_rest(hand)
	var forearm: Vector3 = (rest.origin - skeleton.get_bone_global_rest(elbow).origin).normalized()
	var swung: Basis = Basis(Quaternion(pack_forearm, forearm)) * pack_hand
	return rest.basis.orthonormalized().inverse() * swung


# Puts a whole character's hand nodes on its hand bones, each time the
# skeleton has moved. It can still say so after its scene has been taken out
# of the tree, where nothing has a place in the world to ask for.
func _place_hands() -> void:
	if skeleton == null or not is_instance_valid(skeleton) or not skeleton.is_inside_tree():
		return
	var frame: Transform3D = skeleton.global_transform
	if player != null and not Engine.is_in_physics_frame():
		frame = skeleton.get_global_transform_interpolated()
	for hand: Node3D in _hand_bones:
		var bone: int = _hand_bones[hand]
		if bone < 0 or not is_instance_valid(hand):
			continue
		var at: Transform3D = frame * skeleton.get_bone_global_pose(bone)
		hand.global_transform = Transform3D(
				at.basis.orthonormalized() * _hand_fixes[hand], at.origin)
		_hands_lie[hand] = frame.affine_inverse() * hand.global_transform
	if player != null:
		hands_placed.emit()
	# Where the head is, for drawn closed eyes.
	if _whole_head >= 0 and not _eye_bodies.is_empty():
		var head: Transform3D = skeleton.get_bone_global_pose(_whole_head)
		for body: MeshInstance3D in _eye_bodies:
			if not is_instance_valid(body):
				continue
			body.set_instance_shader_parameter(&"head_origin", head.origin)
			body.set_instance_shader_parameter(&"head_x", head.basis.x / head.basis.x.length_squared())
			body.set_instance_shader_parameter(&"head_y", head.basis.y / head.basis.y.length_squared())
			body.set_instance_shader_parameter(&"head_z", head.basis.z / head.basis.z.length_squared())
	# The rounded shading's line runs through the hips, the way the body does.
	if _whole_hips >= 0:
		var hips: Transform3D = skeleton.get_bone_global_pose(_whole_hips)
		var along: Vector3 = hips.basis.y.normalized()
		for mesh_node: MeshInstance3D in _whole_meshes:
			if is_instance_valid(mesh_node):
				mesh_node.set_instance_shader_parameter(&"round_origin", hips.origin)
				mesh_node.set_instance_shader_parameter(&"round_axis", along)


# The rest pose has both arms out sideways. Describe each segment in the
# chest's frame, then convert to its parent's axes. This keeps palms facing
# the thighs even when different rigs roll their arm bones differently.
func _resting_arm(joint: String, index: int, rest: Quaternion) -> Quaternion:
	var left: bool = joint.begins_with("Left")
	var side: float = 1.0 if left else -1.0
	var fit: Vector3 = _whole_parts.idle_left_arm if left else _whole_parts.idle_right_arm
	var drop: Quaternion = Quaternion(Vector3.BACK, deg_to_rad(-side * 5.0))
	var upper: Quaternion = Quaternion(Vector3.RIGHT, deg_to_rad(fit.y)) \
			* Quaternion(Vector3.BACK, deg_to_rad(side * (fit.x - 90.0)))
	var forearm: Quaternion = Quaternion(Vector3.RIGHT, deg_to_rad(fit.y - fit.z)) \
			* Quaternion(Vector3.BACK, deg_to_rad(side * (fit.x * 0.3 - 90.0)))
	var wrist: Quaternion = Quaternion(Vector3.RIGHT, deg_to_rad((fit.y - fit.z) * 0.55)) \
			* Quaternion(Vector3.BACK, deg_to_rad(-side * 92.0))
	if _whole_parts.idle_hand_on_hip == (1 if left else 2):
		forearm = Quaternion(Vector3.RIGHT, deg_to_rad(-54.0)) \
				* Quaternion(Vector3.BACK, deg_to_rad(-side * 117.0))
		wrist = Quaternion(Vector3.RIGHT, deg_to_rad(-31.0)) \
				* Quaternion(Vector3.BACK, deg_to_rad(-side * 99.0))
	var change: Quaternion = drop
	if joint.ends_with("UpperArm"):
		change = drop.inverse() * upper
	elif joint.ends_with("LowerArm"):
		change = upper.inverse() * forearm
	elif joint.ends_with("Hand"):
		change = forearm.inverse() * wrist
	var parent: int = skeleton.get_bone_parent(index)
	var frame: Basis = skeleton.get_bone_global_rest(parent).basis.orthonormalized()
	var axes: Quaternion = frame.get_rotation_quaternion()
	return axes.inverse() * change * axes * rest


# How far each foot and toe bone stands turned from its rest, in the bone's own
# axes. The import's rest tips these boots 45 degrees onto their heels; the skin
# keeps the angle they were made at, and that is where a sole is level.
func _standing_feet() -> Dictionary[StringName, Quaternion]:
	var result: Dictionary[StringName, Quaternion] = {}
	for child: Node in skeleton.get_children():
		var mesh: MeshInstance3D = child as MeshInstance3D
		if mesh == null or mesh.skin == null:
			continue
		for i: int in mesh.skin.get_bind_count():
			var joint: StringName = mesh.skin.get_bind_name(i)
			var bone: int = skeleton.find_bone(joint)
			if bone < 0 or not (String(joint).ends_with("Foot") or String(joint).ends_with("Toes")):
				continue
			var rest: Basis = skeleton.get_bone_global_rest(bone).basis.orthonormalized()
			var made: Basis = mesh.skin.get_bind_pose(i).basis.inverse().orthonormalized()
			result[joint] = (rest.inverse() * made).get_rotation_quaternion()
		if result.has(&"LeftFoot"):
			break
	return result


# The humanoid import straightens each skeleton into the same pose, even
# when that tips boots onto their toes. The skin retains the standing angles
# the artist actually gave each leg. Keep a little movement around those.
func _standing_legs() -> Dictionary[StringName, Quaternion]:
	var result: Dictionary[StringName, Quaternion] = {}
	var binds: Dictionary[StringName, Basis] = {}
	for child: Node in skeleton.get_children():
		var body: MeshInstance3D = child as MeshInstance3D
		if body == null or body.skin == null:
			continue
		for i: int in body.skin.get_bind_count():
			var joint: StringName = body.skin.get_bind_name(i)
			binds[joint] = body.skin.get_bind_pose(i).basis.inverse().orthonormalized()
		if binds.has(&"LeftFoot"):
			break
	for side: String in ["Left", "Right"]:
		var hips: int = skeleton.find_bone("Hips")
		if hips < 0:
			break
		var parent: Basis = skeleton.get_bone_global_rest(hips).basis.orthonormalized()
		for part: String in ["UpperLeg", "LowerLeg", "Foot", "Toes"]:
			var joint: StringName = StringName(side + part)
			if not binds.has(joint):
				break
			result[joint] = (parent.inverse() * binds[joint]).get_rotation_quaternion()
			parent = binds[joint]
	return result


func _quiet_stance(clip: Animation) -> void:
	# The borrowed idle starts bent at the waist. Let each rig supply its own
	# upright spine and stance while the clip supplies the breathing.
	complete_spine(clip, skeleton)
	var legs: Dictionary[StringName, Quaternion] = _standing_legs()
	for track: int in clip.get_track_count():
		var joint: String = String(clip.track_get_path(track).get_concatenated_subnames())
		var index: int = skeleton.find_bone(joint)
		if index < 0 or clip.track_get_key_count(track) == 0:
			continue
		if clip.track_get_type(track) == Animation.TYPE_ROTATION_3D:
			var first: Quaternion = clip.track_get_key_value(track, 0)
			var base: Quaternion = first
			var rest: Basis = skeleton.get_bone_rest(index).basis.orthonormalized()
			var arm: bool = joint.ends_with("Arm") or joint.ends_with("Shoulder") \
					or joint.ends_with("Hand")
			if arm:
				base = _resting_arm(joint, index, rest.get_rotation_quaternion())
			elif legs.has(joint):
				base = legs[joint]
			elif joint in ["Hips", "Spine", "Chest", "UpperChest", "Neck", "Head"]:
				base = rest.get_rotation_quaternion()
				if joint == "Chest" or joint == "Head":
					var angles: Vector2 = _whole_parts.idle_turn
					if joint == "Head":
						angles *= -0.6
					base = Quaternion(Vector3.UP, deg_to_rad(angles.x)) \
							* Quaternion(Vector3.BACK, deg_to_rad(angles.y)) * base
			for key: int in clip.track_get_key_count(track):
				var turn: Quaternion = clip.track_get_key_value(track, key)
				var resting: Quaternion = base.slerp(turn, 0.16)
				if arm or legs.has(joint):
					resting = base * first.inverse() * first.slerp(turn, 0.13)
				if joint == "Spine":
					# Balance the forward offset of the neck over the planted heels.
					var pitch: float = deg_to_rad(_whole_parts.idle_pitch)
					resting = Quaternion(Vector3.RIGHT, pitch) * resting
				elif joint == "Neck":
					resting = Quaternion(Vector3.RIGHT, deg_to_rad(5.0)) * resting
				clip.track_set_key_value(track, key, resting)
		elif clip.track_get_type(track) == Animation.TYPE_POSITION_3D:
			var start: Vector3 = clip.track_get_key_value(track, 0)
			var offset: float = 0.0
			if joint == "Hips" and not legs.is_empty() and skeleton.motion_scale > 0.0:
				offset = skeleton.get_bone_rest(index).origin.y / skeleton.motion_scale - start.y
			for key: int in clip.track_get_key_count(track):
				var shift: Vector3 = clip.track_get_key_value(track, key)
				var at: Vector3 = start.lerp(shift, 0.16)
				at.y += offset
				clip.track_set_key_value(track, key, at)


# Borrow the gesture without stepping out into the source actor's stance.
static func _standing_gesture(talk: Animation, idle: Animation, resting_side: String = "") -> void:
	for track: int in talk.get_track_count():
		var kind: Animation.TrackType = talk.track_get_type(track)
		var path: NodePath = talk.track_get_path(track)
		var source: int = idle.find_track(path, kind)
		if source < 0 or idle.track_get_key_count(source) == 0:
			continue
		var bone: String = String(path.get_concatenated_subnames())
		if bone == "Hips" or bone.ends_with("Leg") or bone.ends_with("Foot") \
				or bone.ends_with("Toes"):
			for key: int in talk.track_get_key_count(track):
				talk.track_set_key_value(track, key, idle.track_get_key_value(source, 0))
		elif kind == Animation.TYPE_ROTATION_3D:
			var base: Quaternion = idle.track_get_key_value(source, 0)
			var share: float = 0.45 if bone in ["Spine", "Chest", "Neck", "Head"] else 0.8
			# The borrowed gesture tucks the other hand behind a slim waist.
			# Keep the fitted idle on that side for a thicker coat.
			if not resting_side.is_empty() and bone.begins_with(resting_side):
				share = 0.08
			for key: int in talk.track_get_key_count(track):
				var turn: Quaternion = talk.track_get_key_value(track, key)
				talk.track_set_key_value(track, key, base.slerp(turn, share))


# Takes out what this skeleton hasn't got, and stands the clip where it stands.
func _fit_whole_clip(clip: Animation, hips_at: Vector3, motion: float) -> void:
	for track: int in range(clip.get_track_count() - 1, -1, -1):
		var bone: String = String(clip.track_get_path(track).get_concatenated_subnames())
		# Bones this skeleton hasn't got (a library's fingers and root).
		if not bone.is_empty() and skeleton.find_bone(bone) < 0:
			clip.remove_track(track)
			continue
		if bone != _bone("pelvis") or clip.track_get_type(track) != Animation.TYPE_POSITION_3D:
			continue
		# Only where the clip starts off-centre is taken out: the hips
		# still shift as the clip has them, or the body's lean to balance
		# them would be left as a slump.
		var first: Vector3 = clip.track_get_key_value(track, 0)
		var off: Vector3 = Vector3(first.x - hips_at.x / motion, 0.0, first.z - hips_at.z / motion)
		for key: int in clip.track_get_key_count(track):
			var at: Vector3 = clip.track_get_key_value(track, key)
			clip.track_set_key_value(track, key, at - off)


# Puts the legs and the left arm of [param idle] under [param move]. Godot's
# import drops a track that never moves, so a leg the clip leaves still has no
# track at all: it's given one, or it would stay where the last step left it.
static func _stand_under(move: Animation, idle: Animation, left_arm: bool = true) -> void:
	# The mannequin's own left hand is flat. Without its tracks the hand rests as it does standing.
	for track: int in range(move.get_track_count() - 1, -1, -1):
		var finger: String = String(move.track_get_path(track).get_concatenated_subnames())
		if left_arm and finger.begins_with("Left") and PROFILE_FINGERS.values().has(finger) \
				and idle.find_track(move.track_get_path(track), move.track_get_type(track)) < 0:
			move.remove_track(track)
	for source: int in idle.get_track_count():
		var bone: String = String(idle.track_get_path(source).get_concatenated_subnames())
		var leg: bool = (bone.begins_with("Left") or bone.begins_with("Right")) \
				and (bone.ends_with("Leg") or bone.ends_with("Foot") or bone.ends_with("Toes"))
		if bone != "Hips" and not leg and not (left_arm and bone.begins_with("Left")):
			continue
		var type: Animation.TrackType = idle.track_get_type(source)
		if idle.track_get_key_count(source) == 0 \
				or not type in [Animation.TYPE_ROTATION_3D, Animation.TYPE_POSITION_3D]:
			continue
		var track: int = move.find_track(idle.track_get_path(source), type)
		if track < 0:
			track = move.add_track(type)
			move.track_set_path(track, idle.track_get_path(source))
			move.track_insert_key(track, 0.0, idle.track_get_key_value(source, 0))
			continue
		for key: int in move.track_get_key_count(track):
			move.track_set_key_value(track, key, idle.track_get_key_value(source, 0))


# Turns the last [param seconds] of every bone bit by bit into how the clip begins.
static func _close_loop(clip: Animation, seconds: float) -> void:
	for track: int in clip.get_track_count():
		if clip.track_get_type(track) != Animation.TYPE_ROTATION_3D \
				or clip.track_get_key_count(track) < 2:
			continue
		var first: Quaternion = clip.track_get_key_value(track, 0)
		for key: int in clip.track_get_key_count(track):
			var left: float = clip.length - clip.track_get_key_time(track, key)
			if left < seconds:
				var value: Quaternion = clip.track_get_key_value(track, key)
				clip.track_set_key_value(track, key,
						value.slerp(first, smoothstep(0.0, 1.0, 1.0 - left / seconds)))


# The same for the hips' sway, which starts at nothing.
static func _close_sway(sway: Array[Transform3D], seconds: float) -> void:
	var frames: int = ceili(seconds * SWAY_FPS)
	for i: int in mini(frames, sway.size()):
		var at: int = sway.size() - 1 - i
		sway[at] = sway[at].interpolate_with(Transform3D.IDENTITY,
				smoothstep(0.0, 1.0, 1.0 - float(i) / frames))


# How far a clip's hips have gone from its first frame, frame by frame at 30 a second, in shares
# of the hips' height. Empty for one that keeps them still.
static func _hip_sway(clip: Animation) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	var turn: int = -1
	var place: int = -1
	for track: int in clip.get_track_count():
		if String(clip.track_get_path(track).get_concatenated_subnames()) == "Hips":
			if clip.track_get_type(track) == Animation.TYPE_ROTATION_3D:
				turn = track
			elif clip.track_get_type(track) == Animation.TYPE_POSITION_3D:
				place = track
	if turn < 0 and place < 0:
		return out
	var from: Basis = Basis(clip.rotation_track_interpolate(turn, 0.0)) if turn >= 0 else Basis.IDENTITY
	var start: Vector3 = clip.position_track_interpolate(place, 0.0) if place >= 0 else Vector3.ZERO
	for frame: int in roundi(clip.length * SWAY_FPS) + 1:
		var at: float = minf(frame / SWAY_FPS, clip.length)
		var now: Basis = Basis(clip.rotation_track_interpolate(turn, at)) if turn >= 0 \
				else Basis.IDENTITY
		var here: Vector3 = clip.position_track_interpolate(place, at) if place >= 0 else Vector3.ZERO
		out.append(Transform3D(now * from.inverse(), here - start))
	return out


# Moves the hips of somebody standing still by [param sway], and bends their own legs to it so
# their feet stay where they stand (#1006). A leg can't stretch: the hips come down instead.
static func _sway_over(move: Animation, sway: Array[Transform3D], rig: Skeleton3D) -> void:
	var hips: int = rig.find_bone("Hips")
	if sway.is_empty() or hips < 0:
		return
	var motion: float = rig.motion_scale if rig.motion_scale > 0.0 else 1.0
	var stood: Transform3D = Transform3D(Basis(_first_turn(move, rig, "Hips")),
			_first_place(move, rig, motion))
	var legs: Array[PackedInt32Array] = []
	var feet: Array[Transform3D] = []
	var knees: Array[Vector3] = []
	for side: String in ["Left", "Right"]:
		var leg: PackedInt32Array = PackedInt32Array()
		var at: Transform3D = stood
		for part: String in ["UpperLeg", "LowerLeg", "Foot"]:
			var bone: int = rig.find_bone(side + part)
			if bone < 0:
				return
			leg.append(bone)
			at *= Transform3D(Basis(_first_turn(move, rig, side + part)), rig.get_bone_rest(bone).origin)
			if part == "LowerLeg":
				knees.append(at.origin)
		legs.append(leg)
		feet.append(at)
	var keys: Array[Array] = []
	for change: Transform3D in sway:
		var now: Transform3D = Transform3D(change.basis * stood.basis, stood.origin + change.origin * motion)
		for again: int in 4:
			for side: int in 2:
				var hip: Vector3 = now * rig.get_bone_rest(legs[side][0]).origin
				var spare: float = _leg_length(rig, legs[side]) * 0.999 - hip.distance_to(feet[side].origin)
				now.origin.y += minf(spare, 0.0) * 1.05
		var turns: Array[Quaternion] = [now.basis.get_rotation_quaternion()]
		for side: int in 2:
			turns.append_array(_bent_leg(rig, legs[side], now, stood, knees[side], feet[side], move))
		keys.append([now.origin / motion, turns])
	var names: PackedStringArray = ["Hips"]
	for leg: PackedInt32Array in legs:
		for bone: int in leg:
			names.append(rig.get_bone_name(bone))
	for part: int in names.size():
		var track: int = _cleared(move, names[part], Animation.TYPE_ROTATION_3D)
		if track < 0:
			continue
		for frame: int in keys.size():
			var turns: Array[Quaternion] = keys[frame][1]
			move.rotation_track_insert_key(track, minf(frame / SWAY_FPS, move.length), turns[part])
	var place: int = _cleared(move, "Hips", Animation.TYPE_POSITION_3D)
	for frame: int in keys.size() if place >= 0 else 0:
		var here: Vector3 = keys[frame][0]
		move.position_track_insert_key(place, minf(frame / SWAY_FPS, move.length), here)


# The turns of a thigh, a shin and a foot that keep [param foot] where it is under hips at [param now].
static func _bent_leg(rig: Skeleton3D, leg: PackedInt32Array, now: Transform3D, stood: Transform3D,
		knee: Vector3, foot: Transform3D, move: Animation) -> Array[Quaternion]:
	var hip: Vector3 = now * rig.get_bone_rest(leg[0]).origin
	var thigh: float = rig.get_bone_rest(leg[1]).origin.length()
	var shin: float = rig.get_bone_rest(leg[2]).origin.length()
	var way: Vector3 = foot.origin - hip
	var far: float = clampf(way.length(), absf(thigh - shin) + 0.001, (thigh + shin) * 0.9999)
	way = way.normalized()
	# The knee keeps to the side it was on, which for a straight leg is ahead of them.
	var was: Vector3 = stood * rig.get_bone_rest(leg[0]).origin
	var out: Vector3 = knee - was.lerp(foot.origin, thigh / (thigh + shin))
	out = out.normalized() * minf(out.length() * 40.0, 1.0) + foot.basis.y.slide(Vector3.UP).normalized() * 0.2
	out = out.slide(way).normalized()
	var along: float = (thigh * thigh - shin * shin + far * far) / (2.0 * far)
	var bent: Vector3 = hip + way * along + out * sqrt(maxf(thigh * thigh - along * along, 0.0))
	var upper: Basis = stood.basis * Basis(_first_turn(move, rig, rig.get_bone_name(leg[0])))
	var lower: Basis = upper * Basis(_first_turn(move, rig, rig.get_bone_name(leg[1])))
	var new_upper: Basis = Basis(Quaternion((knee - was).normalized(), (bent - hip).normalized())) * upper
	var new_lower: Basis = Basis(Quaternion((foot.origin - knee).normalized(),
			(foot.origin - bent).normalized())) * lower
	return [(now.basis.inverse() * new_upper).get_rotation_quaternion(),
			(new_upper.inverse() * new_lower).get_rotation_quaternion(),
			(new_lower.inverse() * foot.basis).get_rotation_quaternion()]


static func _leg_length(rig: Skeleton3D, leg: PackedInt32Array) -> float:
	return rig.get_bone_rest(leg[1]).origin.length() + rig.get_bone_rest(leg[2]).origin.length()


static func _track_of(clip: Animation, bone: String, type: Animation.TrackType) -> int:
	for track: int in clip.get_track_count():
		if clip.track_get_type(track) == type \
				and String(clip.track_get_path(track).get_concatenated_subnames()) == bone:
			return track
	return -1


# The bone's track with its keys taken out, made if there is none. -1 if no track says where the body is.
static func _cleared(clip: Animation, bone: String, type: Animation.TrackType) -> int:
	var track: int = _track_of(clip, bone, type)
	if track < 0:
		var other: int = _track_of(clip, "Hips", Animation.TYPE_ROTATION_3D)
		if other < 0:
			return -1
		track = clip.add_track(type)
		clip.track_set_path(track, NodePath("%s:%s" % [
				clip.track_get_path(other).get_concatenated_names(), bone]))
	for key: int in range(clip.track_get_key_count(track) - 1, -1, -1):
		clip.track_remove_key(track, key)
	return track


static func _first_turn(clip: Animation, rig: Skeleton3D, bone: String) -> Quaternion:
	var track: int = _track_of(clip, bone, Animation.TYPE_ROTATION_3D)
	return clip.rotation_track_interpolate(track, 0.0) if track >= 0 \
			else rig.get_bone_rest(rig.find_bone(bone)).basis.get_rotation_quaternion()


static func _first_place(clip: Animation, rig: Skeleton3D, motion: float) -> Vector3:
	var track: int = _track_of(clip, "Hips", Animation.TYPE_POSITION_3D)
	return clip.position_track_interpolate(track, 0.0) * motion if track >= 0 \
			else rig.get_bone_rest(rig.find_bone("Hips")).origin


# A start (#949) is made from one mannequin's stance. Played from the body's own,
# each joint moving as far from how they stand as the clip moves from its first
# frame, so nobody shuffles into another stance to jump, and it ends where it began.
# The arms are only eased that way at each end: in between they're as they were made,
# or a hand put up by the face would end somewhere else on everybody.
# [param leaves] is how long the arms take to leave their own way, in seconds.
static func _from_own_stance(move: Animation, idle: Animation, leaves: float = 0.2) -> void:
	for source: int in idle.get_track_count():
		var type: Animation.TrackType = idle.track_get_type(source)
		if idle.track_get_key_count(source) == 0 \
				or not type in [Animation.TYPE_ROTATION_3D, Animation.TYPE_POSITION_3D]:
			continue
		var path: NodePath = idle.track_get_path(source)
		var track: int = move.find_track(path, type)
		if track < 0:
			# The clip never moves it: hold it where they stand.
			track = move.add_track(type)
			move.track_set_path(track, path)
			move.track_insert_key(track, 0.0, idle.track_get_key_value(source, 0))
			continue
		var arm: bool = _is_arm(path)
		for key: int in range(move.track_get_key_count(track) - 1, -1, -1):
			# Last first: every key is measured from the first, which changes too.
			if type == Animation.TYPE_ROTATION_3D:
				var stands: Quaternion = idle.track_get_key_value(source, 0)
				var from: Quaternion = move.track_get_key_value(track, 0)
				var now: Quaternion = move.track_get_key_value(track, key)
				var own: Quaternion = (stands * from.inverse() * now).normalized()
				if arm:
					var time: float = move.track_get_key_time(track, key)
					own = now.slerp(own, _eased_to_own(time, move.length, leaves))
				move.track_set_key_value(track, key, own)
			else:
				var at: Vector3 = idle.track_get_key_value(source, 0)
				var first: Vector3 = move.track_get_key_value(track, 0)
				var here: Vector3 = move.track_get_key_value(track, key)
				move.track_set_key_value(track, key, at + here - first)


# Eases one end of [param move] into the way they stand, over [param seconds]: its start, or
# its end when [param at_end].
static func _ease_into_stance(move: Animation, idle: Animation, at_end: bool,
		seconds: float) -> void:
	var steps: int = maxi(1, roundi(seconds * SWAY_FPS))
	for track: int in move.get_track_count():
		var type: Animation.TrackType = move.track_get_type(track)
		if not type in [Animation.TYPE_ROTATION_3D, Animation.TYPE_POSITION_3D]:
			continue
		var source: int = idle.find_track(move.track_get_path(track), type)
		if source < 0 or idle.track_get_key_count(source) == 0:
			continue
		var times: PackedFloat64Array = []
		var eased: Array = []
		for step: int in steps + 1:
			var from_end: float = seconds * step / steps
			var time: float = move.length - from_end if at_end else from_end
			var own: float = smoothstep(0.0, 1.0, 1.0 - from_end / seconds)
			times.append(time)
			if type == Animation.TYPE_ROTATION_3D:
				var stands: Quaternion = idle.track_get_key_value(source, 0)
				eased.append(move.rotation_track_interpolate(track, time).slerp(stands, own))
			else:
				var place: Vector3 = idle.track_get_key_value(source, 0)
				eased.append(move.position_track_interpolate(track, time).lerp(place, own))
		for key: int in range(move.track_get_key_count(track) - 1, -1, -1):
			var at: float = move.track_get_key_time(track, key)
			if (move.length - at if at_end else at) < seconds:
				move.track_remove_key(track, key)
		for step: int in times.size():
			move.track_insert_key(track, times[step], eased[step])


## Each arm of [param move] is as [param idle] has it, but for its gesture: it leaves over x to y
## seconds and is back over z to w.
static func arms_from_standing(move: Animation, idle: Animation, left: Vector4,
		right: Vector4) -> void:
	for track: int in move.get_track_count():
		var path: NodePath = move.track_get_path(track)
		if move.track_get_type(track) != Animation.TYPE_ROTATION_3D or not _is_arm(path):
			continue
		var source: int = idle.find_track(path, Animation.TYPE_ROTATION_3D)
		if source < 0 or idle.track_get_key_count(source) == 0:
			continue
		var stands: Quaternion = idle.track_get_key_value(source, 0)
		var out: Vector4 = left if String(path.get_concatenated_subnames()).begins_with("Left") \
				else right
		var turns: Array[Quaternion] = []
		var steps: int = maxi(1, roundi(move.length * SWAY_FPS))
		for step: int in steps + 1:
			var time: float = move.length * step / steps
			var share: float = smoothstep(out.x, out.y, time) * (1.0 - smoothstep(out.z, out.w, time))
			turns.append(stands.slerp(move.rotation_track_interpolate(track, time), share))
		for key: int in range(move.track_get_key_count(track) - 1, -1, -1):
			move.track_remove_key(track, key)
		for step: int in turns.size():
			move.rotation_track_insert_key(track, move.length * step / steps, turns[step])


static func _is_arm(path: NodePath) -> bool:
	var bone: String = path.get_concatenated_subnames()
	for part: String in ["Arm", "Hand", "Shoulder", "Proximal", "Intermediate", "Distal",
			"Metacarpal"]:
		if bone.contains(part):
			return true
	return false


# How far the arms are the person's own at [param time]: wholly at each end of the clip.
static func _eased_to_own(time: float, length: float, leaves: float) -> float:
	var near: float = maxf(1.0 - time / leaves, 1.0 - (length - time) / 0.4)
	return smoothstep(0.0, 1.0, clampf(near, 0.0, 1.0))


# A whole character's moves: each of its clips under the name the game asks
# for. A clip plays where the character stands (one that starts off-centre is
# moved back), and loops unless it's a strike or a tumble.
func _whole_library(parts: CharacterParts) -> AnimationLibrary:
	var library: AnimationLibrary = AnimationLibrary.new()
	var hips_at: Vector3 = Vector3.ZERO
	var hips: int = skeleton.find_bone(_bone("pelvis"))
	if hips >= 0:
		hips_at = skeleton.get_bone_rest(hips).origin
	# A retargeted clip's positions are in shares of the hips' height, which
	# the skeleton's motion scale turns back into its own units.
	var motion: float = skeleton.motion_scale if skeleton.motion_scale > 0.0 else 1.0
	# Each file is opened once, however many clips come from it.
	var sources: Dictionary[String, Node] = {}
	for anim_name: StringName in parts.whole_clips:
		var path: String = parts.whole_clips[anim_name]
		if not sources.has(path) and ResourceLoader.exists(path):
			sources[path] = (load(path) as PackedScene).instantiate()
		if not sources.has(path):
			continue
		var wanted: String = parts.whole_clip_names[anim_name] \
				if parts.whole_clip_names.has(anim_name) else ""
		var clip: Animation = whole_clip(sources[path], anim_name, wanted)
		if clip == null:
			continue
		_fit_whole_clip(clip, hips_at, motion)
		if anim_name in LOOSE_HANDED:
			drop_fingers(clip)
		if parts.quiet_idle and anim_name == &"Idle":
			_quiet_stance(clip)
		# Every clip, for everybody: any of them can follow one that bends the back.
		complete_spine(clip, skeleton)
		# A grip made for this character's own hand stays as it was made.
		var own_handed: bool = is_own_handed(path)
		if not own_handed and (player == null or anim_name == &"Hit_Chest"):
			ease_thumbs(clip, skeleton)
		if not own_handed and not parts.fingers_in.is_zero_approx():
			bring_fingers_in(clip, parts.fingers_in)
		clip.loop_mode = Animation.LOOP_NONE if plays_once(anim_name) else Animation.LOOP_LINEAR
		library.add_animation(anim_name, clip)
	for source: Node in sources.values():
		source.free()
	if player != null and _has_fingers:
		var stairs: Dictionary[StringName, Animation] = StairFeet.fitted(hips_at, motion,
				_length_in(library, &"Walk"), _length_in(library, &"Jog_Fwd"), _standing_feet())
		for climb: StringName in stairs:
			library.add_animation(climb, stairs[climb])
	if parts.quiet_idle and library.has_animation(&"Idle"):
		for move: StringName in library.get_animation_list():
			if move.begins_with("Talk_"):
				var resting: String = ""
				if parts.sleeve_clearance > 0.0:
					if move == &"Talk_with_Left_Hand_Raised":
						resting = "Right"
					elif move == &"Talk_with_Right_Hand_Open":
						resting = "Left"
				_standing_gesture(library.get_animation(move), library.get_animation(&"Idle"), resting)
	if library.has_animation(&"Idle"):
		for move: StringName in OVER_STANDING:
			if library.has_animation(move):
				var moved: Animation = library.get_animation(move)
				var sway: Array[Transform3D] = _hip_sway(moved)
				_stand_under(moved, library.get_animation(&"Idle"))
				_sway_over(moved, sway, skeleton)
		for move: StringName in OVER_STANDING_LEGS:
			if library.has_animation(move):
				var pulled: Animation = library.get_animation(move)
				var bob: Array[Transform3D] = _hip_sway(pulled)
				# It was made to be played once: ringing goes round it. The hips come back
				# before the legs are fitted under them, so the boots stay put.
				_close_sway(bob, LOOP_CLOSE_SECONDS)
				_stand_under(pulled, library.get_animation(&"Idle"), false)
				_sway_over(pulled, bob, skeleton)
				_close_loop(pulled, LOOP_CLOSE_SECONDS)
	if library.has_animation(&"Idle"):
		for move: StringName in FROM_STANDING:
			if library.has_animation(move):
				var moved: Animation = library.get_animation(move)
				var sway: Array[Transform3D] = _hip_sway(moved)
				_from_own_stance(moved, library.get_animation(&"Idle"), 0.45)
				_sway_over(moved, sway, skeleton)
		for move: StringName in TO_THE_KNEES + OFF_THE_KNEES:
			if library.has_animation(move):
				_ease_into_stance(library.get_animation(move), library.get_animation(&"Idle"),
						move in OFF_THE_KNEES, STANCE_SECONDS)
		for move: StringName in library.get_animation_list():
			if move.begins_with("React_"):
				_from_own_stance(library.get_animation(move), library.get_animation(&"Idle"))
	_align_sitting_clips(library)
	_carry_on_from_down(library)
	if parts.seated_lift > 0.0:
		for move: StringName in library.get_animation_list():
			# The laid clips put their own hands on the thighs, as made, and so do the
			# twins' own Sitting_ clips (tools/anim/lap_clips.py).
			if _is_twins_bench(move) and not hands_laid(move):
				_rest_hands(library.get_animation(move), parts.seated_lift)
	if parts.seated_feet > 0.0:
		var stance: Animation = (library.get_animation(&"Idle")
				if library.has_animation(&"Idle") else null)
		for move: StringName in library.get_animation_list():
			if move in SEATED_CLIPS or _is_twins_bench(move):
				var fitted: Animation = library.get_animation(move)
				# Planted feet stay planted while the body goes down or up, or rocks where it sits:
				# a seated moment says where. The arrival (-1) walks up to its seat first.
				var seated_at: float = 0.0
				if move == &"Sitting_Enter":
					seated_at = fitted.length
				elif move in [&"Arrive_Sit_Thigh", &"Arrive_Sit_Lap"]:
					seated_at = -1.0
				var rises: bool = move in [&"Sitting_Enter", &"Sitting_Exit", &"Sitting_Exit_Lap"]
				tuck_feet(fitted, skeleton, parts.seated_feet, seated_at, stance if rises else null)
	# Holding something up is one moment of its clip, held.
	if library.has_animation(hold_up_animation):
		library.add_animation(HOLD_UP_STILL,
				still_of(library.get_animation(hold_up_animation), hold_up_at))
	# The poses it has no clip for.
	var forward: Vector3 = Vector3.RIGHT
	var across: Vector3 = Vector3.BACK
	if not library.has_animation(&"Sitting_Idle"):
		# A stool pose for villagers whose pack only contains standing clips.
		library.add_animation(&"Sitting_Idle", _pose_clip({
			"thigh_l": [[forward, -94.0]], "thigh_r": [[forward, -94.0]],
			"calf_l": [[forward, 91.0]], "calf_r": [[forward, 91.0]],
			"upperarm_l": [[across, -58.0], [forward, -12.0]],
			"upperarm_r": [[across, 58.0], [forward, -12.0]],
			"lowerarm_r": [[forward, -65.0]],
		}, 4.0, Vector3(0.0, 0.58, 0.0)))
	var limp: Animation = _pose_clip({
		"spine_01": [[forward, 10.0]], "spine_02": [[forward, 10.0]], "spine_03": [[forward, 8.0]],
		"neck_01": [[forward, 18.0]], "Head": [[forward, 22.0]],
		"upperarm_l": [[across, -34.0], [forward, -22.0]],
		"upperarm_r": [[across, 34.0], [forward, -22.0]],
		"lowerarm_l": [[forward, -28.0]], "lowerarm_r": [[forward, -28.0]],
	}, 0.0, Vector3(0.0, 1.0, 0.0))
	for anim_name: String in LIMP_NAMES:
		if not library.has_animation(anim_name):
			library.add_animation(anim_name, limp)
	# On its back, head towards our +Z (as the packs' character lies), hips
	# just above the floor, arms by its sides.
	var lying: Animation = _pose_clip({
		"upperarm_l": [[across, -20.0], [forward, -14.0]],
		"upperarm_r": [[across, 20.0], [forward, -14.0]],
	}, -90.0, Vector3(0.0, 0.12, -0.38))
	for anim_name: String in LYING_NAMES:
		if not library.has_animation(anim_name):
			library.add_animation(anim_name, lying)
	for anim_name: StringName in library.get_animation_list():
		var fitted: Animation = library.get_animation(anim_name)
		if parts.left_arm_room.has(anim_name):
			open_arm(fitted, skeleton, "Left", parts.left_arm_room[anim_name])
		if parts.right_arm_room.has(anim_name):
			open_arm(fitted, skeleton, "Right", parts.right_arm_room[anim_name])
		_proportion(fitted, parts)
	# Last, so both ends are the arms of the standing they come from and go back to.
	if library.has_animation(&"Idle"):
		for move: StringName in LEFT_ARM_OUT:
			if library.has_animation(move):
				arms_from_standing(library.get_animation(move), library.get_animation(&"Idle"),
						LEFT_ARM_OUT[move], RIGHT_ARM_OUT[move])
		# And what starts from standing starts from the arm that was opened for standing.
		for move: StringName in library.get_animation_list():
			if move.begins_with("React_") or move in FROM_STANDING:
				var clip: Animation = library.get_animation(move)
				var leaves: float = 0.2 if move.begins_with("React_") else 0.45
				var out: Vector4 = Vector4(0.0, leaves, clip.length - 0.4, clip.length)
				arms_from_standing(clip, library.get_animation(&"Idle"), out, out)
	return library


# A clip of the twins' on their bench, which isn't the garrison's own work on one (FROM_DOWN):
# that is made on its seat already.
static func _is_twins_bench(move: String) -> bool:
	return move.begins_with(BENCH_CLIPS) \
			and StringName(move.trim_suffix("_Down").trim_suffix("_Up")) not in FROM_DOWN


## Whether the clip named [param move] already lays its hands on the thighs ([constant HANDS_LAID]).
static func hands_laid(move: String) -> bool:
	for ending: String in HANDS_LAID:
		if move.ends_with(ending):
			return true
	return false


## Whether the clip in a file was made on the hands of whoever plays it.
static func is_own_handed(path: String) -> bool:
	for folder: String in OWN_HANDED:
		if path.contains(folder):
			return true
	return false


## Takes a clip's finger tracks out, leaving the fingers to whoever's playing it.
static func drop_fingers(clip: Animation) -> void:
	var fingers: Array = PROFILE_FINGERS.values()
	for track: int in range(clip.get_track_count() - 1, -1, -1):
		if fingers.has(String(clip.track_get_path(track).get_concatenated_subnames())):
			clip.remove_track(track)


## A borrowed clip folds the thumb as its own hand could: 86 degrees at the tip, which tears
## these hands' skin (#1006). Each joint goes [constant THUMB_SHARE] of the way from its rest.
static func ease_thumbs(clip: Animation, rig: Skeleton3D) -> void:
	for track: int in clip.get_track_count():
		if clip.track_get_type(track) != Animation.TYPE_ROTATION_3D:
			continue
		var joint: String = clip.track_get_path(track).get_concatenated_subnames()
		var bone: int = rig.find_bone(joint)
		if bone < 0 or not joint.contains("Thumb"):
			continue
		var rest: Quaternion = rig.get_bone_rest(bone).basis.get_rotation_quaternion()
		for key: int in clip.track_get_key_count(track):
			var turn: Quaternion = clip.track_get_key_value(track, key)
			clip.track_set_key_value(track, key, rest.slerp(turn, THUMB_SHARE))


## Closes the fingers of every hand a clip moves a little further: [param degrees] at the left and the
## right hand's knuckles, more towards the little finger, and half as much at the joint after.
static func bring_fingers_in(clip: Animation, degrees: Vector2) -> void:
	var shares: Dictionary[String, float] = {"Index": 0.8, "Middle": 1.0, "Ring": 1.15, "Little": 1.3}
	for track: int in clip.get_track_count():
		if clip.track_get_type(track) != Animation.TYPE_ROTATION_3D:
			continue
		var joint: String = clip.track_get_path(track).get_concatenated_subnames()
		var further: float = degrees.x if joint.begins_with("Left") else degrees.y
		if joint.ends_with("Intermediate"):
			further *= 0.5
		elif not joint.ends_with("Proximal"):
			continue
		for finger: String in shares:
			if joint.contains(finger):
				var turn: Quaternion = Quaternion(FINGER_CURL_AXIS, deg_to_rad(further * shares[finger]))
				for key: int in clip.track_get_key_count(track):
					var was: Quaternion = clip.track_get_key_value(track, key)
					clip.track_set_key_value(track, key, was * turn)


## The locomotion and combat packs omit different joints. Without an explicit
## rest key, the previous clip's bend survives even after the blend has ended.
static func complete_spine(clip: Animation, rig: Skeleton3D) -> void:
	var path: String = ""
	for track: int in clip.get_track_count():
		var target: NodePath = clip.track_get_path(track)
		if target.get_concatenated_subnames() == "Chest":
			path = target.get_concatenated_names()
			break
	if path.is_empty():
		return
	for joint: String in ["Spine", "UpperChest"]:
		var bone: int = rig.find_bone(joint)
		var target: NodePath = NodePath(path + ":" + joint)
		if bone < 0 or clip.find_track(target, Animation.TYPE_ROTATION_3D) >= 0:
			continue
		var rest: Basis = rig.get_bone_rest(bone).basis.orthonormalized()
		var track: int = clip.add_track(Animation.TYPE_ROTATION_3D)
		clip.track_set_path(track, target)
		clip.rotation_track_insert_key(track, 0.0, rest.get_rotation_quaternion())


# Local rotation axes fitted to the twins' retargeted clips at the supper table. Lift
# the wrists clear of the thighs. Only the copied arm keys change. Keep the planted feet.
static func _rest_hands(clip: Animation, degrees: float) -> void:
	var axes: Dictionary[StringName, Vector3] = {
		&"LeftLowerArm": Vector3(0.867, 0.096, 0.488),
		&"RightLowerArm": Vector3(0.613, -0.307, -0.729),
	}
	for track: int in clip.get_track_count():
		var bone: StringName = clip.track_get_path(track).get_concatenated_subnames()
		if clip.track_get_type(track) != Animation.TYPE_ROTATION_3D or not axes.has(bone):
			continue
		var turn: Quaternion = Quaternion(axes[bone].normalized(), deg_to_rad(degrees))
		for key: int in clip.track_get_key_count(track):
			var was: Quaternion = clip.track_get_key_value(track, key)
			clip.track_set_key_value(track, key, was * turn)


## Brings the ankles in to [param apart] metres when seated, under the knees. [param seated_at] is a
## seated moment of the clip: each foot moves by what it takes there all the way through, so it
## doesn't slide when the hips move. A foot that has to change places does it in the air:
## [br]- a clip between sitting and standing also takes the [param stance] it stands in, and at its
## other end the feet are as far apart as they are there. They change during the step the clip
## gives them, or in a small one of their own while the seat has the weight.
## [br]- a clip that walks up and ends seated has a [param seated_at] of -1. Its feet are left alone
## until the last step each of them takes.
## [br]Otherwise the hips, the height of the feet and the way they point stay as they were.
static func tuck_feet(clip: Animation, rig: Skeleton3D, apart: float, seated_at: float,
		stance: Animation = null) -> void:
	var hips: int = rig.find_bone("Hips")
	if hips < 0:
		return
	var tracks: Dictionary[String, int] = {}
	for joint: String in ["Hips", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot",
			"RightUpperLeg", "RightLowerLeg", "RightFoot"]:
		var bone: int = rig.find_bone(joint)
		if bone < 0:
			return
		tracks[joint] = _turning_track(clip, rig, bone)
	var above: Dictionary[int, int] = _tracks_between(clip, rig, -1, hips)
	var frames: int = maxi(ceili(clip.length * 30.0), 1)
	var turned: Dictionary[String, Array] = {}
	var sat: float = clip.length if seated_at < 0.0 else seated_at
	# How far each foot moves outward once seated, and before the step that takes it there.
	var seated_step: Dictionary[String, float] = {}
	var first_step: Dictionary[String, float] = {}
	# When that step begins, and where the clip carries the foot from and to.
	var leaves: Dictionary[String, float] = {}
	var from: Dictionary[String, Vector3] = {}
	var travel: Dictionary[String, Vector3] = {}
	for side: String in ["Left", "Right"]:
		seated_step[side] = apart * 0.5 - _ankle_out(clip, rig, side, sat)
		var begins: float = -1.0
		if seated_at < 0.0:
			begins = _last_step(clip, rig, side)
			first_step[side] = 0.0
		elif stance != null:
			begins = clip.length - seated_at
			first_step[side] = (_ankle_out(stance, rig, side, 0.0)
					- _ankle_out(clip, rig, side, begins))
		if begins >= 0.0:
			leaves[side] = begins
			from[side] = _ankle_ground(clip, rig, side, begins)
			travel[side] = _ankle_ground(clip, rig, side, sat) - from[side]
	# Looked up once: the bench clips are thousands of frames between them.
	var rests: Dictionary[String, Vector3] = {}
	for joint: String in tracks:
		rests[joint] = rig.get_bone_rest(rig.find_bone(joint)).origin
		turned[joint] = []
	for frame: int in frames + 1:
		var at: float = minf(frame / 30.0, clip.length)
		var pelvis: Quaternion = _turn_through(clip, rig, above, at)
		var spread: Vector3 = pelvis * (rests["LeftUpperLeg"] - rests["RightUpperLeg"])
		var across: Vector3 = Vector3(spread.x, 0.0, spread.z).normalized()
		for side: String in ["Left", "Right"]:
			var out: Vector3 = across if side == "Left" else -across
			var thigh: String = side + "UpperLeg"
			var shin: String = side + "LowerLeg"
			var foot: String = side + "Foot"
			var thigh_turn: Quaternion = pelvis * clip.rotation_track_interpolate(tracks[thigh], at)
			var shin_turn: Quaternion = thigh_turn * clip.rotation_track_interpolate(
					tracks[shin], at)
			var foot_turn: Quaternion = shin_turn * clip.rotation_track_interpolate(
					tracks[foot], at)
			# Everything from the middle of the hips.
			var hip: Vector3 = pelvis * rests[thigh]
			var knee: Vector3 = hip + thigh_turn * rests[shin]
			var ankle: Vector3 = knee + shin_turn * rests[foot]
			var step: float = seated_step[side]
			var lift: float = 0.0
			if travel.has(side) and travel[side].length() > OWN_STEP:
				var gone: Vector3 = _ankle_ground(clip, rig, side, at) - from[side]
				var part: float = gone.dot(travel[side]) / travel[side].length_squared()
				if seated_at < 0.0 and at <= leaves[side]:
					part = 0.0
				step = lerpf(first_step[side], seated_step[side], clampf(part, 0.0, 1.0))
			elif travel.has(side):
				var part: float = 1.0 - clampf((absf(at - sat) - 0.1) / 0.3, 0.0, 1.0)
				step = lerpf(first_step[side], seated_step[side], smoothstep(0.0, 1.0, part))
				lift = sin(part * PI) * minf(absf(first_step[side] - seated_step[side]), 0.025)
			var goal: Vector3 = ankle + out * step + Vector3.UP * lift
			var bent: Vector3 = _elbow_between(hip, goal, knee, knee.distance_to(hip),
					ankle.distance_to(knee))
			var was: Vector3 = (knee - hip).cross(ankle - knee)
			var now: Vector3 = (bent - hip).cross(goal - bent)
			var thigh_new: Quaternion = _laid_along(knee - hip, was, bent - hip, now) * thigh_turn
			var shin_new: Quaternion = _laid_along(ankle - knee, was, goal - bent, now) * shin_turn
			turned[thigh].append(pelvis.inverse() * thigh_new)
			turned[shin].append(thigh_new.inverse() * shin_new)
			turned[foot].append(shin_new.inverse() * foot_turn)
	turned.erase("Hips")
	for joint: String in turned:
		for key: int in range(clip.track_get_key_count(tracks[joint]) - 1, -1, -1):
			clip.track_remove_key(tracks[joint], key)
		for frame: int in turned[joint].size():
			var turn: Quaternion = turned[joint][frame]
			clip.rotation_track_insert_key(tracks[joint], minf(frame / 30.0, clip.length),
					turn.normalized())


# When a foot leaves the ground for the last place it comes to in a clip, or -1 if it is there all
# the way through.
static func _last_step(clip: Animation, rig: Skeleton3D, side: String) -> float:
	var ends: Vector3 = _ankle_ground(clip, rig, side, clip.length)
	var after: Vector3 = ends
	for frame: int in range(floori(clip.length * 30.0), -1, -1):
		var here: Vector3 = _ankle_ground(clip, rig, side, frame / 30.0)
		# Still, and somewhere else.
		if here.distance_to(ends) > OWN_STEP and (frame == 0 or here.distance_to(after) < 0.001):
			return frame / 30.0
		after = here
	return -1.0


# How far out to its own side of the middle of the hips an ankle is, at one moment.
static func _ankle_out(clip: Animation, rig: Skeleton3D, side: String, at: float) -> float:
	var hips: int = rig.find_bone("Hips")
	var pelvis: Quaternion = _turn_through(clip, rig, _tracks_between(clip, rig, -1, hips), at)
	var other: String = "Right" if side == "Left" else "Left"
	var out: Vector3 = pelvis * (rig.get_bone_rest(rig.find_bone(side + "UpperLeg")).origin
			- rig.get_bone_rest(rig.find_bone(other + "UpperLeg")).origin)
	return _ankle_from_hips(clip, rig, side, at).dot(Vector3(out.x, 0.0, out.z).normalized())


# Where on the ground an ankle is, at one moment, wherever the hips have gone.
static func _ankle_ground(clip: Animation, rig: Skeleton3D, side: String, at: float) -> Vector3:
	var hips: int = rig.find_bone("Hips")
	var place: Vector3 = rig.get_bone_rest(hips).origin
	for track: int in clip.get_track_count():
		if (clip.track_get_type(track) == Animation.TYPE_POSITION_3D
				and clip.track_get_path(track).get_concatenated_subnames() == "Hips"):
			# Kept for a body of standard height, and scaled to this one as it plays.
			place = clip.position_track_interpolate(track, at) * rig.motion_scale
	var above: int = rig.get_bone_parent(hips)
	if above >= 0:
		place = _turn_through(clip, rig, _tracks_between(clip, rig, -1, above), at) * place
	place += _ankle_from_hips(clip, rig, side, at)
	return Vector3(place.x, 0.0, place.z)


static func _ankle_from_hips(clip: Animation, rig: Skeleton3D, side: String, at: float) -> Vector3:
	var hips: int = rig.find_bone("Hips")
	var thigh: int = rig.find_bone(side + "UpperLeg")
	var shin: int = rig.find_bone(side + "LowerLeg")
	var pelvis: Quaternion = _turn_through(clip, rig, _tracks_between(clip, rig, -1, hips), at)
	var thigh_turn: Quaternion = pelvis * _turn_through(clip, rig,
			_tracks_between(clip, rig, hips, thigh), at)
	var shin_turn: Quaternion = pelvis * _turn_through(clip, rig,
			_tracks_between(clip, rig, hips, shin), at)
	return (pelvis * rig.get_bone_rest(thigh).origin
			+ thigh_turn * rig.get_bone_rest(shin).origin
			+ shin_turn * rig.get_bone_rest(rig.find_bone(side + "Foot")).origin)


# Where the joint between [param from] and [param to] goes: the lengths kept, as near as it can
# be to where it was.
static func _elbow_between(from: Vector3, to: Vector3, near: Vector3, upper: float,
		lower: float) -> Vector3:
	var reach: Vector3 = to - from
	var far: float = clampf(reach.length(), absf(upper - lower) + 0.001, upper + lower - 0.001)
	var way: Vector3 = reach.normalized()
	var along: float = (upper * upper - lower * lower + far * far) / (2.0 * far)
	var side: Vector3 = near - from
	side = (side - way * side.dot(way)).normalized()
	return from + way * along + side * sqrt(maxf(upper * upper - along * along, 0.0))


# The turn that takes a bone and its hinge from one way of lying to another.
static func _laid_along(bone: Vector3, hinge: Vector3, bone_now: Vector3, hinge_now: Vector3) -> Quaternion:
	if hinge.length_squared() < 0.0000001 or hinge_now.length_squared() < 0.0000001:
		return Quaternion(bone.normalized(), bone_now.normalized())
	var before: Basis = Basis(bone.normalized(), hinge.normalized(), bone.cross(hinge).normalized())
	var after: Basis = Basis(bone_now.normalized(), hinge_now.normalized(),
			bone_now.cross(hinge_now).normalized())
	return (after * before.transposed()).get_rotation_quaternion()


# The standing mark is under the boots. Centring every clip independently
# throws away the backward travel made while sitting down. Carry that offset
# into both seated loops and the start of the rise, in the rig's own units.
func _align_sitting_clips(library: AnimationLibrary) -> void:
	if not library.has_animation(&"Sitting_Enter"):
		return
	var enter: Animation = library.get_animation(&"Sitting_Enter")
	for i: int in enter.get_track_count():
		var path: NodePath = enter.track_get_path(i)
		if enter.track_get_type(i) != Animation.TYPE_POSITION_3D \
				or path.get_concatenated_subnames() != _bone("pelvis"):
			continue
		var last: int = enter.track_get_key_count(i) - 1
		if last <= 0:
			return
		var from: Vector3 = enter.track_get_key_value(i, 0)
		var to: Vector3 = enter.track_get_key_value(i, last)
		var travel: Vector3 = (to - from) * Vector3(1, 0, 1)
		for clip_name: StringName in library.get_animation_list():
			if not (clip_name in [&"Sitting_Idle", &"Sitting_Talking", &"Sitting_Exit",
					&"Sitting_Exit_Lap"]
					or _is_twins_bench(clip_name)):
				continue
			var clip: Animation = library.get_animation(clip_name)
			var track: int = clip.find_track(path, Animation.TYPE_POSITION_3D)
			if track < 0:
				continue
			for key: int in clip.track_get_key_count(track):
				var at: Vector3 = clip.track_get_key_value(track, key)
				clip.track_set_key_value(track, key, at + travel)
		return


# Fitting a clip takes out where its hips begin, so work begun with a weight shift would jump back
# to the middle: each of FROM_DOWN goes on from where its own _Down ends.
func _carry_on_from_down(library: AnimationLibrary) -> void:
	for work: StringName in FROM_DOWN:
		var down: StringName = StringName("%s_Down" % work)
		if not library.has_animation(down):
			continue
		var getting_there: Animation = library.get_animation(down)
		for i: int in getting_there.get_track_count():
			var path: NodePath = getting_there.track_get_path(i)
			if getting_there.track_get_type(i) != Animation.TYPE_POSITION_3D \
					or path.get_concatenated_subnames() != _bone("pelvis"):
				continue
			var from: Vector3 = getting_there.track_get_key_value(i, 0)
			var last: int = getting_there.track_get_key_count(i) - 1
			var to: Vector3 = getting_there.track_get_key_value(i, last)
			for next: StringName in [work, StringName("%s_Up" % work)]:
				if not library.has_animation(next):
					continue
				var clip: Animation = library.get_animation(next)
				var track: int = clip.find_track(path, Animation.TYPE_POSITION_3D)
				if track < 0:
					continue
				for key: int in clip.track_get_key_count(track):
					var at: Vector3 = clip.track_get_key_value(track, key)
					clip.track_set_key_value(track, key, at + (to - from) * Vector3(1, 0, 1))


# A still pose as a clip: the skeleton at rest, with the bones in
# [param turns] turned (each a list of [axis, degrees] in the skeleton's own
# space, where +X is the character's left, +Y up and +Z its front: turning
# about +X tips what's above forwards), then the whole body tipped
# [param lay] degrees about X (-90 lays it on its back), with the hips at
# [param hips_at], as shares of how high the hips stand at rest. The bones
# are named as the packs name them.
func _pose_clip(turns: Dictionary, lay: float, hips_at: Vector3) -> Animation:
	var clip: Animation = Animation.new()
	clip.length = 1.0
	clip.loop_mode = Animation.LOOP_LINEAR
	var to_skeleton: String = String(_animator.get_node(_animator.root_node).get_path_to(skeleton))
	var hips: int = skeleton.find_bone(_bone("pelvis"))
	# Positions are played multiplied by the skeleton's motion scale.
	var motion: float = skeleton.motion_scale if skeleton.motion_scale > 0.0 else 1.0
	var own_turns: Dictionary = {}
	for pack_name: String in turns:
		own_turns[_bone(pack_name)] = turns[pack_name]
	# Each bone's facing in the skeleton's space, as posed, parents first.
	var posed: Array[Basis] = []
	for bone: int in skeleton.get_bone_count():
		var parent: int = skeleton.get_bone_parent(bone)
		var above: Basis = posed[parent] if parent >= 0 else Basis.IDENTITY
		var local: Basis = skeleton.get_bone_rest(bone).basis.orthonormalized()
		var bone_called: String = skeleton.get_bone_name(bone)
		if own_turns.has(bone_called):
			var list: Array = own_turns[bone_called]
			for entry: Array in list:
				var axis: Vector3 = entry[0]
				var degrees: float = entry[1]
				# Turned in the skeleton's space, on top of what it inherits.
				local = above.inverse() * Basis(axis.normalized(), deg_to_rad(degrees)) * above * local
		posed.append(above * local)
		var shown: Basis = local
		if bone == hips and lay != 0.0:
			shown = Basis(Vector3.RIGHT, deg_to_rad(lay)) * local
		var turn: int = clip.add_track(Animation.TYPE_ROTATION_3D)
		clip.track_set_path(turn, NodePath("%s:%s" % [to_skeleton, bone_called]))
		clip.rotation_track_insert_key(turn, 0.0, shown.get_rotation_quaternion())
		if bone == hips:
			var rest: Vector3 = skeleton.get_bone_rest(bone).origin
			var place: int = clip.add_track(Animation.TYPE_POSITION_3D)
			clip.track_set_path(place, NodePath("%s:%s" % [to_skeleton, bone_called]))
			clip.position_track_insert_key(place, 0.0, (
					Vector3(rest.x + hips_at.x * rest.y, hips_at.y * rest.y, rest.z + hips_at.z * rest.y)
					if lay != 0.0 else rest) / motion)
	return clip


## Opens one arm of [param clip] away from a body too broad for it, by [param room] degrees
## (see [member CharacterParts.left_arm_room]). Worked out in the chest's own frame. The whole
## opening goes to an upper arm within 40 degrees of hanging, and none to one past 75.
static func open_arm(clip: Animation, rig: Skeleton3D, side: String, room: Vector3) -> void:
	var chest: int = rig.find_bone("Chest")
	var upper: int = rig.find_bone(side + "UpperArm")
	var lower: int = rig.find_bone(side + "LowerArm")
	if mini(chest, mini(upper, lower)) < 0:
		return
	var stands: Basis = rig.get_bone_global_rest(chest).basis.orthonormalized().inverse()
	var up: Vector3 = stands * Vector3.UP
	var ahead: Vector3 = stands * Vector3.BACK
	var out: float = 1.0 if side == "Left" else -1.0
	var elbow: Vector3 = rig.get_bone_rest(lower).origin.normalized()
	var upper_track: int = _turning_track(clip, rig, upper)
	var lower_track: int = _turning_track(clip, rig, lower)
	var shoulders: Dictionary[int, int] = _tracks_between(clip, rig, chest, rig.get_bone_parent(upper))
	# The forearm first: it is read against the upper arm as the clip had it.
	for track: int in [lower_track, upper_track]:
		for key: int in clip.track_get_key_count(track):
			var at: float = clip.track_get_key_time(track, key)
			var shoulder: Quaternion = _turn_through(clip, rig, shoulders, at)
			var arm: Quaternion = shoulder * clip.rotation_track_interpolate(upper_track, at)
			var share: float = smoothstep(0.25, 0.75, -(arm * elbow).dot(up))
			var opened: Quaternion = Quaternion(ahead, deg_to_rad(room.x) * share * out) \
					* Quaternion(up, deg_to_rad(room.y) * share * out) * arm
			var turned: Quaternion = shoulder.inverse() * opened
			if track == lower_track:
				var bend: Quaternion = clip.track_get_key_value(track, key)
				turned = opened.inverse() * Quaternion(ahead, deg_to_rad(room.z) * share * out) \
						* opened * bend
			clip.track_set_key_value(track, key, turned.normalized())


# The track that turns [param bone], given one at rest if the import dropped it.
static func _turning_track(clip: Animation, rig: Skeleton3D, bone: int) -> int:
	var path: String = ""
	for track: int in clip.get_track_count():
		var target: NodePath = clip.track_get_path(track)
		if target.get_subname_count() == 0 or rig.find_bone(target.get_concatenated_subnames()) < 0:
			continue
		path = String(target.get_concatenated_names())
		if clip.track_get_type(track) == Animation.TYPE_ROTATION_3D \
				and target.get_concatenated_subnames() == rig.get_bone_name(bone):
			return track
	var added: int = clip.add_track(Animation.TYPE_ROTATION_3D)
	clip.track_set_path(added, NodePath("%s:%s" % [path, rig.get_bone_name(bone)]))
	clip.rotation_track_insert_key(added, 0.0, rig.get_bone_rest(bone).basis.get_rotation_quaternion())
	return added


# The bones from [param bone] up to just below [param from], each with the track that turns it
# (-1 for none). Looked up once: a clip has dozens of tracks and hundreds of keys.
static func _tracks_between(clip: Animation, rig: Skeleton3D, from: int,
		bone: int) -> Dictionary[int, int]:
	var found: Dictionary[int, int] = {}
	while bone >= 0 and bone != from:
		found[bone] = -1
		bone = rig.get_bone_parent(bone)
	for track: int in clip.get_track_count():
		if clip.track_get_type(track) == Animation.TYPE_ROTATION_3D:
			var turned: int = rig.find_bone(clip.track_get_path(track).get_concatenated_subnames())
			if found.has(turned):
				found[turned] = track
	return found


# How the first bone of [param tracks] is turned as the one above the last sees it, at one moment.
static func _turn_through(clip: Animation, rig: Skeleton3D, tracks: Dictionary[int, int],
		at: float) -> Quaternion:
	var turn: Quaternion = Quaternion.IDENTITY
	for bone: int in tracks:
		turn = (clip.rotation_track_interpolate(tracks[bone], at) if tracks[bone] >= 0
				else rig.get_bone_rest(bone).basis.get_rotation_quaternion()) * turn
	return turn


# Gives a clip the look's proportions: every key of its arms and hands is
# the size the parts ask for, whatever size the clip had them.
func _proportion(clip: Animation, parts: CharacterParts) -> void:
	if is_equal_approx(parts.whole_arm_scale, 1.0) and is_equal_approx(parts.whole_hand_scale, 1.0):
		return
	for track: int in range(clip.get_track_count() - 1, -1, -1):
		if clip.track_get_type(track) == Animation.TYPE_SCALE_3D:
			clip.remove_track(track)
	var to_skeleton: String = String(_animator.get_node(_animator.root_node).get_path_to(skeleton))
	var sizes: Dictionary[String, float] = {
		"upperarm_l": parts.whole_arm_scale, "upperarm_r": parts.whole_arm_scale,
		"hand_l": parts.whole_hand_scale, "hand_r": parts.whole_hand_scale,
	}
	for pack_name: String in sizes:
		if skeleton.find_bone(_bone(pack_name)) < 0:
			continue
		var track: int = clip.add_track(Animation.TYPE_SCALE_3D)
		clip.track_set_path(track, NodePath("%s:%s" % [to_skeleton, _bone(pack_name)]))
		clip.scale_track_insert_key(track, 0.0, Vector3.ONE * sizes[pack_name])


# The head and neck of [param path]'s body, and its eyes.
func _add_head(path: String) -> void:
	var source: Node = (load(path) as PackedScene).instantiate()
	for mesh: MeshInstance3D in source.find_children("*", "MeshInstance3D", true, false):
		# The base character's own eyebrows: the parts bring their own.
		if mesh.name == "Eyebrows":
			continue
		if mesh.name != "Eyes" and mesh.skin != null:
			var key: String = "%s:%s" % [path, mesh.name]
			if not _heads.has(key):
				_heads[key] = cut_out(mesh.mesh as ArrayMesh, mesh.skin, HEAD_BONES)
			mesh.mesh = _heads[key]
		_move_to_skeleton(mesh)
	source.free()


# Every mesh in [param path], onto our skeleton, tinted [param colour].
func _add_meshes(path: String, colour: Color) -> void:
	var source: Node = (load(path) as PackedScene).instantiate()
	for mesh: MeshInstance3D in source.find_children("*", "MeshInstance3D", true, false):
		for surface: int in mesh.mesh.get_surface_count():
			var own: BaseMaterial3D = mesh.mesh.surface_get_material(surface) as BaseMaterial3D
			if own == null:
				continue
			var tinted: BaseMaterial3D = own.duplicate() as BaseMaterial3D
			tinted.albedo_color = colour
			mesh.set_surface_override_material(surface, tinted)
		_move_to_skeleton(mesh)
	source.free()


func _move_to_skeleton(mesh: MeshInstance3D) -> void:
	mesh.get_parent().remove_child(mesh)
	mesh.owner = null
	skeleton.add_child(mesh)
	mesh.transform = Transform3D.IDENTITY
	mesh.skeleton = NodePath("..")


# Every animation in the animation files, moving our skeleton.
func _library(animator_root: Node) -> AnimationLibrary:
	var library: AnimationLibrary = AnimationLibrary.new()
	var to_skeleton: NodePath = animator_root.get_path_to(skeleton)
	for path: String in animation_files:
		if not ResourceLoader.exists(path):
			continue
		var source: Node = (load(path) as PackedScene).instantiate()
		var ratio: float = 1.0
		var skeletons: Array[Node] = source.find_children("*", "Skeleton3D", true, false)
		if not skeletons.is_empty():
			var theirs: float = hip_height(skeletons[0] as Skeleton3D)
			var ours: float = hip_height(skeleton)
			if theirs > 0.0 and ours > 0.0:
				ratio = ours / theirs
		for found: Node in source.find_children("*", "AnimationPlayer", true, false):
			var animator: AnimationPlayer = found as AnimationPlayer
			for anim_name: StringName in animator.get_animation_list():
				if library.has_animation(anim_name):
					library.remove_animation(anim_name)
				library.add_animation(anim_name,
						retarget(animator.get_animation(anim_name), to_skeleton, ratio))
		source.free()
	return library


# How far a toe joint sits above the boot's sole at rest, in metres in this
# node's space: the toe's rest height less the lowest point of the outfit.
func _rest_toe_height() -> float:
	var toe: int = skeleton.find_bone(_bone(TOE_BONES[0]))
	if toe < 0:
		return 0.0
	var toe_at: Vector3 = skeleton.global_transform * skeleton.get_bone_global_rest(toe).origin
	var lowest: float = INF
	for mesh: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", true, false):
		var box: AABB = mesh.global_transform * mesh.get_aabb()
		lowest = minf(lowest, to_local(box.position).y)
	if lowest == INF:
		lowest = 0.0
	return to_local(toe_at).y - lowest


# The speed the walk was made for: plays it through once, watching a toe.
# While that foot is down it sweeps backwards under the body exactly as fast
# as the body is meant to go forwards, so that's the speed.
func _measure_stride(anim_name: StringName) -> float:
	var walk: StringName = StringName("%s/%s" % [LIBRARY, anim_name])
	var toe: int = skeleton.find_bone(_bone(TOE_BONES[0]))
	if not _animator.has_animation(walk) or toe < 0:
		return 0.0
	var length: float = _animator.get_animation(walk).length
	if length <= 0.0:
		return 0.0
	const SAMPLES: int = 60
	var step: float = length / SAMPLES
	var heights: PackedFloat32Array = []
	var alongs: PackedFloat32Array = []
	_animator.play(walk)
	for sample: int in SAMPLES + 1:
		_animator.seek(step * sample, true)
		var at: Vector3 = to_local(skeleton.global_transform
				* skeleton.get_bone_global_pose(toe).origin)
		heights.append(at.y)
		alongs.append(at.z)
	_animator.stop()
	# Down is within 2 cm of the lowest the toe gets.
	var lowest: float = INF
	for height: float in heights:
		lowest = minf(lowest, height)
	var swept: float = 0.0
	var time_down: float = 0.0
	# The clip goes round, so its middle is found on a circle.
	var middle: Vector2 = Vector2.ZERO
	for sample: int in SAMPLES:
		if heights[sample] < lowest + 0.02 and heights[sample + 1] < lowest + 0.02:
			# Forward is -Z, so a planted foot moves towards +Z.
			swept += alongs[sample + 1] - alongs[sample]
			time_down += step
			middle += Vector2.from_angle(TAU * (sample + 0.5) / SAMPLES)
	if not middle.is_zero_approx():
		_foot_down[anim_name] = fposmod(middle.angle() / TAU, 1.0)
	return swept / time_down if time_down > 0.0 and swept > 0.0 else 0.0


# Shuts or opens the eyes: shut, the eyeballs aren't drawn, which leaves
# the lids' own shadowed hollow.
func _show_eyes() -> void:
	if skeleton == null:
		return
	if _whole:
		# No eyelids to shut: the stylised shader paints the eyes over. Only
		# on the body, not the clothes (a blue shirt is eye-coloured).
		for child: Node in skeleton.get_children():
			var body: MeshInstance3D = child as MeshInstance3D
			if body != null and not String(body.name).begins_with("Outfit_"):
				body.set_instance_shader_parameter(&"eyes_shut", 1.0 if eyes_shut else 0.0)
		return
	for mesh: MeshInstance3D in skeleton.find_children("Eyes", "MeshInstance3D", true, false):
		mesh.visible = not eyes_shut


# Jumps, or drops off an edge, in the character's own clips (tools/anim/dodge_clips.py). From a run,
# the knee that leads is the one whose foot is off the ground. Returns whether they have any.
func _leap(pace: float) -> bool:
	var seconds: float = 2.0 * player.rise_seconds
	if not player.jumping:
		# Over the edge with no push: straight into the fall, or from the top of the jump.
		if act(FALLING, 0.0, 0.0, clip_length(FALLING), Pose.JUMP, 0.16):
			_leapt = FALLING
			return true
		if not act(&"Leap_Up", 0.0, 0.0, seconds, Pose.JUMP):
			return false
		_leapt = &"Leap_Up"
		_animator.seek(0.5 * _animator.current_animation_length)
		_act_left = 0.5 * seconds
		return true
	var clip: StringName = &"Leap_Up"
	if pace >= run_from:
		var cycle: float = step_cycle()
		var on: StringName = current_clip()
		var down: float = _foot_down[on] if _foot_down.has(on) else 0.0
		var left_down: bool = cycle >= 0.0 and absf(wrapf(cycle - down, -0.5, 0.5)) < 0.25
		clip = &"Leap_Right" if left_down else &"Leap_Left"
	if not act(clip, 0.0, 0.0, seconds, Pose.JUMP):
		return false
	_leapt = clip
	return true


# Still no ground when the jump is over: the arms and legs keep going instead of freezing as they were.
func _keep_falling() -> void:
	var full: StringName = StringName("%s/%s" % [LIBRARY, FALLING])
	if not _animator.has_animation(full):
		return
	_animator.play(full, 0.18)
	_animator.speed_scale = 1.0


# A dodge: plays its stretch of its animation.
func _on_dodged(move: DodgeMove) -> void:
	_recovery = &""
	_hop_side = 0.0
	_dodge_hop = clampf(move.hop * 0.3, 0.0, 1.0)
	if move.id == &"sidehop":
		_hop_side = signf(player.dodge_direction.dot(Dodge.right_of(player.combat_forward())))
	# Only the tucked shape of it: [method _turn_for_flip] turns them over. Whoever has none jumps.
	if move.flips and act(&"Backflip", 0.0, 0.0, move.seconds, Pose.DODGE):
		return
	act(move.animation, move.animation_from, move.animation_length, move.seconds, Pose.DODGE)


# A cancelled swing must not keep playing or queue its recovery through the hit.
func _on_hurt(_halves: int) -> void:
	if _directed or not player.controls_enabled:
		return
	_recovery = &""
	_keeper_blow = is_instance_valid(_duellist.chainkeeper) and _duellist.chainkeeper.phase in [
			&"punch", &"backhand", &"shove", &"knee"]
	_recoil_left = 0.30
	_blow = _duellist.hurt_direction.slide(Vector3.UP).normalized() if _keeper_blow else Vector3.ZERO
	_floored = false
	var fall_time: float = Chainkeeper.CHARGE_FLIGHT if is_instance_valid(
			_duellist.chainkeeper) and _duellist.chainkeeper.phase in [&"charge", &"punch", &"backswing"] else THROWN.y
	if _duellist.was_thrown and act(&"Hit_Knockback", 0.0, THROWN.x, fall_time, Pose.HURT):
		_floored = true
		_recoil_left = 0.0
	elif act(&"Hit_Chest", 0.0, 0.0,
			maxf(_duellist.stumble_seconds + 0.05, clip_length(&"Hit_Chest")), Pose.HURT):
		return
	elif pose in [Pose.STRIKE, Pose.RECOVER, Pose.DODGE, Pose.CHARGE]:
		_act_left = 0.0
		play(Pose.IDLE)


# Through a backflip, turns the character head over heels backwards, once
# round, about its hips; otherwise leaves it upright.
func _turn_for_flip() -> void:
	var angle: float = flip_angle()
	if angle == 0.0 and character.rotation.x == 0.0:
		return
	character.rotation.x = angle
	# Turned about the hips, not the feet: move it so the hips stay put. Its
	# forward is -Z, so backwards (head first towards +Z) is a negative turn.
	var pivot: float = hip_height(skeleton) * body_scale
	var hips: Vector3 = Vector3.UP * (pivot if pivot > 0.0 else FLIP_PIVOT_HEIGHT)
	var turned: Vector3 = Vector3(0.0, hips.y * cos(angle), -hips.y * sin(angle))
	var lift: float = character.position.y if angle == 0.0 else 0.0
	character.position = Vector3(0.0, lift, 0.0) + hips - turned


## How far round the backflip has turned the character, in radians: 0
## upright, down to minus a full turn as it lands. 0 when not flipping.
func flip_angle() -> float:
	if player == null or player.dodge_move == null or not player.dodge_move.flips:
		return 0.0
	return -TAU * smoothstep(0.0, 1.0, player.dodge_progress())


# A cut of the knife: plays its stretch of its animation (or the plain
# strike, if the library hasn't got it), then its recovery.
func _on_cut_started(cut: KnifeCut) -> void:
	if not act(cut.animation, cut.animation_from, cut.animation_length, cut.seconds,
			Pose.STRIKE):
		act(strike_animation, 0.0, 0.0, cut.seconds, Pose.STRIKE)
	_recovery = cut.recovery_animation


func _hand(bone: String) -> BoneAttachment3D:
	var hand: BoneAttachment3D = BoneAttachment3D.new()
	hand.name = bone.capitalize().replace(" ", "")
	hand.bone_name = bone
	skeleton.add_child(hand)
	return hand


# What turns a node on [param bone] so that, at rest, its axes are the
# character's own (+Z behind: the models face +Z, turned about to walk).
func _upright_fix(bone: int) -> Basis:
	if bone < 0:
		return Basis.IDENTITY
	var rest: Basis = skeleton.get_bone_global_rest(bone).basis.orthonormalized()
	return rest.inverse() * Basis(Vector3.UP, PI)


func _undress() -> void:
	_has_fingers = false
	_finger_joints.clear()
	_easing.clear()
	_resting.clear()
	# A whole character's hands are ours, not its skeleton's.
	for hand: Node3D in _hand_fixes:
		if is_instance_valid(hand):
			hand.queue_free()
	_hand_fixes.clear()
	_hands_lie.clear()
	_hand_bones.clear()
	_whole_meshes.clear()
	_eye_bodies.clear()
	_scarf_bodies.clear()
	_whole_head = -1
	_whole_hips = -1
	_whole = false
	_held_up = false
	_whole_parts = null
	_whole_moves = null
	if character != null:
		character.queue_free()
	character = null
	skeleton = null
	right_hand = null
	left_hand = null
	back = null
	belt = null
	_animator = null
	_arm = null
	_lifts.clear()
	_chop_arm = null
	_head = null
	_legs = null
	_posture = null
	_recoil_left = 0.0
	_act_left = 0.0
	_recovery = &""


# Points each raised hand at its side of the hold-up point, so the hands
# meet round what they hold.
func _aim_lifts() -> void:
	var point: Vector3 = hold_up_point()
	var across: Vector3 = global_basis.x.normalized() * hold_up_spread
	for lift: ArmReach in _lifts:
		lift.elbow_pole = Vector3.ZERO
		lift.palm_down = false
		lift.fist = Vector3.ONE
		lift.wrist_curl = 0.0
	if _lifts.size() == 2:
		# The character faces -Z, so its right hand is towards +X.
		_lifts[0].target = point - across
		_lifts[1].target = point + across


# A directed pose that plays once hands back to the move driver when it's done;
# a held one stays on its last frame, a looping one goes round.
func _follow_directed() -> void:
	if _directed_to_idle and not _animator.is_playing():
		release_pose()


## Whether a cutscene has them in one of the [constant CARRIED_CLIPS].
func is_carried() -> bool:
	return _directed and _animator != null and _is_carried(current_clip())


func _is_carried(anim_name: StringName) -> bool:
	for start: String in CARRIED_CLIPS:
		if anim_name.begins_with(start):
			return true
	return false


func _start_carry() -> void:
	if _carry != null:
		_carry.start()


# First under the skeleton, so the head and the arms still have the last word.
func _add_carry() -> void:
	_carry = null
	for known: StringName in _whole_moves.get_animation_list():
		if _is_carried(known):
			_carry = PoseCarry.new()
			_carry.name = "PoseCarry"
			_carry.hips = skeleton.find_bone(_bone("pelvis"))
			skeleton.add_child(_carry)
			return


# Puts back how the directed clip looped before the cutscene changed it.
func _restore_loop() -> void:
	if _directed_clip != null:
		_directed_clip.loop_mode = _directed_loop
		_directed_clip = null


# Shows [member shown_clip] at [member shown_at], paused: whoever times it
# moves it on. Returns whether there's such a clip to show.
func _show_clip() -> bool:
	var full: StringName = StringName("%s/%s" % [LIBRARY, shown_clip])
	if not _animator.has_animation(full):
		return false
	if _animator.assigned_animation != String(full):
		_shown_from.clear()
		_shown_left = shown_fade
		_shown_was = Engine.get_process_frames()
		if shown_fade > 0.0:
			for bone: int in skeleton.get_bone_count():
				_shown_from.append(skeleton.get_bone_pose(bone))
		_animator.play(full, 0.0)
	_animator.pause()
	_animator.speed_scale = 1.0
	_animator.seek(shown_at, true)
	_melt_into_shown()
	return true


# Part of the way from how the last clip left every bone.
func _melt_into_shown() -> void:
	if _shown_left <= 0.0 or _shown_from.size() != skeleton.get_bone_count():
		return
	# Once a drawn frame, however often it's shown.
	if Engine.get_process_frames() != _shown_was:
		_shown_was = Engine.get_process_frames()
		_shown_left -= get_process_delta_time()
	var still: float = smoothstep(0.0, 1.0, _shown_left / shown_fade) if shown_fade > 0.0 else 0.0
	for bone: int in _shown_from.size():
		skeleton.set_bone_pose(bone,
				skeleton.get_bone_pose(bone).interpolate_with(_shown_from[bone], still))


# Reaches each hand for its grip (see [member grip]).
func _aim_grips() -> void:
	if _lifts.size() != 2:
		return
	var grips: Array[Node3D] = [grip_left, grip_right]
	for side: int in 2:
		var held: Node3D = grips[side]
		_lifts[side].amount = grip if is_instance_valid(held) else 0.0
		# Bent at the elbow to keep the palm on the handle: elbows down and
		# back, the way they go pulling an oar in. The character faces -Z.
		_lifts[side].elbow_pole = global_basis.z.normalized() * 0.6 - global_basis.y.normalized()
		# Holding from above, knuckles up: the palm rests on top of the handle.
		_lifts[side].palm_down = true
		# With finger bones the hand closes round the handle; without, the
		# hand bone is squashed and bent at the wrist to read as a fist.
		_lifts[side].fist = GRIP_FIST if _whole and not _has_fingers else Vector3.ONE
		_lifts[side].wrist_curl = GRIP_CURL if _whole and not _has_fingers else 0.0
		_lifts[side].grip = grip * finger_grip \
				if is_instance_valid(held) and _has_fingers else 0.0
		if is_instance_valid(held):
			_lifts[side].target = held.global_position + Vector3.UP * grip_lift
	# A hand's relaxed curl bends on top of whatever the pose has: a gripping
	# hand skips it, or it'd close twice.
	_relax_left_hand(not (is_instance_valid(grip_left) and _has_fingers))
	_relax_right_hand(not (is_instance_valid(grip_right) and _has_fingers))


# Lets the left hand rest a little closed ([param relaxed]) when the clip
# leaves its fingers alone, or not (something else is closing them).
func _relax_left_hand(relaxed: bool) -> void:
	if _arm != null:
		_arm.relaxed_grip = RELAXED_GRIP if relaxed and _has_fingers else 0.0


# The same for the right hand.
func _relax_right_hand(relaxed: bool) -> void:
	if _chop_arm != null:
		_chop_arm.relaxed_grip = RELAXED_GRIP if relaxed and _has_fingers else 0.0


# A whole character puts on the outfit [member outfit_name] names: its
# model dresses again, and [method _hook_whole] wires this to it.
func _change_outfit() -> void:
	var dresser: ThirdPartyModel = character as ThirdPartyModel
	if dresser == null or _whole_parts == null:
		return
	var wearing: CharacterOutfit = outfit_for(_whole_parts, undressed, outfit_name)
	dresser.dress_as(model_for(_whole_parts, wearing), pieces_for(wearing))


func _show_stand_ins(shown: bool) -> void:
	for stand_in: VisualInstance3D in stand_ins:
		if stand_in != null:
			stand_in.visible = shown


# Strikes the hold-up pose ([param up]) or goes back to standing, blending
# over [member hold_up_blend] seconds.
func _strike_hold_up(up: bool) -> void:
	_held_up = up
	_act_left = 0.0
	_animator.speed_scale = 1.0
	if up:
		_animator.play(StringName("%s/%s" % [LIBRARY, HOLD_UP_STILL]), hold_up_blend)
		return
	pose = Pose.IDLE
	_animator.play(StringName("%s/%s" % [LIBRARY, idle_animation]), hold_up_blend * 0.6)


# Holds the pose to hold: in the editor the [member editor_pose] if there is
# one, and otherwise [member held_animation].
func _hold_chosen() -> void:
	if Engine.is_editor_hint():
		if not editor_pose.is_empty():
			hold(editor_pose, editor_pose_at)
		return
	if not held_animation.is_empty():
		hold(held_animation, held_at)


func _fit_knees() -> void:
	if player == null or Engine.is_editor_hint():
		return
	_knees = LandingBend.new()
	_knees.body = self
	for side: String in ["_l", "_r"]:
		for joint: String in ["thigh", "calf", "foot"]:
			_knees.bones.append(skeleton.find_bone(_bone(joint + side)))
	if _whole and _has_fingers:
		_posture = PlayablePosture.new()
		_posture.body = self
		_posture.hips = skeleton.find_bone("Hips")
		_posture.spine = skeleton.find_bone("Spine")
		_posture.neck = skeleton.find_bone("Neck")
		_posture.legs = _knees.bones
		skeleton.add_child(_posture)
	skeleton.add_child(_knees)
	_feet = GroundedFeet.new()
	_feet.player = player
	_feet.body = get_parent_node_3d()
	_feet.hips = skeleton.find_bone(_bone("pelvis"))
	_feet.legs = _knees.bones
	_feet.sole_height = _toe_height
	for toe: String in TOE_BONES:
		_feet.toes.append(skeleton.find_bone(_bone(toe)))
	skeleton.add_child(_feet)
	if not _has_fingers:
		return
	_stairs = StairFeet.new()
	_stairs.player = player
	_stairs.body = get_parent_node_3d()
	_stairs.figure = self
	_stairs.hips = _feet.hips
	_stairs.legs = _feet.legs
	_stairs.toes = _feet.toes
	_stairs.sole_height = _toe_height
	_stairs.standing = _standing_feet()
	skeleton.add_child(_stairs)


func _length_in(library: AnimationLibrary, move: StringName) -> float:
	return library.get_animation(move).length if library.has_animation(move) else 1.0


# How much of the walk a staircase has taken over, 0 to 1.
func _on_stairs() -> float:
	return _stairs.share if is_instance_valid(_stairs) else 0.0


# Plays the clip as fast as the feet go round on the stairs, so they and the
# body are in step. Any difference between them is eased away, not jumped.
func _keep_step(delta: float) -> void:
	var length: float = _animator.current_animation_length
	if length <= 0.0 or delta <= 0.0:
		return
	var gone: float = wrapf(_stairs.gait.phase - _stair_phase, -0.5, 0.5)
	if absf(gone) > 0.2:
		gone = 0.0
	_stair_phase = _stairs.gait.phase
	var behind: float = wrapf(_stair_phase - _animator.current_animation_position / length,
			-0.5, 0.5)
	var on: float = gone + behind * (1.0 - exp(-10.0 * delta))
	_animator.speed_scale = clampf(on * length / delta, 0.0, 4.0)


func _on_mantle_started(seconds: float, lip: Vector3) -> void:
	if not _directed and not _held_up:
		_brace_left = seconds
		_brace_point = lip - get_parent_node_3d().global_basis.x * 0.21
		var clip: StringName = ledge_clip(lip.y - player.global_position.y)
		_on_ledge = act(clip, 0.0, 0.0, clip_length(clip), Pose.JUMP, 0.05)
		if _on_ledge:
			_ledge_over = lip.y - player.global_position.y - LEDGES[clip]
		else:
			act(&"Jump_Start", 0.0, 0.43, seconds, Pose.JUMP)


## The clip for getting up onto something [param rise] metres high: the one made for the nearest height.
func ledge_clip(rise: float) -> StringName:
	var nearest: StringName = &"Ledge_Low"
	for clip: StringName in LEDGES:
		if absf(LEDGES[clip] - rise) < absf(LEDGES[nearest] - rise):
			nearest = clip
	return nearest


# The game lifts them by the height there is and the clip expects its own, so the hands and the boot that's up are
# out by the difference, less and less of it the further up they are. Once they're there, moving off comes first.
func _climb_on() -> void:
	var gone: float = Player3D.MANTLE_SECONDS - _brace_left
	position.y += _ledge_over * smoothstep(0.0, 0.05, gone) \
			* (1.0 - smoothstep(0.0, 0.56, gone / Player3D.MANTLE_SECONDS))
	if _brace_left <= 0.0 and pose == Pose.JUMP:
		pose = Pose.RECOVER


func _on_landed(drop: float, _takeoff: Vector3) -> void:
	if drop > 18.0 or _directed or not is_visible_in_tree():
		return
	# Moving off gives way to it at once (see _process), so a long drop never holds anybody up.
	# A cut, a dodge or a blow in the air is still going on: only the knees give under it.
	var busy: bool = is_acting() and pose in [Pose.STRIKE, Pose.PARRY, Pose.CHARGE, Pose.DODGE, Pose.HURT]
	if drop >= LONG_DROP and player.controls_enabled and not player.is_walking and not busy \
			and act(LANDING, 0.0, 0.0, clip_length(LANDING), Pose.RECOVER, 0.06):
		return
	_land(clampf(0.28 + drop * 0.24, 0.28, 1.0))


# Feet on the ground: the knees give by [param weight] (0 to 1) and straighten again.
func _land(weight: float) -> void:
	_landing_weight = weight
	_landing_left = 0.28


## Phase of the actual locomotion clip. Directed animation and actions stay quiet.
func step_cycle() -> float:
	if _directed or _held_up or pose != Pose.WALK or _animator == null \
			or not _animator.is_playing() or _animator.current_animation_length <= 0.0:
		return -1.0
	return _animator.current_animation_position / _animator.current_animation_length


## Project the animated ankle onto the supporting plane, including on slopes.
func footprint(left: bool) -> Vector3:
	var index: int = skeleton.find_bone(_bone("foot_l" if left else "foot_r"))
	var centre: Vector3 = player.global_position
	if index < 0:
		return centre
	var point: Vector3 = skeleton.to_global(skeleton.get_bone_global_pose(index).origin)
	var normal: Vector3 = player.get_floor_normal()
	var offset: Vector3 = (point - centre).slide(Vector3.UP).limit_length(0.38)
	offset.y = -normal.dot(offset) / maxf(0.5, normal.y)
	return centre + offset


## Where one of their feet is now: its origin is under the ankle, and its z runs along the
## ground towards the ball of the foot, as long as it is that far. The z is zero if their
## skeleton has no such bones.
func sole_at(left: bool) -> Transform3D:
	var none: Transform3D = Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO),
			global_position)
	if skeleton == null:
		return none
	var ankle: int = skeleton.find_bone(_bone("foot_l" if left else "foot_r"))
	var ball: int = skeleton.find_bone(_bone("ball_l" if left else "ball_r"))
	if ankle < 0 or ball < 0:
		return none
	var from: Vector3 = skeleton.to_global(skeleton.get_bone_global_pose(ankle).origin)
	var to: Vector3 = skeleton.to_global(skeleton.get_bone_global_pose(ball).origin)
	# Its whole length, even up on its toes: a foot is no shorter for being tipped.
	var along: Vector3 = (to - from).slide(Vector3.UP).normalized() * from.distance_to(to)
	return Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, along), from)


## How big the sole of what they have on that foot is: see [method FootSize.sole_of].
func sole_size(left: bool) -> Rect2:
	var ankle: int = skeleton.find_bone(_bone("foot_l" if left else "foot_r"))
	var ball: int = skeleton.find_bone(_bone("ball_l" if left else "ball_r"))
	return FootSize.sole_of(self, skeleton, ankle, ball) if ankle >= 0 and ball >= 0 else Rect2()


## A shorter, quicker climb and a longer downhill reach. Cross slopes stay neutral.
static func slope_stride(motion: Vector3, normal: Vector3) -> float:
	var grade: float = -normal.dot(motion.normalized())
	var running: float = smoothstep(1.0, 3.0, motion.length())
	return 1.0 - clampf(grade * 0.32, -0.10, 0.15) * running


## One transition per change of intent. Keep a running reversal in the jog
## cycle while travel briefly passes through zero.
class StrideChange extends RefCounted:
	enum Kind { NONE, PUSH, PIVOT, BRAKE }

	var kind: Kind = Kind.NONE
	var side: float = 0.0
	var _previous: Vector3 = Vector3.ZERO
	var _moving: bool = false
	var _phase: float = 1.0
	var _strength: float = 0.0

	func advance(delta: float, travel: Vector3, intent: Vector3, angle: float, run: float) -> void:
		var moving: bool = not intent.is_zero_approx()
		var speed: float = _previous.length()
		if not moving and _moving and speed > 1.0:
			_begin(Kind.BRAKE, speed)
		elif moving and not _moving and travel.length() > 0.1:
			_begin(Kind.PUSH, run)
		elif moving and speed >= run and _previous.normalized().dot(intent) < -0.5 \
				and not pivoting():
			_begin(Kind.PIVOT, speed)
			side = signf(angle)
		_previous = travel
		_moving = moving
		_phase = minf(1.0, _phase + delta / (0.23 if kind == Kind.BRAKE else 0.18))
		if _phase >= 1.0:
			kind = Kind.NONE

	# Continuing a run after landing or a dodge is not another push-off.
	func reset(moving: bool = false) -> void:
		_previous = Vector3.ZERO
		_moving = moving
		_phase = 1.0
		kind = Kind.NONE

	func pivoting() -> bool:
		return kind == Kind.PIVOT

	func outside_foot() -> int:
		if not pivoting():
			return -1
		return 1 if side > 0.0 else 0

	func weight() -> float:
		return sin(PI * _phase) * _strength if kind != Kind.NONE else 0.0

	func _begin(next: Kind, speed: float) -> void:
		kind = next
		_strength = smoothstep(0.5, 4.0, speed)
		_phase = 0.0


## Keep some of each clip's lean, without flattening the slope or sprint tilt
## applied on the parent. No change to the hips, foot contacts or root motion.
class PlayablePosture extends SkeletonModifier3D:
	var body: CharacterModel
	var hips: int
	var spine: int
	var neck: int
	var legs: Array[int] = []
	var enabled: bool = false
	var hop: float = 0.0
	var stance: float = 0.0
	var recoil: float = 0.0
	## How much of a clip's lean is taken out: none on stairs.
	var straighten: float = 1.0
	var guard_weight: float = 0.0
	var guard: Dictionary[int, Quaternion] = {}

	var _target: Dictionary[int, Quaternion] = {}
	var _motion: Dictionary[int, Quaternion] = {}

	func begin_frame() -> void:
		_target.clear()

	func clear_motion() -> void:
		_motion.clear()

	const IMPACTS: AnimationLibrary = preload("res://data/art/impact_layers.tres")

	# Crossfade the two nearest Blender actions in the twin's frame of
	# reference. A knock from the left still reads correctly while unlocked.
	func react(kind: String, phase: float, world_force: Vector3) -> void:
		var local: Vector3 = get_skeleton().global_basis.inverse() * world_force
		var share: float = absf(local.x) / maxf(0.001, absf(local.x) + absf(local.z))
		sample(StringName(kind + ("_left" if local.x > 0 else "_right")), phase, share, IMPACTS)
		sample(StringName(kind + ("_ahead" if local.z > 0 else "_behind")), phase, 1.0 - share, IMPACTS)

	func sample(key: StringName, phase: float = 0.0, weight: float = 1.0,
			library: AnimationLibrary = ArmReach.LAYERS) -> void:
		if absf(weight) < 0.001:
			return
		var clip: Animation = library.get_animation(key)
		var rig: Skeleton3D = get_skeleton()
		for track: int in clip.get_track_count():
			var joint: String = clip.track_get_path(track).get_concatenated_subnames()
			var index: int = rig.find_bone(joint)
			if index < 0:
				continue
			var offset: Quaternion = clip.rotation_track_interpolate(track, clampf(phase, 0.0, 1.0))
			var previous: Quaternion = _target.get(index, Quaternion.IDENTITY)
			# A negative weight mirrors a turn or hop. Keep both arms open for balance.
			if weight < 0.0 and joint in ["Chest", "Neck"]:
				offset = Quaternion(offset.x, -offset.y, -offset.z, offset.w)
			_target[index] = previous * Quaternion.IDENTITY.slerp(offset, absf(weight))

	func blend_motion(delta: float) -> void:
		var blend: float = 1.0 - exp(-36.0 * delta)
		for index: int in _target:
			if not _motion.has(index):
				_motion[index] = Quaternion.IDENTITY
		for index: int in _motion:
			var goal: Quaternion = _target.get(index, Quaternion.IDENTITY)
			_motion[index] = _motion[index].slerp(goal, blend)

	func _apply_motion(rig: Skeleton3D) -> void:
		for index: int in _motion:
			var rotation: Quaternion = rig.get_bone_pose_rotation(index)
			rig.set_bone_pose_rotation(index, rotation * _motion[index])

	# Take only the arms from the ready pose so the feet can move independently.
	func read_guard(clip: Animation, rig: Skeleton3D) -> void:
		for track: int in clip.get_track_count():
			if clip.track_get_type(track) != Animation.TYPE_ROTATION_3D:
				continue
			var joint: String = clip.track_get_path(track).get_concatenated_subnames()
			if joint.ends_with("UpperArm") or joint.ends_with("LowerArm") or joint.ends_with("Hand"):
				var index: int = rig.find_bone(joint)
				if index >= 0:
					guard[index] = clip.rotation_track_interpolate(track, 0.0)

	static func correction(lean: float) -> float:
		# A neutral eight-degree lean becomes three. Keep the follow-through.
		# Ignore inverted frames while the roll blends back into locomotion.
		var upright: float = 1.0 - smoothstep(deg_to_rad(70.0), deg_to_rad(95.0), lean)
		return clampf(lean * 0.60, 0.0, deg_to_rad(32.0)) * upright

	func _process_modification() -> void:
		if not enabled or mini(hips, mini(spine, neck)) < 0:
			return
		var rig: Skeleton3D = get_skeleton()
		var local: Basis = rig.global_basis.inverse() * body.global_basis
		if body.pose == Pose.DODGE and is_zero_approx(hop):
			_apply_motion(rig)
			return
		var pelvis: Vector3 = rig.get_bone_global_pose(hips).origin
		var upright: Vector3 = local.inverse() * (rig.get_bone_global_pose(neck).origin - pelvis)
		var lean: float = atan2(-upright.z, upright.y)
		var angle: float = correction(lean) * straighten + recoil * 0.31
		var turn: Basis = Basis(local.x.normalized(), angle)
		var torso: Transform3D = rig.get_bone_global_pose(spine)
		torso.origin = pelvis + turn * (torso.origin - pelvis)
		torso.basis = turn * torso.basis
		rig.set_bone_global_pose(spine, torso)
		if guard_weight > 0.0:
			for index: int in guard:
				var current: Quaternion = rig.get_bone_pose_rotation(index)
				rig.set_bone_pose_rotation(index, current.slerp(guard[index], 0.78 * guard_weight))
		_apply_motion(rig)
		if legs.has(-1) or (is_zero_approx(hop) and stance < 0.001):
			return
		# Open the stance and lead a hop with the travelling knee.
		for i: int in 2:
			var side: float = -1.0 if i == 0 else 1.0
			var thigh: int = legs[i * 3]
			var lead: float = maxf(side * hop, 0.0)
			var trail: float = maxf(-side * hop, 0.0)
			if absf(hop) > 0.001:
				for joint: int in [thigh, legs[i * 3 + 1]]:
					var current: Quaternion = rig.get_bone_pose_rotation(joint)
					var rest: Quaternion = rig.get_bone_rest(joint).basis.get_rotation_quaternion()
					rig.set_bone_pose_rotation(joint, current.slerp(rest, absf(hop)))
			var pose: Transform3D = rig.get_bone_global_pose(thigh)
			pose.basis = pose.basis.rotated(local.x.normalized(), 0.62 * lead + 0.12 * trail)
			var spread: float = 0.065 * stance * side + side * (0.42 * lead + 0.15 * trail)
			pose.basis = pose.basis.rotated(local.z.normalized(), spread)
			rig.set_bone_global_pose(thigh, pose)
			if absf(hop) > 0.001:
				var calf: int = legs[i * 3 + 1]
				var shin: Transform3D = rig.get_bone_global_pose(calf)
				shin.basis = shin.basis.rotated(local.x.normalized(), -0.91 * lead - 0.64 * trail)
				rig.set_bone_global_pose(calf, shin)


## Add a short crouch over the playing stride. Bend each knee twice as far
## as the hip so the foot stays beneath the body and the sole stays level.
class LandingBend extends SkeletonModifier3D:
	var body: Node3D
	var bones: Array[int] = []
	var amount: float = 0.0

	func _process_modification() -> void:
		if amount <= 0.001 or bones.has(-1):
			return
		var rig: Skeleton3D = get_skeleton()
		var axis: Vector3 = (rig.global_basis.inverse() * body.global_basis.x).normalized()
		for i: int in bones.size():
			var pose: Transform3D = rig.get_bone_global_pose(bones[i])
			var angle: float = amount * (0.50 if i % 3 != 1 else -1.0)
			pose.basis = pose.basis.rotated(axis, angle)
			rig.set_bone_global_pose(bones[i], pose)
