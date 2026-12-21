extends Speaker
## A moving anchor for the island's ordinary remark bubbles. In a cutaway the
## actor can be behind the lens, so keep the tail just inside the shot.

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
		if line.moment != moment or line.speakers.is_empty():
			continue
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
		return
	push_warning("Missing night remark %s" % moment)


func _frame() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var tip: Vector2 = screen * Vector2(0.15 if who == DialogueStep.HERO else 0.54, 0.78)
	if is_instance_valid(_actor):
		var height: float = 0.45 if who == &"lantern" else 1.76
		var head: Vector3 = _actor.global_position + Vector3.UP * height
		if not camera.is_position_behind(head):
			tip = camera.unproject_position(head)
			if tip.y < screen.y * 0.25:
				tip.x += (-0.34 if tip.x > screen.x * 0.55 else 0.12) * screen.x
	# Keep the same reading size through close-ups and long shots. The panel
	# extends up and to the right of its tail.
	tip = tip.clamp(screen * Vector2(0.08, 0.24), screen * Vector2(0.54, 0.85))
	var depth: float = clampf(3.1 / tan(deg_to_rad(camera.fov * 0.5)), 3.0, 6.0)
	global_position = camera.project_position(tip, depth)


# The director already holds the player. Leave control with the shot when
# the dialogue box closes, including between two cuts in the same exchange.
static func talk(conversation: Conversation, section: StringName) -> void:
	if conversation.begin(&"night_story", null, null, section):
		await conversation.ended
		await conversation.get_tree().process_frame
