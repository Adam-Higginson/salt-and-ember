class_name VoyageCover
extends CanvasLayer
## Covers the change from one place to the save being gone back to (#903): the
## voyage print by night with its lights out, which the lantern lights again as
## the voyage loads. The light is the progress.
##
## The print is in the style of the opening legend (#1115), and is made from its
## pieces by [code]tools/art/voyage_print/print.py[/code].
##
## It sits beside the scenes, on the tree's root, so it stays up while one is taken
## away and the next is built. Building a place takes seconds in one go, with no
## frames in between, so [method watch] draws some from inside it
## (see [BuildWatch]).
##
## [GameOver] puts its words and choices on one. [method raise] makes one for any
## other load. [OpeningFlow] takes it down.

## Emitted when it has cleared, just before it goes.
signal lifted

const PRINT: Texture2D = preload("res://assets/voyage/print.png")
## Where its lights fall: his rays, the beacon's fire and what it lays on the water.
const LIGHTS: Texture2D = preload("res://assets/voyage/print_lights.png")
const LOOK: Shader = preload("res://shaders/voyage_cover.gdshader")
const FONT: Font = preload("res://assets/fonts/title_font.tres")
const REKINDLE: AudioStream = preload("res://assets/audio/ui/rekindle.wav")
## Over everything, the pause screen included.
const LAYER: int = 120
## The most of the light that's given before the place is ready.
const NEARLY: float = 0.64
## How much more it's given while the loading stands still, and how fast, in shares
## of it a second.
const CREEP: float = 0.12
const CREEP_SPEED: float = 0.02
## How far his eyes are shut when he's nearly out.
const SLEEPY: float = 0.8
## How long the first words stay before he says something, in seconds.
const HINT_SECONDS: float = 6.5
const WAITING: String = "Nearly there. I can see the harbour."
const RETRY: String = "The voyage couldn't be loaded. Press {button:ui_accept} to try again."

## The one that's up, if any.
static var current: VoyageCover = null

## How much has loaded, from 0 to 1. The light follows it.
var progress: float = 0.0
## Set when loading has failed: it says so, and waits to try again.
var failed: bool = false:
	set(value):
		failed = value
		if value:
			say(InputGlyphs.fill(RETRY))
## How long it takes to clear, in seconds.
var lift_seconds: float = 1.4
var light: float:
	get:
		return _light
var is_lifting: bool:
	get:
		return _lifting

var _light: float = 0.0
var _lids: float = 0.0
var _blink_wait: float = 2.4
var _blink: float = 0.0
var _sleepy: float = SLEEPY
var _crept: float = 0.0
var _waited: float = 0.0
var _loading: bool = false
var _closing: bool = false
var _lifting: bool = false
var _look: ShaderMaterial = ShaderMaterial.new()
var _picture: ColorRect = ColorRect.new()
var _words: Label = Label.new()
var _saying: String = ""
var _chime: AudioStreamPlayer = AudioStreamPlayer.new()
# Kept so the next flow finds them loaded.
var _held: Array[Resource] = []
var _watch: BuildWatch = null


## Puts one up over the game, or gives the one that's up.
static func raise(tree: SceneTree) -> VoyageCover:
	if is_up():
		return current
	var cover: VoyageCover = VoyageCover.new()
	tree.root.add_child(cover)
	return cover


## Closes over the game, which holds still so nothing can happen in it unseen, then
## calls [param then], with the light beginning to grow.
func close_over(then: Callable) -> void:
	if _loading:
		then.call()
		return
	set_fog(0.0, 0.0)
	_closing = true
	get_tree().root.gui_disable_input = true
	get_tree().paused = true
	var closing: Tween = create_tween()
	closing.tween_method(func(amount: float) -> void:
		set_fog(minf(amount * 1.6, 1.0), smoothstep(0.55, 1.0, amount)), 0.0, 1.0, 0.7)
	closing.tween_callback(func() -> void:
		_open_up()
		begin_loading()
		then.call())


static func is_up() -> bool:
	return is_instance_valid(current) and not current.is_queued_for_deletion()


## Whether one is up and the game under it is being left, or isn't there yet: not
## one that's clearing away, when you're playing again.
static func is_leaving() -> bool:
	return is_up() and not current._lifting


func _init() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS


func _enter_tree() -> void:
	current = self


func _exit_tree() -> void:
	_open_up()
	settle()
	if current == self:
		current = null


func _ready() -> void:
	_look.shader = LOOK
	_look.set_shader_parameter(&"print", PRINT)
	_look.set_shader_parameter(&"lights", LIGHTS)
	_look.set_shader_parameter(&"print_aspect", PRINT.get_size().aspect())
	_picture.name = "Picture"
	_picture.material = _look
	# Nothing underneath can be clicked.
	_picture.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_picture)
	_picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_picture.resized.connect(_fit)
	_fit()
	_words.name = "Words"
	HearthUI.caption(_words)
	_words.add_theme_font_size_override(&"font_size", 10)
	_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_words.modulate.a = 0.0
	add_child(_words)
	# On the open water, clear of the boat.
	_words.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_words.anchor_left = 0.05
	_words.anchor_right = 0.45
	_words.offset_left = 0.0
	_words.offset_right = 0.0
	_words.offset_top = -62.0
	_words.offset_bottom = -14.0
	_chime.stream = REKINDLE
	_chime.volume_db = -5.0
	add_child(_chime)
	_show()
	InputGlyphs.smooth(self)


