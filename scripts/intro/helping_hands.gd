extends Node3D
## The ordinary player detector handles all five jobs. Only a finished favour
## survives a reload. The accepted request stays in the journal until supper.

enum Job { NONE, FLAGS, GARLAND, TABLE, FLOUR, SHUTTERS }
enum Spot { WEST, EAST, SHOP, TABLE, TILE, BREAD, LATCH }

const Preparations = preload("res://scripts/intro/home_preparations.gd")
const PEOPLE: Array[StringName] = [&"", &"kit", &"fern", &"may", &"tess", &"mara"]
const DONE: Array[StringName] = [
	&"", &"home_help_kit", &"home_help_fern", &"home_help_may", &"home_help_tess", &"home_help_mara",
]
const HINTS: Array[String] = [
	"", "Tie the flags to both end posts by the jetty.",
	"Hang the garland under the shop awning.",
	"Carry the table to the chair by Ada.",
	"Draw an S in the flour at Tess's table.",
	"Hold the ring below the shutter.",
]
const NOTES: Array[String] = [
	"", "I'll tie the flags to the two end posts by the jetty. Tom needs the middle one.",
	"I'll hang Fern's garland above the shop counter, uphill from the garden.",
	"I'll carry the table to the chair beside Ada.",
	"I'll show Tess how to write an S in the flour by the shop.",
	"I'll hold the shutter at the ridge cottage until Mara drops the latch.",
]
const PROMPTS: Array[String] = [
	"Tie flags", "Tie flags", "Hang garland", "Lift table", "Set down by Ada",
	"Hold to draw an S", "Hold shutter",
]
const TABLE_RUN: Vector3 = Vector3(1.36, 0, -2.43)
const BELLS: Array[float] = [0.15, 0.85, 1.55, 2.65]
const RING: String = "res://assets/third_party/audio/ship/bell_ring.ogg"
const KNOCK: AudioStream = preload("res://assets/audio/combat/impactMetal_heavy_002.ogg")

var _job: int = Job.NONE
var _spots: Array[Interactable3D] = []
var _flags: int = 0
var _holding: Player3D
var _elapsed: float = 0.0
var _beat: int = 0
var _lifting: bool = false
var _start: Vector3
var _may_progress: float = 0.0
var _progress: float = 0.0
var _sound: AudioStreamPlayer3D = AudioStreamPlayer3D.new()

@onready var _props: Preparations = $"../HomePreparations"
@onready var _kit: Node3D = $"../HomePreparations/Kit"
@onready var _fern: Node3D = $"../HomePreparations/Fern"
@onready var _porch: Node3D = $"../HomePreparations/Porch"
@onready var _bakery: Node3D = $"../HomePreparations/Bakery"
@onready var _shutters: Node3D = $"../HomePreparations/Mara/Shutters"
@onready var _view: Marker3D = $"../HomePreparations/Bakery/FlourView"
@onready var _may: GroundWalker = get_node_or_null("../Neighbours/May/Walker") as GroundWalker


func _ready() -> void:
	_add_spot(_kit, Vector3(-2, 0.85, 0))
	_add_spot(_kit, Vector3(2, 0.85, 0))
	_add_spot(_fern, Vector3(0, 0.88, 1.62), 2.55)
	_add_spot(_porch, Vector3(0, 0.8, -0.35))
	_add_spot(_porch, TABLE_RUN + Vector3(0, 0.8, -0.35))
	_add_spot(_bakery, Vector3(0, 0.82, -0.14))
	_add_spot(_shutters, Vector3(0, -1.38, 0.67), 0.85)
	_shutters.add_child(_sound)
	Game.dialogue.flag_changed.connect(_changed)
	Game.dialogue.restored.connect(_restore)
	_restore()


func _add_spot(anchor: Node3D, offset: Vector3, width: float = 0.55) -> void:
	var spot: Interactable3D = Interactable3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(width * 2.0, 1.35, 0.8)
	shape.shape = box
	spot.position = offset
	spot.focus_height = 0.7
	var index: int = _spots.size()
	spot.describe_interact = func(_player: Player3D) -> String: return PROMPTS[index]
	spot.interacted.connect(_use.bind(index))
	spot.add_child(shape)
	anchor.add_child(spot)
	_spots.append(spot)


func _changed(flag: StringName, _value: int) -> void:
	if flag in [&"home_hands", &"home_reported", &"home_notice"] or flag in DONE:
		_restore()


func _restore() -> void:
	_release()
	_flags = 0
	if _may != null and _lifting:
		_may.walk_to_point(_porch.to_global(Vector3(0, 0, 1.15)))
	_lifting = false
	var state: DialogueState = Game.dialogue
	_job = state.value(&"home_hands")
	if _job != Job.NONE and (_job < 0 or _job >= DONE.size() or not state.is_set(&"home_notice")
			or state.is_set(&"home_reported") or state.is_set(DONE[_job])):
		state.clear(&"home_hands")
		return
	_refresh()


