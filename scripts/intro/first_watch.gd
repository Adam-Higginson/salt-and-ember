extends Node
## The new prologue's companion and the two responses to the player's song.
## Restoring flags places the companion without replaying either discovery.

@onready var _walk: HomeWalk = get_node_or_null("../../Walk") as HomeWalk
@onready var _box: MusicBox = $"../MusicBox"
@onready var _twin: Crewmate = $"../Twin"


func _ready() -> void:
	if _walk == null or _walk.player == null:
		return
	_walk.came_ashore.connect(_restore)
	_box.home_tune_played.connect(_sing_along)
	Game.dialogue.restored.connect(_restore)
	Game.dialogue.flag_changed.connect(_on_flag_changed)


func _unhandled_input(event: InputEvent) -> void:
	var keyboard: bool = event is InputEventKey and (event as InputEventKey).keycode == KEY_M
	var stick: bool = event is InputEventJoypadButton and (
			event as InputEventJoypadButton).button_index == JOY_BUTTON_RIGHT_STICK
	if not (keyboard or stick) or not event.is_pressed() or event.is_echo():
		return
	if _walk == null or _walk.phase != HomeWalk.Phase.ASHORE or _walk.player == null:
		return
	if _walk.player.can_dodge() and not _walk.is_holding() and _box.open_free_play():
		get_viewport().set_input_as_handled()


func _restore() -> void:
	if _walk.phase != HomeWalk.Phase.ASHORE or not Game.dialogue.is_set(&"home_first_watch"):
		return
	var spirit: LanternSpirit = _walk.player.get_node(^"LanternSpirit") as LanternSpirit
	spirit.visible = Game.dialogue.is_set(&"home_lantern_awake")
	if spirit.visible:
		spirit.snap_to_player()


func _on_flag_changed(flag: StringName, value: int) -> void:
	if value == 0 or _walk.phase != HomeWalk.Phase.ASHORE or not _box.is_node_ready():
		return
	if flag == &"home_lantern_awake" and Game.dialogue.is_set(&"home_box_open"):
		_wake()
	elif flag == &"home_bell_song" and Game.dialogue.is_set(&"home_bell_song_started"):
		_reply()


func _sing_along() -> void:
	var spirit: LanternSpirit = _walk.player.get_node(^"LanternSpirit") as LanternSpirit
	if spirit.visible:
		spirit.excite()
		spirit.hum()


func _wake() -> void:
	var spirit: LanternSpirit = _walk.player.get_node(^"LanternSpirit") as LanternSpirit
	var lid: Marker3D = Marker3D.new()
	_twin.add_child(lid)
	lid.position = Vector3(0.0, 1.0, -0.45)
	spirit.hold_at(lid, true)
	spirit.visible = true
	spirit.excite()
	spirit.hum()
	# First he overshoots the lid. The player catches him in front of their chest.
	var player: Player3D = _walk.player
	var hands: Vector3 = LanternSpirit.follow_spot(player.global_position,
			player.facing, Vector3(0.13, 1.04, -0.52))
	var crest: Vector3 = lid.global_position.lerp(hands, 0.5) + Vector3.UP * 1.0
	var rise: Tween = create_tween()
	rise.tween_property(lid, ^"global_position", crest, 0.54).set_trans(Tween.TRANS_QUAD) \
			.set_ease(Tween.EASE_OUT)
	rise.tween_property(lid, ^"global_position", hands, 0.43).set_trans(Tween.TRANS_QUAD) \
			.set_ease(Tween.EASE_IN)
	rise.tween_interval(0.65)
	rise.tween_callback(_finish_catch.bind(spirit, lid))
	if _walk.conversation != null:
		_walk.conversation.play(&"first_light", _walk.player)


func _finish_catch(spirit: LanternSpirit, lid: Marker3D) -> void:
	# An early skip may already have given him a new target.
	if spirit.held == lid:
		spirit.let_go()
	lid.queue_free()


func _reply() -> void:
	var echo: ChainHum = ChainHum.new()
	echo.pitch_hz = 110.0
	_walk.player.add_child(echo)
	echo.position = Vector3.DOWN
	var beat: Tween = create_tween()
	beat.tween_interval(0.65)
	beat.tween_callback(echo.start_humming)
	beat.tween_interval(1.6)
	beat.tween_callback(echo.stop_humming)
	beat.tween_callback(echo.queue_free)
	if _walk.conversation != null:
		_walk.conversation.play(&"under_the_bells", _walk.player)
