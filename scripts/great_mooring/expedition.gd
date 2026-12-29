extends Node3D
## Standalone room-by-room trial. Keep the campaign and its save slots untouched.

const Room = preload("res://scripts/great_mooring/room.gd")
const Mill = preload("res://scripts/great_mooring/mill_visit.gd")
const Companion = preload("res://scripts/night/clem_follows.gd")
const CHECKPOINT: String = "user://mooring_trial_v1.cfg"
const PATHS: Array[String] = [
	"", "01_waterfall", "", "03_sluices", "04_balance", "05_bridge",
	"06_plunge_pool", "07_lost_gallery", "08_workshop", "09_great_wheel",
	"10_flooded_vault", "11_sunless_lake", "12_guardians_nest", "13_chain_chamber"
]
const TITLES: Array[String] = [
	"", "Behind the waterfall", "Mill Hall", "The sluice gates", "The counterweights",
	"The crossing", "The plunge pool", "The lost gallery", "The keeper’s workshop",
	"The great wheel", "The flooded vault", "The sunless lake", "The guardian’s nest",
	"The chain chamber"
]

## Turn off to start from the waterfall and replace the trial checkpoint.
@export var resume_trial: bool = true
## Jump to a room for testing. Leaves the player's checkpoint alone.
@export_range(0, 13) var preview_room: int = 0
var current: Room
var flags: Dictionary[String, bool] = {}
var checkpoint_path: String = CHECKPOINT
var _notice: Label
var _action: Label
var _title: Label
var _remaining: float
var _title_time: float
var _pending: int = -1
var _finished: bool = false


@onready var _player: Player3D = $Player
@onready var _clem: Crewmate = $Clem
@onready var _companion: Companion = $Companion


func _ready() -> void:
	var hud: CanvasLayer = CanvasLayer.new()
	add_child(hud)
	_title = _caption(hud, 12, 17)
	_notice = _caption(hud, 174, 12)
	_action = _caption(hud, 220, 14)
	_player.camera_rig.look_up = 35.0
	# Keep the spirit off the central sightline to distant clawshot rings.
	_player.get_node(^"LanternSpirit").set(&"follow_offset", Vector3(0.66, 1.43, 0.08))
	(_player.get_node(^"LanternSpirit/Body") as Node3D).scale = Vector3.ONE * 0.91
	_companion.setup(_player, _clem)
	_ground_shadow(_player)
	_ground_shadow(_clem)
	var first: int = 1
	var prior: int = 0
	if preview_room > 0:
		first = preview_room
		checkpoint_path = ""
		if first >= 5:
			flags.assign({"sluices": true, "balance": true})
		if first >= 6:
			flags["separated"] = true
		if first >= 9:
			flags["clawshot"] = true
	elif resume_trial:
		var save: ConfigFile = ConfigFile.new()
		if not checkpoint_path.is_empty() and save.load(checkpoint_path) == OK:
			first = save.get_value("trial", "room", 1)
			first = clampi(first, 1, 13)
			prior = save.get_value("trial", "previous", 0)
			for key: String in save.get_value("trial", "solved", []):
				flags[key] = true
			if first == 5 and flags.has("separated"):
				first = 6
	_enter(first, prior)


func _physics_process(delta: float) -> void:
	if _pending >= 0 or not current or _finished:
		return
	_remaining -= delta
	_title_time -= delta
	_notice.visible = _remaining > 0
	_title.modulate.a = clampf(_title_time, 0, 1)
	current.advance(delta)
	if current.follow:
		_companion.step(delta, false)
	_action.visible = not current.prompt.is_empty()
	if _action.visible:
		_action.text = "%s   %s" % [InputGlyphs.name_of(&"interact"), current.prompt]
	if _player.global_position.y < -14 or Input.is_action_just_pressed(&"quick_load"):
		_request(current.room_id)


func _request(id: int) -> void:
	if _pending >= 0:
		return
	_pending = id
	_change.call_deferred()


