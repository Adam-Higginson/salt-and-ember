class_name ChopFeel
extends Node3D
## How a cut at the chopping board feels (#152), the way the duel's blows do
## (#107): you swing the knife down, and how well the cut was timed on the
## chop meter shows in everything that follows.
##
## - [b]Perfect[/b]: a short freeze (hitstop), a bright slice and knock with a
##   glassy chime, a spray of juice and a burst of gold glints, and
##   a handwritten "Perfect" rises above the board.
## - [b]Good[/b]: a shorter freeze, the slice and knock, the juice.
## - [b]Ragged[/b]: no freeze, a dull low knock and no slice, a little juice.
##
## A child of a [Counter3D], placed on its top; it listens for the counter's
## [signal Counter3D.chopped]. The knife and the freeze belong to whoever cut
## (their [Duellist] and [HitStop]).

const Bell = preload("res://scripts/combat/lantern_bell.gd")
const PITCHES: Array[float] = [1.0, 1.12246, 1.49831] # D, E, A as in the duel.

const PERFECT_COLOUR: Color = Color("ffda70")
const HANDWRITING: Font = preload("res://assets/fonts/Kalam-Regular.ttf")

## Cuts through fish, picked between so no two sound alike in a row, and the
## fillet coming away. Recordings (assets/third_party/): without them the
## knock and [member slice_sound] are all there is.
const FISH_SLICES: Array[String] = [
	"res://assets/third_party/elevenlabs/kitchen/fish_slice_1.ogg",
	"res://assets/third_party/elevenlabs/kitchen/fish_slice_2.ogg",
	"res://assets/third_party/elevenlabs/kitchen/fish_slice_3.ogg",
]
const FILLET_LIFT: String = "res://assets/third_party/elevenlabs/kitchen/fillet_lift.ogg"

## The knife going through, the knock of it on the board, and the chime of a
## perfect cut.
@export var slice_sound: AudioStream
@export var knock_sound: AudioStream
@export var chime_sound: AudioStream
## How many physics ticks a perfect cut and a good cut freeze the game for.
@export var perfect_ticks: int = 7
@export var good_ticks: int = 4
## How long the swing takes, in seconds: the knife hand lifts, comes down
## onto the food (see [method CharacterModel.pose_chop]) and goes back.
@export var chop_seconds: float = 0.36

var _note: AudioStreamPlayer3D
var _accent: int = 0
var _pending: int = 0
var _through: float = 1.0
var _slice: AudioStreamPlayer3D
var _knock: AudioStreamPlayer3D
var _chime: AudioStreamPlayer3D
var _fish: AudioStreamPlayer3D
var _lift: AudioStreamPlayer3D
var _last_slice: int = -1
var _juice: CPUParticles3D
var _glints: CPUParticles3D

@onready var _counter: Counter3D = get_parent() as Counter3D


func _ready() -> void:
	_note = _sound_player("Accent", Bell.note(&"Note"))
	_note.volume_db = -6.0
	_slice = _sound_player("Slice", slice_sound)
	_knock = _sound_player("Knock", knock_sound)
	_chime = _sound_player("Chime", chime_sound)
	_fish = _sound_player("FishSlice", null)
	_lift = _sound_player("FilletLift", _recording(FILLET_LIFT))
	_juice = _burst("Juice", 16, 1.8, Vector2(0.025, 0.025))
	_juice.gravity = Vector3(0, -9.0, 0)
	_glints = _burst("Glints", 14, 1.2, Vector2(0.04, 0.04))
	_glints.gravity = Vector3.ZERO
	var glint_material: ShaderMaterial = ShaderMaterial.new()
	glint_material.shader = preload("res://shaders/sparkle.gdshader")
	(_glints.mesh as QuadMesh).material = glint_material
	if _counter != null:
		_counter.chopped.connect(_on_chopped)
		_counter.chopping_stopped.connect(_reset)
		_counter.item_shown.connect(_show_stage)


func _reset() -> void:
	_pending = 0
	_through = 1.0
	_accent = 0


func _process(delta: float) -> void:
	var player: Player3D = _counter.chopper() if _counter != null else null
	if player == null:
		return
	if _through >= 1.0 and _pending != 0:
		_through = 0.0
		var duellist: Duellist = player.get_node_or_null("Duellist") as Duellist
		if duellist != null:
			duellist.show_knife(chop_seconds + 0.15)
	var previous: float = _through
	_through = minf(1.0, _through + delta / maxf(chop_seconds, 0.001))
	var contact: bool = previous < CharacterModel.CHOP_CONTACT \
			and _through >= CharacterModel.CHOP_CONTACT
	if contact:
		_through = CharacterModel.CHOP_CONTACT
	var model: CharacterModel = player.get_node_or_null("Model/Character") as CharacterModel
	if model != null:
		var food: ItemInstance = _food()
		model.pose_chop(self, _through, delta,
				food != null
				and not (food.item.cut_stages.is_empty() and food.item.laid_out_path.is_empty()))
	if contact:
		_counter.show_cut()
		_show_stage()
		_land(player, _pending)
		_pending = 0


func _on_chopped(grade: int) -> void:
	if _counter.is_chopping():
		# Taps before the blade lands share one visible impact. During recovery
		# remember the next cut without stacking swings or freezes.
		_pending = grade
	else:
		_land(_counter.last_chopper(), grade)


