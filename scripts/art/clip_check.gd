class_name ClipCheck
extends RefCounted
## What a body clip does on a character's skeleton, in numbers, and what those numbers mean
## (the animation artist, #426). [method measure] plays the clip on a skeleton and reads the
## bones; [method judge] turns that into the checks `tools/character/clip.py` keeps in a
## candidate's checks.json. Both are plain functions, so tests can feed them a made-up rig.

## How many steps the clip is sampled in.
const STEPS: int = 24
## A foot counts as planted when it is this close (metres) to its lowest height in the clip.
const PLANTED: float = 0.03
## Below this, in metres, nothing in the clip moves: it was not retargeted.
const MOVES_LEAST: float = 0.02
## A looping clip whose last pose is further than this (metres) from its first will visibly jump.
const LOOP_JUMP: float = 0.05
## Planted feet that travel further than this (metres) in a standing clip look like skating.
const SLIDE: float = 0.05
const HIPS: PackedStringArray = ["Hips", "pelvis"]
const FEET: Array[PackedStringArray] = [["LeftFoot", "foot_l"], ["RightFoot", "foot_r"]]
const HANDS: Array[PackedStringArray] = [["LeftHand", "hand_l"], ["RightHand", "hand_r"]]
const HEAD: PackedStringArray = ["Head"]
## A clip whose bones reach fewer of the skeleton's bones than this plays nearly nothing.
const BONES_LEAST: int = 10


## The clip [param anim_name] (its library name, "moves/Clip") of [param player] played on
## [param skeleton], as numbers in metres: {found, length, bone_tracks, travel (the most any
## of hips, hands, feet and head moves), loop_gap (the most any of them is off between the
## first pose and the last), slide (the most a planted foot travels along the floor)}.
## Leaves the player paused: play something else afterwards.
static func measure(skeleton: Skeleton3D, player: AnimationPlayer, anim_name: StringName,
		steps: int = STEPS) -> Dictionary:
	if skeleton == null or player == null or not player.has_animation(anim_name):
		return {"found": false}
	var clip: Animation = player.get_animation(anim_name)
	var tracked: Array[int] = []
	for names: PackedStringArray in [HIPS, FEET[0], FEET[1], HANDS[0], HANDS[1], HEAD]:
		tracked.append(_find(skeleton, names))
	var bone_tracks: int = 0
	for track: int in clip.get_track_count():
		var bone: String = String(clip.track_get_path(track).get_concatenated_subnames())
		if skeleton.find_bone(bone) >= 0:
			bone_tracks += 1
	# The last pose is read as the end of the clip, not the start of its next round.
	var looped: Animation.LoopMode = clip.loop_mode
	clip.loop_mode = Animation.LOOP_NONE
	var where: Array[PackedVector3Array] = []
	for bone: int in tracked:
		where.append(PackedVector3Array())
	player.play(anim_name, 0.0)
	for step: int in steps + 1:
		player.seek(clip.length * float(step) / float(steps), true)
		for at: int in tracked.size():
			var point: Vector3 = Vector3.ZERO
			if tracked[at] >= 0:
				point = skeleton.global_transform * skeleton.get_bone_global_pose(tracked[at]).origin
			where[at].append(point)
	player.pause()
	clip.loop_mode = looped
	var travel: float = 0.0
	var gap: float = 0.0
	for at: int in tracked.size():
		if tracked[at] < 0:
			continue
		travel = maxf(travel, _extent(where[at]))
		gap = maxf(gap, where[at][0].distance_to(where[at][steps]))
	var slide: float = 0.0
	for foot: int in [1, 2]:
		if tracked[foot] >= 0:
			slide = maxf(slide, _planted_travel(where[foot]))
	return {"found": true, "length": clip.length, "bone_tracks": bone_tracks,
			"travel": travel, "loop_gap": gap, "slide": slide}