func _refresh() -> void:
	var state: DialogueState = Game.dialogue
	var ready_for_help: bool = state.is_set(&"home_notice") and not state.is_set(&"home_reported")
	for spot: Interactable3D in _spots:
		spot.enabled = false
	_props.bundle.visible = _job == Job.GARLAND
	var tied: bool = state.is_set(DONE[Job.FLAGS])
	_kit.visible = tied or _job == Job.FLAGS
	($"../HomePreparations/Kit/UnclesCoat" as Node3D).visible = tied
	($"../HomePreparations/Kit/WestFlags" as Node3D).visible = tied or (_flags & 1) != 0
	($"../HomePreparations/Kit/EastFlags" as Node3D).visible = tied or (_flags & 2) != 0
	_spots[Spot.WEST].enabled = _job == Job.FLAGS and (_flags & 1) == 0
	_spots[Spot.EAST].enabled = _job == Job.FLAGS and (_flags & 2) == 0
	_spots[Spot.SHOP].enabled = _job == Job.GARLAND
	var moved: bool = state.is_set(DONE[Job.TABLE])
	_props.place_table(TABLE_RUN if moved else Vector3.ZERO, TABLE_RUN, _lifting)
	_spots[Spot.TABLE].enabled = _job == Job.TABLE and not _lifting
	_spots[Spot.TILE].enabled = false
	_spots[Spot.BREAD].enabled = _job == Job.FLOUR
	_props.draw_letters(2.0 if state.is_set(DONE[Job.FLOUR]) else 0.0)
	var latched: bool = state.is_set(DONE[Job.SHUTTERS])
	($"../HomePreparations/Mara" as Node3D).visible = latched or ready_for_help
	($"../HomePreparations/Mara/Shutters/Latch" as Node3D).visible = latched
	_spots[Spot.LATCH].enabled = _job == Job.SHUTTERS
	set_physics_process(_job != Job.NONE)


func _use(player: Player3D, index: int) -> void:
	if not _spots[index].enabled or not player.controls_enabled or _holding != null:
		return
	match index:
		Spot.WEST, Spot.EAST:
			_flags |= 1 << index
			if _flags != 3:
				_refresh()
				return
		Spot.TABLE:
			_lifting = true
			_start = player.global_position
			_progress = 0.0
			_refresh()
			_props.place_table(Vector3.UP * 0.16, TABLE_RUN, true)
			_may_progress = 0.0
			return
		Spot.TILE:
			if _progress < 0.8:
				return
			_lifting = false
		Spot.BREAD, Spot.LATCH:
			_holding = player
			if index == Spot.BREAD and player.camera_rig.held_shot() == null:
				player.camera_rig.hold_shot(_view, false, true)
			return
	_finish(player)


func _physics_process(delta: float) -> void:
	var player: Player3D = get_tree().get_first_node_in_group(Player3D.GROUP) as Player3D
	if player == null:
		return
	if _job == Job.GARLAND:
		_props.bundle.visible = player.visible and player.controls_enabled
		_props.carry(player)
	if _lifting:
		var movement: Vector3 = player.global_position - _start
		_progress = clampf(movement.dot(TABLE_RUN) / TABLE_RUN.length_squared(), 0.0, 1.0)
		var offset: Vector3 = TABLE_RUN * _progress
		if movement.distance_to(offset) > 1.55:
			_restore()
			return
		if _may != null and absf(_progress - _may_progress) >= 0.08:
			_may_progress = _progress
			_may.walk_to_point(_porch.to_global(offset + Vector3(0, 0, 0.82)),
					Vector3.FORWARD)
		_props.place_table(offset + Vector3.UP * 0.16, TABLE_RUN, true)
		_spots[Spot.TILE].enabled = _progress >= 0.8
	if _holding == null:
		return
	var spot: Interactable3D = _spots[Spot.BREAD if _job == Job.FLOUR else Spot.LATCH]
	var hand: Vector3 = player.global_position + Vector3.UP * 0.85
	if not player.controls_enabled or hand.distance_to(spot.global_position) > 2.25:
		_release()
		return
	var duration: float = 1.1 if _job == Job.FLOUR else 2.1
	if _elapsed < duration and not Input.is_action_pressed(&"interact"):
		_release()
		return
	_elapsed += delta
	if _job == Job.FLOUR:
		_props.draw_letters(clampf(_elapsed / duration, 0.0, 2.0))
		if _elapsed >= duration * 2.0 + 0.3:
			_finish(player)
	else:
		while _beat < BELLS.size() and _elapsed >= BELLS[_beat]:
			_strike(_beat == 3)
			_beat += 1
		if _elapsed >= 3.3:
			_finish(player)


func _strike(last: bool) -> void:
	_sound.stream = KNOCK
	if not last and ResourceLoader.exists(RING):
		_sound.stream = load(RING) as AudioStream
	_sound.pitch_scale = 0.65 if last else 1.0
	_sound.volume_db = -8.0 if last else -16.0
	_sound.play()
	for pad: int in Input.get_connected_joypads():
		Input.start_joy_vibration(pad, 0.35 if last else 0.13, 0.0, 0.12)
	var shake: Tween = _shutters.create_tween()
	shake.tween_property(_shutters, "rotation:x", 0.065 if last else 0.025, 0.05)
	shake.tween_property(_shutters, "rotation:x", 0.0, 0.12)


func _release() -> void:
	if is_instance_valid(_holding) and _job == Job.FLOUR:
		_props.draw_letters(0.0)
		if _holding.camera_rig.held_shot() == _view:
			_holding.camera_rig.release_shot()
	_holding = null
	_beat = 0
	_elapsed = 0.0
	_sound.stop()


func _finish(player: Player3D) -> void:
	var state: DialogueState = Game.dialogue
	var job: int = _job
	state.clear(&"home_hands")
	if state.is_set(DONE[job]) or state.is_set(&"home_reported"):
		return
	state.set_flag(DONE[job])
	if state.is_set(&"home_helped"):
		state.set_flag(&"home_welcome")
	state.set_flag(&"home_helped")
	var talk: Conversation = Conversation.find(self)
	if talk != null:
		talk.begin(PEOPLE[job], player, null, &"finished")