func _change() -> void:
	var id: int = _pending
	_pending = -1
	if id == 0:
		_finished = true
		_action.hide()
		_title.modulate.a = 1
		_title.text = "The Great Mooring"
		_notice.show()
		_notice.text = "The mill is running again.  ·  End of the greybox"
		if not checkpoint_path.is_empty() and FileAccess.file_exists(checkpoint_path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(checkpoint_path))
		return
	_enter(id, current.previous if id == current.room_id else current.room_id)


func _enter(id: int, prior: int) -> void:
	if current:
		_companion.halt()
		current.free()
	_player.controls_enabled = true
	_player.show()
	_player.reset_motion()
	(_player.camera_rig.get_node("Camera3D") as Camera3D).make_current()
	if id == 2:
		current = Mill.new()
	else:
		var path: String = "res://scenes/prototype/great_mooring/rooms/%s.tscn" % PATHS[id]
		var scene: PackedScene = load(path) as PackedScene
		current = scene.instantiate() as Room
	current.room_id = id
	current.previous = prior
	current.player = _player
	current.clem = _clem
	current.flags = flags
	var apart: bool = flags.has("separated") and not flags.has("restored")
	var together: bool = id == 13 or (id <= 5 and not apart)
	current.follow = together
	current.travelled.connect(_request)
	current.message_sent.connect(_say)
	current.recorded.connect(_save)
	# Keep the counterweight instructions off the plate studs and controls.
	_notice.position.y = 35.0 if id == 4 else 174.0
	_title.text = TITLES[id]
	_title_time = 3.3
	_remaining = 0
	_action.hide()
	_notice.hide()
	add_child(current)
	_player.global_position = current.spawn
	_player.face_towards(current.look)
	_player.camera_rig.look_along(current.look - current.spawn)
	_player.reset_physics_interpolation()
	if together:
		_companion.join()
		_clem.global_position = current.spawn + Vector3.LEFT
		_clem.face_towards(current.look)
		_clem.reset_physics_interpolation()
	else:
		_clem.set_present(false)
	current.arrived()
	_save()


func _save() -> void:
	if checkpoint_path.is_empty():
		return
	var save: ConfigFile = ConfigFile.new()
	save.set_value("trial", "room", current.room_id)
	save.set_value("trial", "previous", current.previous)
	save.set_value("trial", "solved", flags.keys())
	if save.save(checkpoint_path) != OK:
		_say("Could not save the room checkpoint.", 5)


func _say(message: String, seconds: float) -> void:
	_notice.text = message
	_remaining = seconds
	_notice.show()


func _caption(hud: CanvasLayer, y: float, size: int) -> Label:
	var label: Label = Label.new()
	hud.add_child(label)
	HearthUI.caption(label)
	label.add_theme_font_size_override(&"font_size", size)
	label.add_theme_constant_override(&"outline_size", 4)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	label.offset_left = -222
	label.offset_right = 222
	label.offset_top = y
	label.offset_bottom = y + 40
	return label


## A shallow projection follows the boots across moving decks and fades on jumps.
func _ground_shadow(person: Node3D) -> void:
	var falloff: Gradient = Gradient.new()
	falloff.colors = PackedColorArray([Color(0.055, 0.033, 0.06, 0.84),
			Color(0.06, 0.05, 0.11, 0.42), Color(0.08, 0.06, 0.12, 0)])
	falloff.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	var pool: GradientTexture2D = GradientTexture2D.new()
	pool.gradient = falloff
	pool.fill = GradientTexture2D.FILL_RADIAL
	pool.fill_from = Vector2(0.5, 0.5)
	pool.fill_to = Vector2(1, 0.5)
	var shadow: Decal = Decal.new()
	shadow.texture_albedo = pool
	shadow.size = Vector3(1.1, 0.52, 1.35)
	shadow.position = Vector3(0, -0.09, 0.09)
	person.add_child(shadow)