## The checks for a [method measure]: an array of {level ("ok", "warn" or "fail"), what, fix}.
## [param loops] is whether the clip is meant to go round, [param travels] whether it carries
## the character somewhere (a walk), which feet may then slide along the floor.
static func judge(found: Dictionary, loops: bool, travels: bool = false) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not found.get("found", false):
		_add(out, "fail", "The clip does not play on this skeleton",
				"Its tracks do not reach this character. Retarget the file "
				+ "(tools/meshy/retarget_import.py, the right KIND) and import again.")
		return out
	var bones: int = found.get("bone_tracks", 0)
	_add(out, "ok" if bones >= BONES_LEAST else "fail",
			"%d of its tracks drive this skeleton's bones" % bones,
			"Too few: it was not retargeted, or it is for another skeleton.")
	var travel: float = found.get("travel", 0.0)
	_add(out, "ok" if travel >= MOVES_LEAST else "fail",
			"It moves the body (%.0f cm at the most)" % (travel * 100.0),
			"Nothing moves: a fresh Meshy file plays but moves nothing until it is retargeted.")
	var length: float = found.get("length", 0.0)
	_add(out, "ok" if length >= 0.4 and length <= 30.0 else "warn",
			"It is %.2f s long" % length,
			"Very short or very long: check the source is the whole take.")
	var gap: float = found.get("loop_gap", 0.0)
	if loops:
		_add(out, "ok" if gap <= LOOP_JUMP else "warn",
				"First and last pose are %.0f cm apart (it loops)" % (gap * 100.0),
				"It will jump where it goes round: trim the take to a matching pose or play it once.")
	else:
		_add(out, "ok", "It plays once (first and last pose %.0f cm apart)" % (gap * 100.0), "")
	var slide: float = found.get("slide", 0.0)
	if travels:
		_add(out, "ok", "Feet may move along the floor (it travels); they slide %.0f cm" % (slide * 100.0), "")
	else:
		_add(out, "ok" if slide <= SLIDE else "warn",
				"Planted feet slide %.0f cm" % (slide * 100.0),
				"The feet skate on the floor: look at the sheet; fix in Blender or pick another take.")
	return out


## The names of the clips in an animation file (a GLB), without RESET.
static func file_animations(path: String) -> PackedStringArray:
	var names: PackedStringArray = PackedStringArray()
	if not ResourceLoader.exists(path):
		return names
	var scene: PackedScene = load(path) as PackedScene
	if scene == null:
		return names
	var source: Node = scene.instantiate()
	for found: Node in source.find_children("*", "AnimationPlayer", true, false):
		for each: StringName in (found as AnimationPlayer).get_animation_list():
			if each != &"RESET":
				names.append(String(each))
	source.free()
	return names


static func _add(into: Array[Dictionary], level: String, what: String, fix: String) -> void:
	into.append({"level": level, "what": what, "fix": fix if level != "ok" else ""})


static func _find(skeleton: Skeleton3D, names: PackedStringArray) -> int:
	for each: String in names:
		var at: int = skeleton.find_bone(each)
		if at >= 0:
			return at
	return -1


# The diagonal of the box the points lie in.
static func _extent(points: PackedVector3Array) -> float:
	var low: Vector3 = points[0]
	var high: Vector3 = points[0]
	for point: Vector3 in points:
		low = low.min(point)
		high = high.max(point)
	return low.distance_to(high)


# How far a foot travels along the floor while it is down (within PLANTED of its lowest).
static func _planted_travel(points: PackedVector3Array) -> float:
	var lowest: float = points[0].y
	for point: Vector3 in points:
		lowest = minf(lowest, point.y)
	var total: float = 0.0
	for at: int in range(1, points.size()):
		if points[at].y - lowest <= PLANTED and points[at - 1].y - lowest <= PLANTED:
			total += Vector2(points[at].x - points[at - 1].x, points[at].z - points[at - 1].z).length()
	return total