# The knife meets the board: a good or perfect cut freezes the game a
# moment, and how it went is heard, seen and said.
func _land(player: Player3D, grade: int) -> void:
	var perfect: bool = grade == ChopMeter.Grade.PERFECT
	var ragged: bool = grade == ChopMeter.Grade.RAGGED
	var ticks: int = perfect_ticks if perfect else (0 if ragged else good_ticks)
	var stop: HitStop = player.get_node_or_null("HitStop") as HitStop \
			if is_instance_valid(player) else null
	if stop != null and ticks > 0:
		stop.freeze(ticks)
	if ragged:
		_accent = 0
	else:
		_play(_note, PITCHES[_accent])
		_accent = (_accent + 1) % PITCHES.size()
		_play(_slice, 1.12 if perfect else 1.0)
	_play_fish(ragged)
	_play(_knock, 0.72 if ragged else (1.15 if perfect else 1.0))
	if perfect:
		_play(_chime, 1.3)
		_glints.restart()
	_spray(ragged)
	if perfect:
		var world: Node = _counter.get_parent() if _counter != null else self
		var at: Vector3 = to_global(Vector3(-0.20, 0.32, 0.0))
		var label: FloatingWords = FloatingWords.spawn_words(world, at, "Perfect", PERFECT_COLOUR)
		label.font = HANDWRITING
		label.font_size = 37
		label.outline_size = 7
		label.eases_close = true
		label.outline_modulate = Color(0.18, 0.085, 0.035)
		label.rise = 0.10
		label.steady()


# A slice through fish, never the same one twice running, and the fillet coming
# away with the last cut.
func _play_fish(ragged: bool) -> void:
	var food: ItemInstance = _food()
	if food == null or not food.item.food_kinds.has(Item.FoodKind.FISH):
		return
	if _counter.cut_progress() == Vector2i.ZERO:
		_play(_lift, 1.0)
	_last_slice = (_last_slice + 1 + randi() % (FISH_SLICES.size() - 1)) % FISH_SLICES.size()
	_fish.stream = _recording(FISH_SLICES[_last_slice])
	_fish.volume_db = -8.0 if ragged else -2.0
	_play(_fish, randf_range(0.92, 1.08))


static func _recording(path: String) -> AudioStream:
	return load(path) as AudioStream if ResourceLoader.exists(path) else null


func _food() -> ItemInstance:
	var item: ItemInstance = _counter.slot.get_item() if _counter != null else null
	if item == null or not item.is_vessel() or item.contents.get_contents().is_empty():
		return null
	return item.contents.get_contents()[0]


# Part way through being cut up, what's on the board shows how far it has got.
func _show_stage() -> void:
	var food: ItemInstance = _food()
	var made: int = _counter.cut_progress().x
	if food == null or food.item.cut_stages.is_empty() or made <= 0:
		return
	var path: String = food.item.cut_stages[mini(made, food.item.cut_stages.size()) - 1]
	var model: ThirdPartyModel = _counter.get_node_or_null(^"ItemSpot/Item/Food0/Model") \
			as ThirdPartyModel
	if model == null or model.path == path or not ResourceLoader.exists(path):
		return
	model.path = path
	model.dress()


# Juice in the colour of what's on the board.
func _spray(ragged: bool) -> void:
	var colour: Color = Color(0.85, 0.2, 0.15)
	var item: ItemInstance = _counter.slot.get_item() if _counter != null else null
	if item != null and item.is_vessel():
		var food: Array[ItemInstance] = item.contents.get_contents()
		if not food.is_empty():
			colour = food[food.size() - 1].item.color
	_juice.color = colour
	_juice.amount = 6 if ragged else 16
	_juice.restart()


func _play(player: AudioStreamPlayer3D, pitch: float) -> void:
	if player.stream == null:
		return
	player.pitch_scale = pitch
	player.play()


func _sound_player(sound_name: String, stream: AudioStream) -> AudioStreamPlayer3D:
	var player: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	player.name = sound_name
	player.stream = stream
	player.unit_size = 4.0
	add_child(player)
	return player


# A one-shot burst of little quads flying up and out.
func _burst(burst_name: String, count: int, speed: float, size: Vector2) -> CPUParticles3D:
	var burst: CPUParticles3D = CPUParticles3D.new()
	burst.name = burst_name
	burst.emitting = false
	burst.one_shot = true
	burst.explosiveness = 1.0
	burst.amount = count
	burst.lifetime = 0.5
	burst.direction = Vector3.UP
	burst.spread = 55.0
	burst.initial_velocity_min = speed * 0.5
	burst.initial_velocity_max = speed
	var quad: QuadMesh = QuadMesh.new()
	quad.size = size
	var flat: StandardMaterial3D = StandardMaterial3D.new()
	flat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	flat.vertex_color_use_as_albedo = true
	# Round, soft-edged drops: a bare quad flies about as a square of paper.
	flat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flat.albedo_texture = _drop()
	quad.material = flat
	burst.mesh = quad
	add_child(burst)
	return burst


static func _drop() -> GradientTexture2D:
	var fade: Gradient = Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	fade.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.8), Color(1, 1, 1, 0)])
	var drop: GradientTexture2D = GradientTexture2D.new()
	drop.gradient = fade
	drop.width = 32
	drop.height = 32
	drop.fill = GradientTexture2D.FILL_RADIAL
	drop.fill_from = Vector2(0.5, 0.5)
	drop.fill_to = Vector2(0.5, 0.0)
	return drop