func _process(delta: float) -> void:
	advance(delta)


func _unhandled_input(event: InputEvent) -> void:
	if failed and event.is_action_pressed(&"ui_accept"):
		get_viewport().set_input_as_handled()
		failed = false
		say("")
		OpeningFlow.straight_back = true
		get_tree().change_scene_to_file(OpeningFlow.FLOW_SCENE)


## Moves everything on by [param delta] seconds.
func advance(delta: float) -> void:
	var wanted: float = 0.0
	if _lifting:
		wanted = 1.0
	elif _loading:
		_waited += delta
		_crept = minf(_crept + delta * CREEP_SPEED, CREEP)
		wanted = lerpf(0.07, NEARLY, clampf(progress, 0.0, 1.0)) + _crept
		if _waited >= HINT_SECONDS and _waited - delta < HINT_SECONDS and not failed:
			say(WAITING)
	# Eased, so a jump in the progress is still a light growing.
	_light = lerpf(_light, wanted, 1.0 - exp(-delta * (5.0 if _lifting else 3.2)))
	_sleepy = move_toward(_sleepy, 0.0 if _loading or _lifting else SLEEPY, delta * 1.6)
	_blink_wait -= delta
	if _blink_wait <= 0.0 and not GameSettings.steady_hud:
		_blink = 1.0
		_blink_wait = 2.1 + fmod(_light * 7.0 + _blink_wait * 13.0, 2.0) + 1.0
	_blink = maxf(_blink - delta * 5.5, 0.0)
	# Faded here and not by a tween, which stands still while a place is built.
	if _words.text != _saying:
		_words.modulate.a = move_toward(_words.modulate.a, 0.0, delta * 6.0)
		if _words.modulate.a <= 0.0:
			_words.text = _saying
	elif not _saying.is_empty():
		_words.modulate.a = move_toward(_words.modulate.a, 1.0, delta * 2.2)
	_lids = maxf(_sleepy, sin(_blink * PI))
	_show()


## Whether it's loading, so the light grows. [param hint] is shown meanwhile.
func begin_loading(hint: String = "") -> void:
	if _loading:
		return
	_loading = true
	_chime.play()
	if not hint.is_empty():
		say(hint)
	for path: String in [OpeningFlow.HOME_WATERS_SCENE, OpeningFlow.SWEEP_SCENE,
			OpeningFlow.GRAVE_SCENE, OpeningFlow.LOST_SHIP_SCENE]:
		if ResourceLoader.has_cached(path):
			_held.append(load(path))


## Shows [param text] at the foot of the picture, or takes it away if empty.
func say(text: String) -> void:
	_saying = text


## Sets how far the fog has closed over the game, and how far the print has come
## out of it, each from 0 to 1.
func set_fog(closed: float, shown: float) -> void:
	_look.set_shader_parameter(&"closed", closed)
	_look.set_shader_parameter(&"shown", shown)


## Call before [param place] is added to the tree: keeps the picture moving, and the
## light growing, while everything in it gets ready. [method settle] ends it.
func watch(place: Node) -> void:
	_watch = BuildWatch.new(get_tree().root, _on_built)
	_watch.watch(place)


## The place is built, and may be drawn and played again.
func settle() -> void:
	if _watch != null:
		_watch.settle()
		_watch = null


## Clears away to the game, after [param delay] seconds, and goes.
func lift(delay: float = 0.55) -> void:
	if _lifting:
		return
	_lifting = true
	_held.clear()
	say("")
	var clearing: Tween = create_tween()
	clearing.tween_interval(delay)
	clearing.tween_method(_clear, 0.0, 1.0, 0.4 if GameSettings.steady_hud else lift_seconds)
	clearing.tween_callback(func() -> void:
		queue_free()
		lifted.emit())


func _clear(amount: float) -> void:
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_look.set_shader_parameter(&"lifted", amount)


func _on_built(share: float, delta: float) -> void:
	progress = lerpf(OpeningFlow.LOADED, 1.0, share)
	advance(delta)


func _open_up() -> void:
	if not _closing:
		return
	_closing = false
	get_tree().root.gui_disable_input = false
	get_tree().paused = false


func _fit() -> void:
	if _picture.size.y > 0.0:
		_look.set_shader_parameter(&"aspect", _picture.size.aspect())


func _show() -> void:
	_look.set_shader_parameter(&"light", _light)
	_look.set_shader_parameter(&"lids", _lids)
	_look.set_shader_parameter(&"still", GameSettings.steady_hud)
