extends Speaker
## A moving anchor for the island's ordinary remark bubbles. In a cutaway the
## actor can be behind the lens, so keep the tail just inside the shot.

## Someone's head this far over the camera is on the floor above, in metres.
const UPSTAIRS: float = 1.5

var _playback: RemarkPlayback = RemarkPlayback.new()
var _actor: Node3D


func _ready() -> void:
	super()
	remove_from_group(Speaker.GROUP)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	process_priority = SpeechBubble3D.PROCESS_PRIORITY - 1
	pause_seconds = 0.0
	seconds_per_letter = 0.0
	bubble.fade_seconds = 0.14


func _exit_tree() -> void:
	_playback.stop()


func _process(delta: float) -> void:
	super(delta)
	if is_busy():
		_frame()


## The camera can cut outside while the two speakers are still indoors.
func is_seen() -> bool:
	return true


func cue(moment: StringName, seconds: float) -> void:
	_playback.stop()
	for line: Remark in DialogueLibrary.remarks(&"home_night"):
		if line.moment == moment and not line.speakers.is_empty():
			await _speak(line, seconds)
			return
	push_warning("Missing night remark %s" % moment)


func _speak(line: Remark, seconds: float) -> void:
	_playback.stop()
	who = line.speakers[0]
	var player: Node3D = get_tree().get_first_node_in_group(Player3D.GROUP) as Node3D
	_actor = player
	if who == &"lantern" and player != null:
		_actor = player.get_node_or_null(^"LanternSpirit") as Node3D
	elif who != DialogueStep.HERO:
		_actor = QuestGuide.find_target(get_tree(), who)
	_frame()
	base_seconds = maxf(0.1, seconds - 2.0 * bubble.fade_seconds)
	var cast: Dictionary[StringName, Speaker] = {who: self}
	if _playback.start(line, cast, Game.dialogue) and _playback.is_playing():
		await _playback.finished
		# Let Speaker finish clearing the old line before the next shot
		# starts another remark on the same speaker.
		if is_inside_tree():
			await get_tree().process_frame


func _frame() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var tip: Vector2 = _tip(camera)
	# Keep the same reading size through close-ups and long shots.
	var depth: float = clampf(3.1 / tan(deg_to_rad(camera.fov * 0.5)), 3.0, 6.0)
	var screen: Vector2 = get_viewport().get_visible_rect().size
	global_position = camera.project_position(tip * screen, depth)
	# The bubble hangs to the right of its tail. Bring the middle of it over them.
	var unit: float = SpeechBubble3D.PIXEL_SIZE \
			* SpeechBubble3D.scale_at(camera.global_position.distance_to(global_position))
	var wide: float = bubble.face().size.x
	var along: float = wide * 0.5 - SpeechBubble.TAIL_X
	# And keep both its ends in the picture, clear of the hearts and the book.
	# [half] is half the width of the picture, out there.
	var half: float = depth * tan(deg_to_rad(camera.fov * 0.5)) * screen.x / screen.y
	var middle: float = (tip.x * 2.0 - 1.0) * half
	var room: float = maxf(0.0, half * 0.86 - wide * 0.5 * unit)
	global_position += camera.global_basis.x \
			* (clampf(middle, -room, room) - middle - along * unit)


# Where in the picture the tail of the bubble goes.
func _tip(camera: Camera3D) -> Vector2:
	if is_instance_valid(_actor) and _actor.is_visible_in_tree():
		var height: float = 0.45 if who == &"lantern" else 1.76
		return place(camera, _actor.global_position + Vector3.UP * height)
	# Somebody who isn't in the picture at all is close by, out of sight.
	return Vector2(0.5, 0.8)


## Where in the picture words from [param head] belong, from 0 to 1 each way:
## over them, or at the edge nearest to them when they are out of it. From the
## floor above, they come down from the top.
static func place(camera: Camera3D, head: Vector3) -> Vector2:
	var there: Vector3 = camera.global_transform.affine_inverse() * head
	var screen: Vector2 = camera.get_viewport().get_visible_rect().size
	var tip: Vector2 = Vector2(0.5, 0.8)
	if there.z < -0.1:
		tip = camera.unproject_position(head) / screen
	elif absf(there.x) > 0.3:
		tip.x = 1.0 if there.x > 0.0 else 0.0
	if head.y - camera.global_position.y > UPSTAIRS:
		tip.y = 0.0
	return tip.clamp(Vector2(0.06, 0.12), Vector2(0.94, 0.85))


# The director already holds the player. Leave control with the shot when
# the dialogue box closes, including between two cuts in the same exchange.
static func talk(conversation: Conversation, section: StringName) -> void:
	if conversation.begin(&"night_story", null, null, section):
		await conversation.ended
		await conversation.get_tree().process_frame
