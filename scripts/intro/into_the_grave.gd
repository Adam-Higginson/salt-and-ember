class_name IntoTheGrave
extends Node3D
## The Grave of the Lanterns (#230): the scene after the chain breaks, and the
## last of the Prologue's first half. You drift in the still heart of the fog;
## the lantern sees lights below and finds they're his own kind, dead; they drag
## him off his hook, you catch him and hold on, and the boat goes over with you
## both. They haul him down and you with him, until he makes you let go. You
## swim up for the light; something vast goes between you and it, and throws you
## back down, out cold. Far below, he tears himself free, looks up and sees you.
## He swims up to you, can't lift you, and gives you the last of his light.
## Gold, white, silence, and the end of the Prologue.
##
## The world above and the deep ([DeepSea]) are one place, so the camera goes
## through the surface with them. The film is made here, shot by shot, and the
## words are in data/dialogue/into_the_grave.dlg, a section for each time he
## speaks. One part is yours: the swim ([GraveSwim]).
##
## Hold Skip in the drift and you're in the water, swimming; hold it in the
## swim or the rescue and it ends.

## Emitted when the boat has gone over and you're both in the water.
signal capsized
## Emitted when the swim is yours.
signal swim_began
## Emitted once, on the white it ends in.
signal finished

## Where it's up to.
enum Beat {
	## Not begun.
	WAITING,
	## Black, then his light against the fog, and the drift.
	DRIFT,
	## They pull him, you hold on to him, and you both go in.
	CAPSIZE,
	## You're swimming for the light.
	SWIM,
	## He gets free, and comes for you.
	RESCUE,
	## The last of his light.
	GIVING,
	## It's over.
	DONE,
}

## How long the pose and then the hair are given to come to rest out of sight,
## before the cut to you on the thwart, in seconds.
const UNSEEN_SECONDS: float = 0.17
## The file his lines are in.
const LINES: StringName = &"into_the_grave"
const MistVoice = preload("res://scripts/weather/mist_voice.gd")

## All the drowned lanterns, stirring on their chains.
const LAMPS_SWAY: String = "res://assets/third_party/elevenlabs/sea/lamps_sway.ogg"

const SWIM_WORDS: String = "Swim for the light"
## How long you can float there without a stroke before the words come back.
const SWIM_NUDGE: float = 4.0
## How wide the shot of your hands on his ring is.
const GRIP_FOV: float = 40.0
## Where the strain goes round from in Hold_Tighter, in seconds.
const TIGHT_FROM: float = 2.5
## When Hold_Tighter hauls him in, and how much further from your face he hangs
## than the clip's hands have him, in metres.
const HAUL_FROM: float = 1.1
const HAUL_TO: float = 2.2
const HELD_OFF: float = 0.06
const TIGHTEN_WORDS: String = "Hold on tighter"
## How long you hold Interact to take the better grip, in seconds.
const TIGHTEN_HOLD: float = 1.0
## How long you're asked before the film goes on without you, in seconds. A
## hold already under way then is let finish.
const TIGHTEN_WAIT: float = 4.5
const SKIP_ACTION: StringName = &"skip_cutscene"
const SKIP_HOLD_SECONDS: float = 0.8
## Your seat in the boat, in its own space, facing the bow: this puts you on
## the middle bench.
const SEAT: Vector3 = Vector3(0.0, -0.315, -0.43)
## How much further aft you stand for the thwart sit: it has the hips over your
## feet, where the chair sit had them a hand behind.
const ON_THE_THWART: Vector3 = Vector3(0.0, 0.0, 0.21)
## Where you kneel at its side to look over, and to hold on to him.
const SIDE: Vector3 = Vector3(-0.12, -0.21, -0.15)
const HOLDING_ON: Vector3 = Vector3(-0.10, -0.21, -0.72)
## Where he hangs from the bow, in the boat's space.
const HOOK: Vector3 = Vector3(0.0, 0.30, -1.62)
## Where he leans out over the side, in the boat's space.
const LEANING_OUT: Vector3 = Vector3(-0.82, 0.52, -1.05)
## Where you hold on to him under the water, and which way you're both going.
const GOING_DOWN: Vector3 = Vector3(-1.6, -2.3, -0.7)
## The top of his ring, in his own space.
const RING: Vector3 = Vector3(0.0, 0.215, 0.0)
## How far down the lane the wake leaves you, and how far down they've got him,
## in metres.
const THROWN_TO: float = 18.0
const HELD_AT: float = 30.0
## The camera while they haul you down, from you, and as he speaks.
const DOWN_THERE: Vector3 = Vector3(0.7, -3.7, -1.3)
const CLOSE_BY: Vector3 = Vector3(0.45, -1.55, -1.75)
## Which way your head goes as they haul you: a little past straight down, so
## the camera has your face.
const HEADLONG: Vector3 = Vector3(0.10, -0.93, 0.35)
## And as they slow, tipped over, so you can see each other.
const STRAINING: Vector3 = Vector3(-0.80, -0.62, 0.12)
const SWIM_FOV: float = 62.0
const TOGETHER: Vector3 = Vector3(-0.48, -0.78, -0.40)
## The camera on his face in the dark, and drawing back as he flares.
const FACE: Vector3 = Vector3(0.40, 0.28, -2.46)
const FACE_NEAR: Vector3 = Vector3(0.30, 0.27, -2.36)
const FACE_WIDE: Vector3 = Vector3(1.75, 1.05, -4.7)
## This puts your face, not your feet, where the rescue looks for it.
const LIE_HIGH: Vector3 = Vector3(0.0, -0.22, 0.0)
## The last of the sky, down there: hardly any.
const MOON: float = 0.22
const AMBER: Color = Color(1.0, 0.64, 0.30)

@export var boat: Rowboat
@export var sea: Sea
@export var storm: IslandStorm
@export var deep: DeepSea
## The air down there: the haze and glow the characters are drawn in.
@export var deep_air: Environment
@export var lantern: LanternFace
@export var lantern_light: OmniLight3D
@export var flow: LightFlow
@export var conversation: Conversation
@export var fade: ScreenFade
@export var prompt: CutscenePrompt
@export var dialogue_box: DialogueBox
@export var dialogue_sounds: DialogueSounds
## Whether to begin as soon as the scene is ready. Off when the opening's flow
## begins it.
@export var begin_on_start: bool = true

@export_group("Timing")
## Everything's length as a share of what it was made at. Tests hurry it.
@export var pace: float = 1.0
## How long the black holds before the first ember, in seconds.
@export var black_seconds: float = 6.0
## How long the white holds at the end, in seconds.
@export var white_seconds: float = 2.6

var beat: Beat = Beat.WAITING

## Whether the camera is under the surface.
var under: bool = false
# Each run of the film. Skipping starts another, and the old one stops where
# it next looks.
var _run: int = 0
var _tween: Tween
var _lids: Tween
var _time: float = 0.0
var _skip_held: float = 0.0
# This hold has already skipped something, so it must be let go of first.
var _skip_spent: bool = false
# How far his light holds the fog off, in metres, before it breathes.
var _bubble: float = 0.0
var _light_level: float = 0.0
var _hung: bool = true
# The last framing on the boat, kept up while he talks and it rocks.
var _holding: bool = false
var _held_eye: Vector3 = Vector3.ZERO
var _held_focus: Vector3 = Vector3.ZERO
# Where the lantern was when the swim began.
var _fell_from: Vector3 = Vector3.ZERO
# How much the camera rocks with the boat, 0 to 1.
var _rides: float = 0.9
# Where he is on the boat, in its space, while he's aboard.
var _perch: Vector3 = HOOK
var _aboard: bool = true
var _doing: StringName = &""
# Something that goes on by itself while he talks, told how long it has.
var _meanwhile: Callable = Callable()
var _meanwhile_for: float = 0.0
var _sounds: Array[AudioStreamPlayer] = []
# The two loops of the place itself: the fog's, and the deep's under it.
var _fog_sound: AudioStreamPlayer
var _deep_sound: AudioStreamPlayer
var _water_sound: AudioStreamPlayer
var _lamps_sound: AudioStreamPlayer = null
var _mixing: Tween = null
var _idle_for: float = 0.0
# When you took a better grip on him, or -1.
var _tightened: float = -1.0
# How loud your heart is in your ears, 0 to 1, and how long to its next beat.
var _heart: float = 0.0
var _heart_in: float = 0.0
var _stroke_in: float = 0.0
# Where his ring is while you've got hold of it, in your own space.
var _ring_at: Vector3 = Vector3.ZERO

@onready var _pause: PauseScreen = $PauseScreen
@onready var _eye: Camera3D = $Eye
@onready var _you: Node3D = $You
@onready var _model: CharacterModel = $You/Character
@onready var _chest: Marker3D = $You/Chest
@onready var _limbs: FilmLimbs = $You/Limbs
@onready var _veil: ColorRect = $Lens/Veil
@onready var _waterline: ColorRect = $Lens/Waterline
@onready var _swim: GraveSwim = $Swim
@onready var _sparks: GPUParticles3D = $Lantern/Sparks
@onready var _ring: GPUParticles3D = $Lantern/Ring
@onready var _halo: MeshInstance3D = $Lantern/Halo
@onready var _bubbles: GPUParticles3D = $You/Bubbles
@onready var _his_bubbles: GPUParticles3D = $Lantern/Bubbles
@onready var _key: OmniLight3D = $Key
@onready var _moon: DirectionalLight3D = $DeepMoon
@onready var _burst: LightBurst = $Burst


func _ready() -> void:
	MistVoice.limit_peaks(self)
	RowingGreybox.clear_hull_cutout(sea)
	boat.controls_enabled = false
	for gone: NodePath in [^"Rower/Character", ^"Rower/Body", ^"Rower/Head", ^"OarPort", ^"OarStarboard", ^"BowPole/Lantern",
			^"BowPole/Light", ^"Gear/Boathook", ^"Rower/SeatCushion"]:
		(boat.get_node(gone) as Node3D).visible = false
	# Out from under your feet.
	(boat.get_node(^"Gear/RopeCoil") as Node3D).position = Vector3(0.16, -0.18, 0.40)
	# It doesn't rain in the heart of the fog. Nothing falls there.
	var rain: Node3D = storm.weather.get_node(^"Rain") as Node3D
	rain.visible = false
	# Its splashes stand free of it, on the sea.
	(rain.get_node(^"Splashes") as Node3D).visible = false
	_waterline.visible = false
	lantern.strength = 0.0
	lantern.direct("asleep")
	_shut_eyes(1.0)
	_set_under(false)
	_frame(FACE, HOOK, 32.0)
	if conversation != null:
		conversation.box = dialogue_box
		if dialogue_sounds != null:
			dialogue_sounds.setup(conversation)
		conversation.skip_started.connect(skip)
	if prompt != null:
		prompt.hide_prompt()
	_swim.time_up.connect(_on_time_up)
	if begin_on_start:
		begin.call_deferred()


func _process(delta: float) -> void:
	_time += delta
	if _aboard:
		_you.global_transform = boat.global_transform * Transform3D(Basis(),
				SEAT + (ON_THE_THWART if _doing == &"Thwart_Sit" else Vector3.ZERO))
	_limbs.feet = 1.0 if _aboard else 0.0
	_beat_heart(delta)
	if _hung:
		lantern.global_position = boat.to_global(_perch) + Vector3(sin(_time * 0.9) * 0.02, 0.0, 0.0)
	if beat == Beat.SWIM:
		_show_swim(delta)
	if _meanwhile.is_valid():
		_meanwhile_for += delta
		_meanwhile.call(_meanwhile_for)
	if _holding:
		_frame(_held_eye, _held_focus, _eye.fov)
	_breathe()
	_watch_for_skip(delta)


## Starts it. Does nothing if it's already begun. Returns whether it began.
func begin() -> bool:
	if beat != Beat.WAITING:
		return false
	beat = Beat.DRIFT
	_pause.skip_can_be_held = true
	_drift()
	return true


## Whether you're swimming.
func is_swimming() -> bool:
	return beat == Beat.SWIM


## Goes on to the next part that's yours, or to the end.
func skip() -> void:
	_skip_spent = true
	_pause.forget_tap()
	if beat == Beat.DRIFT or beat == Beat.CAPSIZE:
		_stop_film()
		_begin_swim()
	elif beat != Beat.WAITING and beat != Beat.DONE:
		_stop_film()
		_end()


# ---------------------------------------------------------------- the drift

func _drift() -> void:
	var run: int = _new_run()
	fade.uncover_now()
	_hear(preload("res://assets/audio/sea/open_swell.wav"), -21.0, 0.72)
	_begin_dread()
	# Black, and water against wood. The boat first, or it could be a crash.
	_sound(preload("res://assets/audio/water/axle.ogg"), 0.55, -14.0)
	if not await _wait(black_seconds * 0.45, run):
		return
	_hear(preload("res://assets/audio/water/axle.ogg"), -13.0, 0.5)
	if not await _wait(black_seconds * 0.55, run):
		return
	# An ember. The fog nearly has it.
	lantern.direct("asleep")
	_hear(preload("res://assets/audio/combat/impactTin_medium_001.ogg"), -24.0, 0.6)
	_ring.emitting = true
	if not await _over(3.0, _kindle, run):
		return
	lantern.direct("tired")
	if not await _over(3.4, _guttering, run):
		return
	lantern.direct("worried")
	lantern.blink()
	if not await _wait(1.0, run):
		return
	# He looks at it, and won't have it.
	lantern.direct("determined")
	if not await _over(2.6, _gather, run):
		return
	_flare()
	if not await _over(5.2, _throw_back, run):
		return
	if not await _over(3.0, _pressed_in, run):
		return
	await _find_you(run)


func _kindle(t: float) -> void:
	var breath: float = 0.5 + 0.5 * sin(t * 15.0)
	_shine(lerpf(0.02, 0.16, t) * (0.75 + 0.25 * breath), 0.0)
	_open_veil(lerpf(0.004, 0.060, t) * (0.8 + 0.3 * breath))
	_face_shot(t * 0.15)


func _guttering(t: float) -> void:
	# It catches, the fog leans in on it, and it catches again.
	var smothered: float = smoothstep(0.38, 0.52, t) * (1.0 - smoothstep(0.60, 0.95, t))
	var level: float = lerpf(0.16, 0.42, smoothstep(0.0, 0.4, t)) * (1.0 - smothered * 0.86)
	_shine(level, 0.35 * level)
	_open_veil(lerpf(0.06, 0.34, smoothstep(0.0, 0.36, t)) * (1.0 - smothered * 0.80))
	lantern.lean = Vector3(0.0, 0.0, smothered * 0.5)
	_face_shot(0.15 + t * 0.2)


func _gather(t: float) -> void:
	# Drawing himself in: the light goes small and hot, and trembles.
	var tremble: float = sin(_time * 47.0) * 0.012 * t
	_shine(lerpf(0.42, 0.62, t), lerpf(0.3, 0.55, t))
	_open_veil(lerpf(0.34, 0.20, smoothstep(0.0, 0.8, t)) + tremble)
	lantern.swell = 1.0 - 0.42 * smoothstep(0.1, 0.9, t)
	lantern.lean = Vector3.ZERO
	lantern.rotation.z = tremble * 2.0
	_face_shot(0.35 + t * 0.3)


func _flare() -> void:
	lantern.direct("effort")
	_sparks.restart()
	_ring.restart()
	_burst.global_position = lantern.global_position
	_sound(preload("res://assets/audio/grave/flare.ogg"), 1.0, -5.0)


func _throw_back(t: float) -> void:
	# The fog goes back from him like a curtain, and the camera with it.
	var out: float = 1.0 - pow(1.0 - minf(t * 1.9, 1.0), 3.0)
	var calm: float = smoothstep(0.5, 1.0, t)
	_shine(lerpf(0.62, 1.0, out) + 0.5 * (1.0 - calm) * out, lerpf(0.55, 6.6, out))
	_open_veil(lerpf(0.20, 3.2, pow(out, 1.5)))
	lantern.swell = lerpf(0.58, lerpf(2.1, 1.1, calm), out)
	_ray_strength(sin(minf(t * 1.6, 1.0) * PI) * 1.5)
	_burst.spread = clampf(t * 1.25, 0.0, 1.0)
	if t > 0.62:
		lantern.direct("surprised")
	var away: float = smoothstep(0.0, 1.0, t)
	_frame(FACE_NEAR.lerp(FACE_WIDE, away),
			HOOK.lerp(Vector3(0.05, 0.42, -0.95), away), lerpf(32.0, 48.0, away))


func _pressed_in(t: float) -> void:
	# It comes back at him, and he holds it there.
	_open_veil(9.0)
	var push: float = smoothstep(0.0, 0.7, t)
	_shine(lerpf(1.0, 0.8, push), lerpf(6.6, 4.3, push))
	_ray_strength(0.12 * (1.0 - push))
	lantern.direct("worried")
	_frame(FACE_WIDE.lerp(FACE_WIDE + Vector3(-0.25, -0.12, 0.45), smoothstep(0.0, 1.0, t)),
			Vector3(0.05, 0.42, -0.95), 48.0)


func _find_you(run: int) -> void:
	# He looks down the boat, and there you are.
	_turn_him(boat.to_global(Vector3(0.0, 0.0, 0.5)), 0.7)
	lantern.direct("surprised")
	# The pose and then the hair take a few frames to come to rest, and until
	# they have you're up in the air with your boots out, or your hair is flying.
	# So no camera is shown you for those, then it cuts to you sat. (Hiding the
	# body instead would stop the hair settling until you were shown.)
	var unseen: Dictionary[VisualInstance3D, int] = _unsee(_you)
	# Sat on the boat's own low thwart: the chair's sit folded the legs up under you.
	_do(&"Thwart_Sit" if _model.clip_length(&"Thwart_Sit") > 0.0 else &"Sitting_Idle", &"loop")
	_model.settle_direct(0.0)
	await get_tree().process_frame
	if not is_inside_tree():
		return
	# Hair from where you've ended up, or it comes after you across the boat.
	var hair: HairSprings = null if _model.skeleton == null \
			else _model.skeleton.get_node_or_null(^"HairSprings") as HairSprings
	if hair != null:
		hair.settle()
	# By time, not frames: the hair takes as long to settle at any frame rate.
	var waited: float = 0.0
	while waited < UNSEEN_SECONDS:
		await get_tree().process_frame
		if not is_inside_tree():
			return
		waited += get_process_delta_time()
	for part: VisualInstance3D in unseen:
		if is_instance_valid(part):
			part.layers = unseen[part]
	if run != _run:
		return
	_cut(Vector3(-0.86, 0.86, -1.42), Vector3(0.02, 0.46, -0.05), 44.0)
	if not await _shot(2.2, [Vector3(-0.86, 0.86, -1.42), Vector3(-0.76, 0.83, -1.30)],
			[Vector3(0.02, 0.46, -0.05), Vector3(0.02, 0.50, -0.08)], 44.0, run):
		return
	_shut_eyes(0.0, 0.7)
	_mood(&"worried", 0.5)
	_model.watch = lantern
	_model.turn_head(1.0, 1.2)
	if not await _shot(2.6, [Vector3(-0.76, 0.83, -1.30), Vector3(-0.66, 0.80, -1.18)],
			[Vector3(0.02, 0.50, -0.08), Vector3(0.0, 0.55, -0.10)], 44.0, run):
		return
	lantern.direct("pleased")
	# No oars. No sky. Just as far as his light goes.
	if not await _shot(5.0, [Vector3(1.9, 0.75, 2.5), Vector3(1.4, 0.95, 2.75)],
			[Vector3(-0.1, 0.35, -1.0), Vector3(-0.1, 0.45, -1.2)], 52.0, run):
		return
	lantern.direct("worried")
	_turn_him(boat.to_global(Vector3(2.0, 0.6, -6.0)), 0.8)
	_frame(Vector3(0.75, 0.62, -0.62), Vector3(-0.05, 0.34, -1.75), 40.0)
	if not await _say(&"anyone", run):
		return
	_model.watch = $Astern
	_model.turn_head(1.0, 1.0)
	if not await _shot(3.6, [Vector3(-0.85, 0.75, -1.5), Vector3(-0.72, 0.72, -1.25)],
			[Vector3(0.05, 0.50, 0.2), Vector3(0.05, 0.50, 0.2)], 40.0, run):
		return
	if not await _asks_him(run):
		return
	await _lights_below(run)


# You need him to know the way. He doesn't.
func _asks_him(run: int) -> bool:
	_model.watch = lantern
	_model.turn_head(1.0, 0.6)
	_mood(&"worried", 0.8)
	_turn_him(boat.to_global(Vector3(0.0, 0.5, 0.5)), 0.9)
	if not await _shot(1.2, [Vector3(-0.72, 0.72, -1.25), Vector3(-0.66, 0.70, -1.16)],
			[Vector3(0.05, 0.50, 0.2), Vector3(0.03, 0.51, 0.0)], 40.0, run):
		return false
	if not await _say(&"ask", run, _as_he_answers):
		return false
	# You look away from him.
	_model.watch = $Astern
	_model.turn_head(1.0, 0.9)
	_mood(&"sad", 0.8)
	if not await _shot(2.8, [Vector3(-0.66, 0.80, -1.18), Vector3(-0.60, 0.76, -1.08)],
			[Vector3(0.02, 0.52, -0.05), Vector3(0.02, 0.54, -0.05)], 38.0, run):
		return false
	_turn_him(boat.to_global(Vector3(1.6, 0.4, -0.6)), 0.8)
	_frame(Vector3(1.55, 0.62, 0.05), Vector3(0.0, 0.34, -0.95), 42.0)
	if not await _say(&"we_will", run):
		return false
	# You don't answer.
	return await _shot(2.6, [Vector3(2.7, 0.95, 1.5), Vector3(3.0, 1.0, 1.65)],
			[Vector3(0.0, 0.40, -0.9), Vector3(0.0, 0.40, -0.9)], 44.0, run)


func _as_he_answers(section: StringName) -> void:
	if section == &"looking":
		# He goes on looking, out at nothing.
		lantern.direct("determined")
		_turn_him(boat.to_global(Vector3(1.5, 0.4, -5.0)), 0.6)
		_frame(Vector3(-0.42, 0.42, -2.75), Vector3(0.0, 0.32, -1.1), 38.0)
	elif section == &"cant_see":
		lantern.direct("worried")
		# He can't look at you while he says it.
		_turn_him(boat.to_global(Vector3(-1.2, -0.2, -3.6)), 0.9)
		_frame(Vector3(-0.32, 0.40, -2.45), Vector3(0.0, 0.32, -1.1), 36.0)


func _lights_below(run: int) -> void:
	var glow: Tween = create_tween()
	glow.tween_property(deep, "kindled", 1.0, 5.0 * pace)
	if not await _shot(5.4, [Vector3(-3.6, 1.75, 1.7), Vector3(-3.3, 1.5, 1.3)],
			[Vector3(-1.6, -0.55, -1.0), Vector3(-1.5, -0.45, -1.0)], 48.0, run):
		return
	lantern.direct("pleased")
	_turn_him(boat.to_global(Vector3(-3.0, -1.2, -1.6)), 0.5)
	# That brings you round to him again.
	_model.watch = lantern
	_model.turn_head(1.0, 0.6)
	var lean_out: Tween = create_tween()
	lean_out.tween_property(self, "_perch", LEANING_OUT, 1.8 * pace).set_trans(Tween.TRANS_SINE)
	_do(&"Drift_Lean", &"loop")
	_place_you(SIDE, PI * 0.5)
	_mood(&"smile", 0.5)
	# Already knelt: a blend from the seat stands you up on the way down.
	_model.settle_direct(0.0)
	_cut(Vector3(-2.35, 0.42, -0.2), Vector3(-0.55, 0.52, -0.72), 40.0)
	if not await _say(&"others", run):
		return
	# Over the side, and down through the surface, in one move.
	if not await _through_the_surface(true, run):
		return
	deep.surface_glow = 0.10
	if not await _over(8.5, _look_down, run):
		return
	if not await _through_the_surface(false, run):
		return
	lantern.direct("worried")
	_mood(&"sad", 0.6)
	_shine(0.62, 3.4)
	_frame(Vector3(-1.62, 0.44, -1.28), Vector3(-0.80, 0.54, -1.02), 34.0)
	if not await _wait(1.2, run):
		return
	if not await _say(&"like_me", run):
		return
	await _something_wrong(run)


func _look_down(t: float) -> void:
	var u: float = smoothstep(0.0, 1.0, t)
	var at: Vector3 = Vector3(-1.5, -0.7, -1.0).lerp(Vector3(-0.6, -5.4, -3.4), u)
	_eye.global_position = at
	var level: Vector3 = Vector3(-3.0, -7.0, -14.0)
	_eye.look_at(level.lerp(Vector3(1.0, -40.0, -19.0), smoothstep(0.25, 1.0, t)))
	_eye.fov = lerpf(66.0, 74.0, u)


func _something_wrong(run: int) -> void:
	# They want his light. His flame goes over towards the water, and he after it.
	var draw: AudioStreamPlayer = _sound(preload("res://assets/audio/grave/pull.ogg"), 0.62, -9.0)
	lantern.direct("surprised")
	_turn_him(boat.to_global(Vector3(-1.9, 0.3, -1.45)), 0.5)
	var bend: Tween = create_tween()
	bend.tween_property(lantern, "lean", Vector3(-0.3, -1.1, 0.3), 1.6 * pace)
	bend.parallel().tween_property(self, "_perch", LEANING_OUT + Vector3(-0.12, -0.05, 0.0),
			2.6 * pace).set_trans(Tween.TRANS_SINE)
	if not await _shot(2.4, [Vector3(-1.62, 0.44, -1.28), Vector3(-1.52, 0.46, -1.24)],
			[Vector3(-0.80, 0.54, -1.02), Vector3(-0.86, 0.43, -1.02)], 35.0, run):
		return
	lantern.direct("pleading")
	if not await _say(&"wrong", run):
		return
	# Gone by itself if you were a while reading.
	if is_instance_valid(draw):
		draw.stop()
	_capsize(run)


# ---------------------------------------------------------------- going in

# They drag him off his hook. You catch him, and won't let go, and that's what
# takes the boat over: you go in together because you're holding on to him.
func _capsize(run: int) -> void:
	beat = Beat.CAPSIZE
	_set_lens(&"blue", 1.0)
	_sound(preload("res://assets/audio/grave/pull.ogg"), 1.0, -4.0)
	_mood(&"surprised", 1.0)
	_rides = 0.35
	if not await _over(0.75, _dragged.bind(_perch), run):
		return
	_sound(preload("res://assets/audio/intro/grasp.tres"), 1.0, -5.0)
	_sound(preload("res://assets/audio/water/axle.ogg"), 0.6, -7.0)
	_mood(&"determined", 1.0)
	_do(&"Drift_Hold", &"loop")
	_hung = false
	_ring_at = _you.to_local(lantern.to_global(RING))
	_shout(&"dont_leave", 1.9, 3.0, run)
	if not await _over(3.2, _held_on, run):
		return
	_rides = 0.0
	if not await _over(1.0, _going_over, run):
		return
	_holding = false
	_sound(preload("res://assets/audio/water/pot_dip.wav"), 0.55, -5.0)
	if not await _over(0.8, _thrown.bind(_you.global_transform), run):
		return
	_do(&"Swim_Hold", &"loop")
	if not await _over(3.0, _plunged.bind(_you.global_transform), run):
		return
	capsized.emit()
	await _taken_down(run)


# They've got him, and you've got him.
func _taken_down(run: int) -> void:
	_sound(preload("res://assets/audio/grave/pull.ogg"), 0.8, -3.0)
	_mood(&"determined", 1.0)
	if not await _over(4.6, _hauled, run):
		return
	if not await _let_go(run):
		return
	# And out of your hands.
	_sound(preload("res://assets/audio/grave/pull.ogg"), 1.5, -6.0)
	_do(&"Swim_Reach", &"loop")
	_bubbles.restart()
	_sound(preload("res://assets/audio/grave/breath_out.ogg"), 1.25, -7.0)
	if not await _over(1.7, _torn_away.bind(_you.global_position, lantern.global_position,
			_eye.global_transform), run):
		return
	if not await _over(2.6, _turns_back.bind(_you.global_transform, lantern.global_position,
			_eye.global_transform), run):
		return
	_begin_swim()


# He can see what it's doing to you. You can't.
func _let_go(run: int) -> bool:
	lantern.direct("worried")
	_mood(&"worried", 0.9)
	_still_sinking(0.0)
	_goes_on(_still_sinking)
	_tightened = -1.0
	if not await _say(&"let_go", run):
		return false
	lantern.direct("pleading")
	if not await _asks_for_grip(run):
		return false
	if not await _say(&"please", run):
		return false
	_tightened = -1.0
	_goes_on(Callable())
	return true


# Holds the film while you're asked to hold on tighter. It can't be failed:
# leave the button alone, or let go early, and it goes on after a moment. False
# if the film has moved on without it.
func _asks_for_grip(run: int) -> bool:
	var delay: float = prompt.delay_seconds
	prompt.delay_seconds = 0.2
	prompt.show_prompt(TIGHTEN_WORDS, true)
	prompt.delay_seconds = delay
	var waited: float = 0.0
	var held: float = 0.0
	# Only a press made while you're being asked: the tap that read the line
	# before is still down.
	var up: bool = not Input.is_action_pressed(&"interact")
	while true:
		await get_tree().process_frame
		if not is_inside_tree() or run != _run:
			return false
		if get_tree().paused:
			continue
		var step: float = get_process_delta_time()
		waited += step
		var down: bool = Input.is_action_pressed(&"interact")
		up = up or not down
		if up and down:
			if held <= 0.0:
				_hold_tighter(0.0)
			held += step
			_limbs.tight = minf(held / maxf(TIGHTEN_HOLD * pace, 0.001), 1.0)
			if held >= TIGHTEN_HOLD * pace:
				break
		else:
			if held > 0.0:
				_loosen()
			held = 0.0
			if waited >= TIGHTEN_WAIT * pace:
				break
	prompt.hide_prompt()
	return true


# Back to the grip you had.
func _loosen() -> void:
	_tightened = -1.0
	_limbs.hands = 1.0
	_limbs.tight = 0.0
	_do(&"Swim_Hold", &"loop")


# One hand after the other, and in to your chest. Then on round the strain of it,
# from [param from] seconds in.
func _hold_tighter(from: float) -> void:
	if _model.clip_length(&"Hold_Tighter") <= 0.0:
		return
	_do(&"Hold_Tighter", &"hold")
	if from > 0.0:
		_model.settle_direct(from)
	_tightened = _time - from


# Off the hook, towards the water; and you're already moving.
func _dragged(t: float, from: Vector3) -> void:
	_perch = from.lerp(Vector3(-1.02, 0.36, -0.78), t * t)
	lantern.direct("effort")
	_place_you(SIDE.lerp(HOLDING_ON, smoothstep(0.25, 1.0, t)), PI * 0.5)
	_shine(0.8, 3.6)
	_frame(Vector3(-2.35, 0.75, -2.1), Vector3(-0.62, 0.42, -0.78), 44.0)


# Both hands on him, and nobody winning.
func _held_on(t: float) -> void:
	var strain: float = 0.006 + 0.014 * t
	var heave: float = sin(t * PI * 3.0) * 0.05 * (1.0 - t)
	_place_you(HOLDING_ON + Vector3(-0.10 * t + heave + sin(_time * 41.0) * strain, 0.0,
			sin(_time * 33.0) * strain), PI * 0.5)
	boat.capsize_roll = deg_to_rad(24.0 * smoothstep(0.1, 1.0, t))
	_limbs.hands = smoothstep(0.0, 0.07, t)
	_keep_hold(_eye.global_position)
	lantern.lean = Vector3(-0.2, -1.2, 0.0)
	lantern.direct("pleading" if t > 0.4 else "surprised")
	_shine(0.75 + 0.1 * sin(_time * 21.0), 3.4)
	var u: float = smoothstep(0.0, 1.0, t)
	_frame(Vector3(-2.15, 0.80, -1.75).lerp(Vector3(-1.95, 0.70, -1.62), u),
			Vector3(-0.55, 0.45, -0.72).lerp(Vector3(-0.55, 0.26, -0.72), u), 40.0)


# The side goes under, and the boat with it.
func _going_over(t: float) -> void:
	boat.capsize_roll = deg_to_rad(lerpf(24.0, 78.0, t * t))
	_keep_hold(_head())
	_frame(Vector3(-4.0, 1.05, 1.2).lerp(Vector3(-4.1, 0.7, 1.2), t), Vector3(-0.7, 0.2, -0.7), 48.0)


func _thrown(t: float, you: Transform3D) -> void:
	if _you.get_parent() != self:
		_you.reparent(self)
	boat.capsize_roll = deg_to_rad(lerpf(78.0, 138.0, t))
	var arc: Vector3 = Vector3(-0.75 * t, -1.5 * t * t, 0.0)
	_you.global_transform = Transform3D(you.basis.orthonormalized().slerp(
			_heading(Vector3(-0.5, -1.0, 0.0).normalized()), t * 0.8), you.origin + arc)
	_keep_hold(_head())
	_eye.global_position = Vector3(-4.1, 0.7, 1.2).lerp(Vector3(-4.0, -0.25, 1.5), t * t)
	_eye.look_at(Vector3(-0.7, 0.2, -0.7).lerp(Vector3(-1.7, -0.5, -0.8), t))
	var closing: float = smoothstep(0.30, 0.76, t)
	_waterline.visible = closing > 0.0
	_set_lens(&"level", closing)
	if t >= 0.76 and not under:
		_set_under(true)
		_sound(preload("res://assets/audio/grave/plunge.ogg"), 1.0, 0.0)
		_bubbles.restart()
		_his_bubbles.restart()


# Under, still holding him, and his face is all the light there is.
func _plunged(t: float, you: Transform3D) -> void:
	_set_under(true)
	deep.surface_glow = 0.07
	_set_lens(&"blue", 1.0 - smoothstep(0.0, 0.22, t))
	boat.capsize_roll = deg_to_rad(lerpf(138.0, 176.0, smoothstep(0.0, 1.0, t)))
	var deeper: float = 1.0 - pow(1.0 - t, 2.0)
	_you.global_transform = Transform3D(you.basis.orthonormalized().slerp(
			_heading(TOGETHER.normalized()), smoothstep(0.0, 0.5, t)), you.origin.lerp(GOING_DOWN, deeper))
	_keep_hold(_eye.global_position)
	lantern.lean = Vector3(0.0, -0.8, 0.0)
	lantern.direct("worried")
	_shine(0.8, 0.0)
	_eye.global_position = (you.origin + Vector3(-1.3, 0.2, 2.4)).lerp(
			GOING_DOWN + Vector3(-0.35, -0.95, 2.15), deeper)
	_eye.look_at(_you.to_global(Vector3(0.0, 1.15, -0.1)))
	_eye.fov = 48.0


# Down, faster than you could ever swim, with the light going away behind you.
func _hauled(t: float) -> void:
	_waterline.visible = false
	var u: float = t * t * (2.2 - 1.2 * t)
	var at: Vector3 = GOING_DOWN.lerp(_bottom(), u)
	_you.global_position = at
	_point_you(HEADLONG.normalized(), 0.12)
	_keep_hold(_eye.global_position)
	lantern.lean = Vector3(0.0, -1.2, 0.0)
	lantern.direct("effort")
	_shine(0.8 + 0.08 * sin(_time * 19.0), 0.0)
	_light_above(lerpf(0.30, 0.9, t), lerpf(0.07, 0.05, t))
	var shake: Vector3 = Vector3(sin(_time * 37.0), sin(_time * 31.0 + 1.0), 0.0) \
			* 0.035 * sin(t * PI)
	# From under you both, looking back up at where you came from.
	_eye.global_position = at + DOWN_THERE.lerp(DOWN_THERE * 0.86, t) + shake
	_look_steady(at + Vector3(0.0, 0.25, 0.0))
	_eye.fov = lerpf(54.0, 66.0, smoothstep(0.0, 0.5, t))


# Slower now, but still down.
func _still_sinking(seconds: float) -> void:
	var at: Vector3 = _bottom() + DeepSea.LANE_END.normalized() * 2.4 * (1.0 - exp(-seconds / 5.0))
	_you.global_position = at
	if _tightened >= 0.0:
		var since: float = _time - _tightened
		if since > _model.clip_length(&"Hold_Tighter"):
			_hold_tighter(TIGHT_FROM)
		# Your hands never leave his ring for it: they stay closed round it
		# while the rest of you hauls him in.
	_point_you(STRAINING.normalized(), 0.12 if seconds > 0.0 else 1.0)
	_keep_hold(_eye.global_position)
	lantern.lean = Vector3(0.0, -0.9, 0.0)
	_shine(0.75, 0.0)
	_eye.global_position = at + CLOSE_BY + Vector3(sin(_time * 0.5), sin(_time * 0.7), 0.0) * 0.03
	# The pair of you high in the picture, over his words, and your face in it.
	_look_steady(lantern.global_position.lerp(_you.to_global(Vector3(0.0, 1.2, 0.0)), 0.5)
			+ Vector3.DOWN * 0.20)
	_eye.fov = GRIP_FOV


# Where they've got you down to when he sees it.
func _bottom() -> Vector3:
	return GraveSwim.in_the_deep(Vector2.ZERO, _swim.from - 3.0)


# Your hands stay where he was.
func _torn_away(t: float, you: Vector3, him: Vector3, eye: Transform3D) -> void:
	var way: Vector3 = DeepSea.LANE_END.normalized()
	_you.global_position = you + way * 0.4 * smoothstep(0.0, 1.0, t)
	# Your hands open as he goes, and don't close again.
	_limbs.hands = minf(_limbs.hands, 1.0 - smoothstep(0.16, 0.30, t))
	var shaken: float = sin(_time * 45.0) * 0.02 * (1.0 - smoothstep(0.2, 0.3, t))
	lantern.global_position = him + Vector3(shaken, shaken, 0.0) \
			+ (way * 3.6 + Vector3(-0.5, 0.0, 0.0)) * pow(maxf(t - 0.2, 0.0) / 0.8, 1.6)
	lantern.direct("pleading")
	_turn_to(_head())
	lantern.rotation.z = lerpf(0.0, 0.5, t)
	_mood(&"surprised", 1.0)
	_shine(lerpf(0.75, 0.62, t), 0.0)
	_eye.global_position = eye.origin + Vector3(0.3, 0.7, -0.5) * smoothstep(0.0, 1.0, t)
	_look_steady(_you.to_global(Vector3(0.0, 1.2, 0.0)).lerp(lantern.global_position,
			0.25 * smoothstep(0.1, 0.9, t)))
	_eye.fov = lerpf(GRIP_FOV, 60.0, smoothstep(0.0, 0.7, t))


# He goes down past you, and you look up.
func _turns_back(t: float, you: Transform3D, him: Vector3, eye: Transform3D) -> void:
	var way: Vector3 = DeepSea.LANE_END.normalized()
	var at: Vector3 = GraveSwim.in_the_deep(Vector2.ZERO, _swim.from)
	var u: float = smoothstep(0.0, 1.0, t)
	_you.global_position = you.origin.lerp(at, u)
	_you.global_basis = you.basis.orthonormalized().slerp(_heading(-way), smoothstep(0.15, 0.95, t))
	lantern.global_position = him + (way * 5.0 + Vector3(-0.6, 0.0, 0.0)) * t
	_shine(lerpf(0.62, 0.5, t), 0.0)
	_light_above(lerpf(0.9, 1.0, u), lerpf(0.05, 0.07, u))
	_eye.global_position = eye.origin.lerp(_behind(at), u)
	# Off him and on to you, and then past you to the light.
	var on_you: Basis = Basis.looking_at(_you.to_global(Vector3(0.0, 0.8, 0.0))
			- _eye.global_position, _steady_up())
	_eye.global_basis = eye.basis.orthonormalized().slerp(on_you, smoothstep(0.0, 0.45, t)) \
			.slerp(_eyeing(at), smoothstep(0.4, 1.0, t))
	_eye.fov = lerpf(60.0, SWIM_FOV, u)


# Hangs him from your hands by his ring, pulled the way he's being taken, with
# his face to [param point]. FilmLimbs closes your hands on it.
func _keep_hold(point: Vector3) -> void:
	var bones: Skeleton3D = _model.skeleton
	var at: Vector3 = Vector3(0.0, 0.85, -0.55)
	if bones != null and bones.find_bone("LeftHand") >= 0 and bones.find_bone("RightHand") >= 0:
		var left: Vector3 = bones.get_bone_global_pose(bones.find_bone("LeftHand")).origin
		var right: Vector3 = bones.get_bone_global_pose(bones.find_bone("RightHand")).origin
		var middle: Vector3 = _you.to_local(bones.global_transform * ((left + right) * 0.5))
		at = middle + _you.to_local(_chest.global_position).direction_to(middle) * 0.045
		# Hauled in, he stops short of your chin: your face stays clear of him.
		if _tightened >= 0.0:
			at += _you.to_local(_head()).direction_to(at) * HELD_OFF \
					* smoothstep(HAUL_FROM, HAUL_TO, _time - _tightened)
	# He's caught up in your hands, not jumped there; and he goes where you go.
	_ring_at = _ring_at.lerp(at, 0.35)
	var ring: Vector3 = _you.to_global(_ring_at)
	var up: Vector3 = (Vector3.UP + ring.direction_to(_chest.global_position) * 1.1).normalized()
	var way: Vector3 = ring.direction_to(point)
	way = (way - up * way.dot(up)).normalized()
	var swing: Basis = Basis(way, sin(_time * 1.7) * 0.07)
	lantern.global_basis = swing * Basis(up.cross(-way), up, -way)
	lantern.global_position = ring - lantern.global_basis * RING


# ---------------------------------------------------------------- the swim

func _begin_swim() -> void:
	_aboard = false
	_hung = false
	_holding = false
	_limbs.hands = 0.0
	_limbs.tight = 0.0
	lantern.rotation = Vector3.ZERO
	_waterline.visible = false
	_open_veil(9.0)
	boat.capsize_roll = deg_to_rad(176.0)
	_shut_eyes(0.0)
	_model.watch = null
	_set_under(true)
	_mood(&"worried", 0.7)
	lantern.direct("pleading")
	lantern.swell = 1.0
	beat = Beat.SWIM
	_do(&"Swim_Kick", &"loop")
	_fell_from = lantern.global_position
	if _fell_from.y > -5.0:
		# You skipped here, so he's never been taken.
		_fell_from = GraveSwim.in_the_deep(Vector2(-0.6, 0.0), _swim.from + 5.0)
	_goes_on(Callable())
	_swim.start()
	_show_swim(0.0)
	_bubbles.emitting = true
	_idle_for = 0.0
	_say_how_to_swim()
	swim_began.emit()


func _physics_process(delta: float) -> void:
	if beat != Beat.SWIM:
		return
	_swim.swim(Input.get_vector("move_left", "move_right", "move_up", "move_down"), delta)
	# That may have been the last of your time, and the film has gone on.
	if beat != Beat.SWIM:
		return
	_idle_for = 0.0 if _swim.kicking else _idle_for + delta
	if _idle_for > SWIM_NUDGE:
		_say_how_to_swim()
	elif _swim.kicking and _swim.progress() > 0.2:
		prompt.hide_prompt()


# The words, with the way to push first.
func _say_how_to_swim() -> void:
	if prompt.is_prompting:
		return
	prompt.show_push(SWIM_WORDS)


func _show_swim(delta: float) -> void:
	var share: float = 1.0 - exp(-7.0 * delta) if delta > 0.0 else 1.0
	var way: Vector3 = DeepSea.LANE_END.normalized()
	var at: Vector3 = GraveSwim.in_the_deep(_swim.across, _swim.along)
	_you.global_position = _you.global_position.lerp(at, share)
	_point_you((-way + Vector3.LEFT * _swim.drift().x * 0.22).normalized(),
			1.0 - exp(-3.0 * delta) if delta > 0.0 else 1.0)
	_keep_doing(&"Swim_Reach" if _swim.is_near() else &"Swim_Kick")
	_heart = smoothstep(0.25, 1.0, _swim.progress())
	_stroke_in -= delta
	if _swim.kicking and _stroke_in <= 0.0:
		_stroke_in = _swim.stroke_seconds * 0.5
		_sound(preload("res://assets/audio/grave/stroke.ogg"), randf_range(0.88, 1.12), -8.0)
	# Below you he gets smaller, and goes out.
	var gone: float = _swim.elapsed
	lantern.global_position = _fell_from + (way * 1.6 + Vector3(-0.12, 0.0, 0.0)) * gone
	lantern.rotation.z = sin(_time * 0.8) * 0.35
	_shine(0.5 * (1.0 - smoothstep(1.0, 8.0, gone)) * (0.9 + 0.1 * sin(_time * 5.0)), 0.0)
	# The light grows as you come up to it, and your sight closes in.
	var near: float = 1.0 - inverse_lerp(_swim.nearest, _swim.from, _swim.along)
	_light_above(lerpf(1.0, 0.62, near), 0.07)
	_dim_edges(smoothstep(0.45, 1.0, _swim.progress()))
	var from: Vector3 = _behind(_you.global_position)
	_eye.global_position = _eye.global_position.lerp(from, 1.0 - exp(-3.2 * delta)) \
			if delta > 0.0 else from
	_eye.global_basis = _eyeing(_you.global_position)
	_eye.fov = lerpf(_eye.fov, SWIM_FOV, share)


# Below your heels, at your back, so it's you and the light.
func _behind(at: Vector3) -> Vector3:
	var way: Vector3 = DeepSea.LANE_END.normalized()
	return at + way * 1.6 + Vector3.RIGHT.cross(way) * 0.95 + Vector3.LEFT * 0.4


# Past you, at the way out.
func _eyeing(at: Vector3) -> Basis:
	var way: Vector3 = DeepSea.LANE_END.normalized()
	return Basis.looking_at(at - way * 2.6 - _eye.global_position, _steady_up())


# A sky-high look has no up of its own: the boat's bow stays at the top.
func _steady_up() -> Vector3:
	return Vector3(0.0, 0.4, -1.0).normalized()


func _look_steady(at: Vector3) -> void:
	_eye.look_at(at, _steady_up() if absf(_eye.global_position.direction_to(at).y) > 0.8 else Vector3.UP)


# How bright the way out is, and the rest of the surface round it.
func _light_above(patch: float, rest: float) -> void:
	deep.way_out = patch
	deep.surface_glow = rest


# The dark coming in from the sides, 0 to 1, as your air goes.
func _dim_edges(much: float) -> void:
	_veil.visible = much > 0.0
	var material: ShaderMaterial = _veil.material as ShaderMaterial
	material.set_shader_parameter(&"heat", 0.0)
	material.set_shader_parameter(&"centre", Vector2(0.5, 0.45))
	material.set_shader_parameter(&"radius", lerpf(2.4, 1.15, much))


func _on_time_up() -> void:
	if beat != Beat.SWIM:
		return
	beat = Beat.RESCUE
	prompt.hide_prompt()
	_lost(_new_run())


# ---------------------------------------------------------------- the rescue

func _lost(run: int) -> void:
	lantern.direct("tired")
	_shine(0.0, 0.0)
	var low: Vector3 = GraveSwim.in_the_deep(Vector2.ZERO, THROWN_TO)
	if not await _goes_under(low, run):
		return
	var middle: Vector3 = low + Vector3(0.0, -1.2, 0.0)
	_burst.spread = 0.0
	_hush_the_deep(-15.0, 1.5)
	if not await _over(3.4, _sinking.bind(middle), run):
		return
	if not await _gets_free(middle, run):
		return
	await _found(middle, run)


# You've nearly got there. Something enormous goes by between you and the
# light. Its wake hits you, takes your breath and throws you back down.
func _goes_under(low: Vector3, run: int) -> bool:
	var you: Transform3D = _you.global_transform
	_do(&"Swim_Reach", &"loop")
	_sound(preload("res://assets/audio/grave/stir.ogg"), 0.8, -1.0)
	deep.giant.visible = true
	deep.giant_gloom = 0.82
	if not await _over(4.4, _blots_out.bind(you, _eye.global_transform), run):
		return false
	_mood(&"surprised", 1.0)
	_sound(preload("res://assets/audio/grave/pull.ogg"), 0.7, 0.0)
	_sound(preload("res://assets/audio/grave/breath_out.ogg"), 1.0, 0.0)
	_do(&"Swim_Struck", &"hold")
	_bubbles.restart()
	_burst_of_breath()
	if not await _over(2.2, _struck.bind(_you.global_transform, low), run):
		return false
	deep.giant.visible = false
	deep.giant_gloom = 0.0
	deep.flash = 0.0
	_veil.visible = false
	_moon.light_energy = MOON
	_do(&"Swim_Choke", &"loop")
	if not await _over(3.0, _chokes.bind(low), run):
		return false
	# And that's the last of it.
	_bubbles.emitting = false
	_shut_eyes(1.0, 2.2)
	_mood(&"neutral", 1.0)
	_do(&"Swim_Sink", &"loop")
	_model.turn_head(0.0, 1.4)
	return await _over(2.8, _lets_go.bind(low), run)


func _blots_out(t: float, you: Transform3D, eye: Transform3D) -> void:
	var way: Vector3 = DeepSea.LANE_END.normalized()
	# A stroke more, and your hand's going out to it.
	_you.global_position = you.origin - way * 0.5 * smoothstep(0.0, 0.5, t)
	# It swims along its own length, right across the light.
	deep.giant.global_position = Vector3(-46.0, 0.6, 1.5).lerp(Vector3(8.0, 0.2, 0.0), t)
	deep.giant.rotation = Vector3(0.0, -PI * 0.5, 0.0)
	_light_above(0.62, 0.07)
	deep.flash = 0.22 * _flicker(t, 0.36)
	_dim_edges(1.0 - 0.35 * smoothstep(0.0, 0.3, t))
	var u: float = smoothstep(0.0, 0.7, t)
	_eye.global_position = eye.origin + way * 0.9 * u
	_eye.global_basis = eye.basis.orthonormalized().slerp(_eyeing(_you.global_position), u)
	_eye.fov = lerpf(SWIM_FOV, 68.0, u)


# Down, all the way you came.
func _struck(t: float, you: Transform3D, low: Vector3) -> void:
	var blow: float = 1.0 - pow(1.0 - t, 2.4)
	var at: Vector3 = you.origin.lerp(low, blow)
	_adrift_at(at, 0.0, Vector3(0.9, 1.0, 0.5) * blow, Vector3(0.0, 0.0, -0.55 * sin(t * PI)))
	_you.global_basis = you.basis.orthonormalized().slerp(_you.global_basis.orthonormalized(),
			smoothstep(0.0, 0.35, t))
	deep.giant.global_position = Vector3(8.0, 0.2, 0.0).lerp(Vector3(30.0, -2.0, 0.0), t)
	_light_above(0.62 * (1.0 - smoothstep(0.1, 0.8, t)), lerpf(0.07, 0.09, t))
	_dim_edges(0.65 * (1.0 - t))
	_deep_frame(at, Vector3(0.8, -0.9, 2.9).lerp(Vector3(1.0, 1.4, 2.5), smoothstep(0.2, 1.0, t)),
			Vector3(0.3, 0.7, 0.0).lerp(Vector3(0.8, 1.5, 0.4), blow), 50.0)
	var shake: float = 0.10 * pow(1.0 - t, 2.0)
	_eye.global_position += Vector3(sin(_time * 61.0), sin(_time * 53.0 + 1.0), 0.0) * shake


# Nothing left to breathe, and your eyes wide.
func _chokes(t: float, you: Vector3) -> void:
	_adrift_at(you, 0.0, Vector3(0.9, 1.0, 0.5).lerp(Vector3(0.7, 0.75, 0.4), t), Vector3.ZERO)
	_bubbles.amount_ratio = lerpf(1.0, 0.12, t)
	_heart = lerpf(1.0, 0.55, t)
	deep.surface_glow = 0.09
	_deep_frame(you, Vector3(0.95, 1.9, 2.15).lerp(Vector3(0.90, 1.75, 1.75), smoothstep(0.0, 1.0, t)),
			Vector3(0.75, 1.65, 0.4).lerp(Vector3(0.68, 1.42, 0.4), t), 40.0)


# Your hands come away, and your eyes close.
func _lets_go(t: float, you: Vector3) -> void:
	_heart = lerpf(0.45, 0.0, smoothstep(0.0, 0.9, t))
	_adrift_at(you, 0.0, Vector3(0.7, 0.75, 0.4).lerp(Vector3(0.45, 0.2, 0.25), t * t), Vector3.ZERO)
	_deep_frame(you, Vector3(0.90, 1.75, 1.75).lerp(Vector3(0.80, 1.6, 2.1), t),
			Vector3(0.68, 1.42, 0.4).lerp(Vector3(0.45, 1.0, 0.25), t), 40.0)


func _burst_of_breath() -> void:
	var breath: GPUParticles3D = $You/Breath
	breath.restart()
	breath.emitting = true


# You, by yourself, going down. The camera's in front now, a little below.
func _sinking(t: float, middle: Vector3) -> void:
	var still: float = 1.0 - smoothstep(0.0, 0.7, t)
	_adrift_at(middle, t * 0.5, Vector3(0.45, 1.4, 0.25) * still, Vector3.ZERO)
	deep.surface_glow = lerpf(0.05, 0.09, t)
	_deep_frame(middle, Vector3(0.9, -0.5, 3.6).lerp(Vector3(0.5, -0.2, 3.2), t),
			Vector3(0.0, 0.75, 0.0), 46.0)


# Far below, they've still got him. He won't have it. He throws them off, looks
# up, and sees you.
func _gets_free(middle: Vector3, run: int) -> bool:
	var pit: Vector3 = GraveSwim.in_the_deep(Vector2.ZERO, HELD_AT)
	var free: Vector3 = pit + Vector3(0.1, 1.1, 0.0)
	lantern.rotation = Vector3.ZERO
	lantern.direct("pleading")
	_sound(preload("res://assets/audio/grave/pull.ogg"), 0.75, -6.0)
	if not await _over(3.0, _held_fast.bind(middle, pit), run):
		return false
	lantern.direct("effort")
	_sparks.restart()
	_ring.restart()
	_burst.global_position = pit
	_hush_the_deep(0.0, 0.3)
	_sound(preload("res://assets/audio/grave/flare.ogg"), 1.1, -3.0)
	_sound(preload("res://assets/audio/grave/breath_out.ogg"), 1.35, -8.0)
	if not await _over(1.7, _throws_them_off.bind(middle, pit, free), run):
		return false
	lantern.direct("surprised")
	if not await _over(1.5, _looks_up.bind(middle, free), run):
		return false
	if not await _over(2.3, _sees_you.bind(middle, free), run):
		return false
	# And up.
	lantern.direct("determined")
	_his_bubbles.restart()
	_his_bubbles.emitting = true
	_stroke_in = 0.0
	var near: Vector3 = middle + Vector3(-1.5, -3.0, 0.3)
	if not await _over(4.4, _swims_up.bind(middle, free, near), run):
		return false
	return await _over(1.9, _reaches_you.bind(middle, near), run)


# Threads of his light, running down to them, and him hauling against it.
func _held_fast(t: float, middle: Vector3, pit: Vector3) -> void:
	_lay_you(middle, 0.5)
	var heave: float = maxf(sin(t * TAU * 1.5), 0.0)
	var strain: float = sin(_time * 43.0) * 0.012 * heave
	lantern.global_position = pit + Vector3(strain, heave * 0.13 - 0.10 * t, 0.0)
	lantern.lean = Vector3(0.0, -1.0, 0.0)
	lantern.rotation = Vector3(0.0, lantern.rotation.y, sin(_time * 2.1) * 0.10)
	lantern.swell = lerpf(1.0, 0.62, smoothstep(0.5, 1.0, t))
	if t > 0.55:
		lantern.direct("determined")
	_shine(lerpf(0.34, 0.24, t) + heave * 0.08, 0.0)
	($Drain as LightFlow).flow = smoothstep(0.0, 0.15, t)
	_light_above(0.0, 0.05)
	_deep_frame(pit, Vector3(0.45, 0.30, 1.75).lerp(Vector3(0.32, 0.18, 1.30), smoothstep(0.0, 1.0, t)),
			Vector3(0.0, -0.02, 0.0), 38.0)
	_turn_to(_eye.global_position)


func _throws_them_off(t: float, middle: Vector3, pit: Vector3, free: Vector3) -> void:
	_lay_you(middle, 0.5)
	($Drain as LightFlow).flow = 0.0
	var out: float = 1.0 - pow(1.0 - minf(t * 2.2, 1.0), 3.0)
	lantern.global_position = pit.lerp(free, 1.0 - pow(1.0 - t, 2.6))
	lantern.lean = Vector3(0.0, 0.5 * (1.0 - t), 0.0)
	lantern.rotation = Vector3(0.0, lantern.rotation.y, sin(t * PI * 2.0) * 0.35 * (1.0 - t))
	lantern.swell = lerpf(0.62, lerpf(1.7, 1.0, smoothstep(0.4, 1.0, t)), out)
	_shine(lerpf(0.3, 1.25, out) - 0.55 * smoothstep(0.4, 1.0, t), 0.0)
	_ray_strength(sin(minf(t * 1.8, 1.0) * PI) * 0.9)
	_deep_frame(pit, Vector3(0.32, 0.18, 1.30).lerp(Vector3(0.6, 0.55, 2.3), out),
			Vector3(0.0, 0.9 * smoothstep(0.0, 0.8, t), 0.0), lerpf(38.0, 44.0, out))
	_turn_to(_eye.global_position)


func _looks_up(t: float, middle: Vector3, free: Vector3) -> void:
	_lay_you(middle, 0.5)
	var up: float = smoothstep(0.1, 0.6, t)
	lantern.global_position = free + Vector3(0.0, sin(_time * 1.4) * 0.02, 0.0)
	lantern.swell = 1.0
	lantern.lean = Vector3.ZERO
	lantern.door = 0.0
	_shine(0.70, 0.0)
	_ray_strength(0.0)
	_deep_frame(free, Vector3(0.35, 0.62, 1.25).lerp(Vector3(0.30, 0.70, 1.10), t),
			Vector3(0.0, 0.04, 0.0), 36.0)
	_turn_to(_eye.global_position)
	lantern.rotation.x = 0.42 * up


# What he sees: you, small and limp, against the last of the light.
func _sees_you(t: float, middle: Vector3, free: Vector3) -> void:
	_lay_you(middle, 0.5)
	_light_above(0.55, 0.10)
	lantern.global_position = free
	_turn_to(middle)
	lantern.rotation.x = 0.8
	_shine(0.55, 0.0)
	# From a little to one side, so you're clear of the boat.
	var closer: float = smoothstep(0.0, 1.0, t)
	_eye.global_position = free + Vector3(2.7, 0.9, 1.4).lerp(Vector3(2.6, 2.4, 1.3), closer)
	_look_steady(middle + Vector3(0.25, 1.0, 0.0))
	_eye.fov = lerpf(34.0, 27.0, closer)


# Up, in great pulls, and he doesn't take his eyes off you.
func _swims_up(t: float, middle: Vector3, from: Vector3, to: Vector3) -> void:
	_lay_you(middle, 0.5)
	_light_above(0.0, 0.07)
	var strokes: float = t * 5.0
	var pull: float = sin(strokes * TAU)
	var u: float = clampf(t - sin(strokes * TAU) * 0.022, 0.0, 1.0)
	lantern.global_position = from.lerp(to, u) + Vector3(sin(strokes * PI) * 0.07, 0.0, 0.0)
	# He bunches, and shoots.
	lantern.swell = 1.0 + 0.16 * pull
	lantern.lean = Vector3(0.0, -0.45 - 0.35 * pull, 0.0)
	_shine(lerpf(0.65, 0.95, t) + 0.10 * pull, 0.0)
	_stroke_in -= get_process_delta_time()
	if _stroke_in <= 0.0:
		_stroke_in = 0.88 * pace
		_sound(preload("res://assets/audio/grave/stroke.ogg"), 1.3, -7.0)
	# The camera goes up ahead of him, and he gains on it.
	_eye.global_position = from.lerp(to, t) + Vector3(0.42, 1.00, 1.30).lerp(
			Vector3(0.22, 0.46, 0.82), smoothstep(0.0, 1.0, t))
	_look_steady(from.lerp(to, t) + Vector3(0.0, 0.06, 0.0))
	_eye.fov = 48.0
	_turn_to(_eye.global_position)
	lantern.rotation.x = 0.55
	lantern.rotation.z = sin(strokes * PI) * 0.16


# Up into the picture, under you.
func _reaches_you(t: float, middle: Vector3, from: Vector3) -> void:
	_lay_you(middle, 0.5)
	deep.surface_glow = 0.09
	var u: float = 1.0 - pow(1.0 - t, 2.0)
	lantern.global_position = from.lerp(middle + Vector3(-1.1, -0.1, 0.55), u)
	lantern.swell = 1.0
	lantern.lean = Vector3(0.0, -0.5 * (1.0 - t), 0.0)
	_turn_to(_chest.global_position)
	_show_face(_head())
	lantern.rotation.x = 0.45 * (1.0 - t)
	lantern.rotation.z = 0.0
	_shine(0.95, 0.0)
	_deep_frame(middle, Vector3(0.9, -0.5, 3.6).lerp(Vector3(0.5, -0.2, 3.2), smoothstep(0.0, 1.0, t)),
			Vector3(-0.15, 0.45, 0.0).lerp(Vector3(0.0, 0.75, 0.0), t), 46.0)


func _found(middle: Vector3, run: int) -> void:
	lantern.direct("pleased")
	if not await _over(1.6, _comes_close.bind(middle, lantern.global_position), run):
		return
	if not await _say(&"found", run):
		return
	lantern.direct("worried")
	if not await _over(2.2, _looks_you_over.bind(middle, lantern.global_position), run):
		return
	lantern.direct("effort")
	if not await _over(3.4, _heaves.bind(middle, lantern.global_position), run):
		return
	if not await _say(&"come_on", run):
		return
	if not await _over(3.0, _heaves.bind(middle, lantern.global_position), run):
		return
	await _give(middle, run)


func _comes_close(t: float, middle: Vector3, him: Vector3) -> void:
	_lay_you(middle, 0.5)
	var u: float = smoothstep(0.0, 1.0, t)
	lantern.global_position = him.lerp(middle + Vector3(-0.55, 1.06, 0.78), u)
	_show_face(_head())
	_deep_frame(middle, Vector3(0.5, -0.2, 3.2).lerp(Vector3(0.55, 1.12, 1.95), u),
			Vector3(0.0, 0.75, 0.0).lerp(Vector3(-0.28, 0.98, 0.25), u), lerpf(46.0, 38.0, u))


func _looks_you_over(t: float, middle: Vector3, him: Vector3) -> void:
	_lay_you(middle, 0.5 + t * 0.1)
	var dip: float = sin(t * PI)
	lantern.global_position = him + Vector3(dip * 0.22, -dip * 0.24, dip * 0.12)
	_show_face(_head())
	_deep_frame(middle, Vector3(0.55, 1.12, 1.95), Vector3(-0.28, 0.98, 0.25), 38.0)


func _heaves(t: float, middle: Vector3, him: Vector3) -> void:
	# Under your arm, and up. You rise a hand's breadth, and sink again.
	var get_under: float = smoothstep(0.0, 0.24, t)
	var lift: float = smoothstep(0.24, 0.62, t) - smoothstep(0.70, 1.0, t)
	var strain: float = sin(_time * 38.0) * 0.012 * lift
	_lay_you(middle + Vector3(strain, lift * 0.30, 0.0), 0.6)
	lantern.global_position = him.lerp(middle + Vector3(-0.36, 0.62, 0.34), get_under) \
			+ Vector3(strain, lift * 0.32, 0.0)
	lantern.rotation = Vector3(-0.45 * get_under, lantern.rotation.y, 0.25 * lift)
	lantern.swell = 1.0 + lift * 0.45
	_shine(0.85 - 0.18 * t + lift * 0.2, 0.0)
	_deep_frame(middle, Vector3(0.55, 1.12, 1.95).lerp(Vector3(0.8, 0.55, 2.3), get_under),
			Vector3(-0.15, 0.95, 0.1), 42.0)


# He can't lift you. There's one thing he can do.
func _give(middle: Vector3, run: int) -> void:
	beat = Beat.GIVING
	# Afloat you're longer than you were on the bench: your heart's up here.
	_chest.position = Vector3(0.0, 1.0, -0.06)
	lantern.direct("tired")
	if not await _over(2.2, _stops_trying.bind(middle, lantern.global_position), run):
		return
	if not await _say(&"not_much", run):
		return
	lantern.direct("pleased")
	if not await _wait(0.8, run):
		return
	lantern.direct("determined")
	if not await _over(2.4, _leans_in.bind(middle, lantern.global_position), run):
		return
	lantern.direct("calm")
	if not await _over(4.0, _light_runs.bind(middle), run):
		return
	if not await _over(5.6, _the_deep_stirs.bind(middle), run):
		return
	lantern.direct("pleased")
	_frame_pair(middle)
	if not await _say(&"hold_tight", run):
		return
	lantern.direct("determined")
	_burst.spread = 0.0
	_burst.global_position = lantern.global_position
	_sparks.restart()
	_sound(preload("res://assets/audio/grave/flare.ogg"), 0.85, -4.0)
	fade.fade_to_white(2.6 * pace)
	if not await _over(2.9, _gold.bind(middle), run):
		return
	_end()


func _stops_trying(t: float, middle: Vector3, him: Vector3) -> void:
	_lay_you(middle, 0.6)
	var u: float = smoothstep(0.0, 1.0, t)
	lantern.global_position = him.lerp(middle + Vector3(-0.55, 0.98, 0.72), u)
	lantern.rotation.x = lerpf(lantern.rotation.x, 0.0, u)
	lantern.rotation.z = lerpf(lantern.rotation.z, 0.0, u)
	_show_face(_head())
	lantern.swell = 1.0
	_shine(lerpf(0.67, 0.45, u), 0.0)
	_deep_frame(middle, Vector3(0.8, 0.55, 2.3).lerp(Vector3(0.45, 1.12, 1.95), u),
			Vector3(-0.15, 0.95, 0.1).lerp(Vector3(-0.28, 0.86, 0.3), u), lerpf(42.0, 38.0, u))


# In against your chest, and his door open.
func _leans_in(t: float, middle: Vector3, him: Vector3) -> void:
	_lay_you(middle, 0.6)
	var u: float = smoothstep(0.0, 0.75, t)
	lantern.global_position = him.lerp(_by_your_heart(), u)
	_show_face(_chest.global_position)
	lantern.rotation.z = -0.22 * u
	lantern.door = smoothstep(0.35, 0.9, t)
	_open_to_you()
	_shine(lerpf(0.45, 0.6, t), 0.0)
	_deep_frame(middle, Vector3(0.45, 1.12, 1.95).lerp(Vector3(0.70, 1.02, 1.45), u),
			Vector3(-0.28, 0.86, 0.3).lerp(Vector3(-0.10, 0.86, 0.2), u), 38.0)


func _by_your_heart() -> Vector3:
	return _chest.global_position + Vector3(-0.23, 0.0, 0.27)


# Where his light comes out of him, for the stream of it.
func _open_to_you() -> void:
	($Flame as Marker3D).global_position = _flame()


func _light_runs(t: float, middle: Vector3) -> void:
	_lay_you(middle, 0.6)
	_open_to_you()
	flow.flow = smoothstep(0.0, 0.2, t)
	flow.filled = t * 0.75
	lantern.global_position = _by_your_heart()
	_shine(lerpf(0.6, 0.26, t), 0.0)
	_deep_frame(middle, Vector3(0.70, 1.02, 1.45).lerp(Vector3(1.4, 0.95, 2.1), smoothstep(0.0, 1.0, t)),
			Vector3(-0.10, 0.86, 0.2), lerpf(38.0, 44.0, t))


# All round, the dead lanterns; and under them all, the thing that passed.
func _the_deep_stirs(t: float, middle: Vector3) -> void:
	_lay_you(middle, 0.6)
	_open_to_you()
	flow.flow = 0.35
	if not deep.giant.visible:
		deep.giant.visible = true
		_sound(preload("res://assets/audio/grave/stir.ogg"), 1.0, -2.0)
	deep.giant.global_position = middle + Vector3(-24.0, -15.0, -11.0).lerp(
			Vector3(18.0, -13.0, -8.0), t)
	deep.giant.rotation = Vector3(0.0, -PI * 0.5 - 0.14, 0.12)
	var flash: float = maxf(_flicker(t, 0.30), _flicker(t, 0.66))
	deep.flash = flash
	_moon.light_energy = MOON + flash * 2.0
	_deep_frame(middle, Vector3(2.6, 5.2, 4.6).lerp(Vector3(1.8, 6.4, 4.2), smoothstep(0.0, 1.0, t)),
			Vector3(-0.8, -3.2, -2.6), 58.0)


func _flicker(t: float, when: float) -> float:
	var after: float = t - when
	if after < 0.0 or after > 0.16:
		return 0.0
	return (1.0 - after / 0.16) * (0.55 + 0.45 * signf(sin(after * 150.0)))


func _frame_pair(middle: Vector3) -> void:
	deep.flash = 0.0
	deep.giant.visible = false
	_moon.light_energy = MOON
	_deep_frame(middle, Vector3(0.45, 1.14, 1.75), Vector3(-0.32, 0.92, 0.35), 38.0)
	_show_face(_head())
	_open_to_you()


func _gold(t: float, middle: Vector3) -> void:
	_lay_you(middle, 0.6)
	_open_to_you()
	flow.flow = 1.0
	flow.filled = 1.0
	lantern.swell = 1.0 + t * 1.4
	_shine(lerpf(0.3, 1.0, minf(t * 3.0, 1.0)) + t * 2.5, 0.0)
	_burst.spread = smoothstep(0.0, 1.0, t) * 0.7
	_ray_strength(t * 2.4)
	_deep_frame(middle, Vector3(0.45, 1.14, 1.75).lerp(Vector3(1.6, 1.4, 3.4), t * t),
			Vector3(-0.32, 0.92, 0.35).lerp(Vector3(-0.2, 0.9, 0.2), t), lerpf(38.0, 48.0, t))


# ---------------------------------------------------------------- the end

func _end() -> void:
	beat = Beat.DONE
	_pause.skip_can_be_held = false
	var run: int = _new_run()
	fade.cover_white_now()
	# Silence: everything here stops, and the sea with it.
	for sound: AudioStreamPlayer in _sounds:
		if is_instance_valid(sound):
			sound.stop()
	_ambience().hushed = true
	if not await _wait(white_seconds, run):
		return
	finished.emit()


# ---------------------------------------------------------------- the lens

# Through the surface and down, or up and out of it, under the waterline.
func _through_the_surface(down: bool, run: int) -> bool:
	_holding = false
	_waterline.visible = true
	_set_lens(&"blue", 1.0)
	var eye: Vector3 = _eye.global_position
	var facing: Basis = _eye.global_basis
	var close: Callable = func(t: float) -> void:
		if down:
			_eye.global_position = eye.lerp(Vector3(-1.7, 0.05, -0.8), t * t)
			_eye.global_basis = facing.slerp(Basis.looking_at(Vector3(0.1, -1.0, -0.5)), t * 0.8)
		_set_lens(&"level", smoothstep(0.35, 1.0, t))
	if not await _over(1.5 if down else 0.6, close, run):
		return false
	_set_under(down)
	if down:
		_sound(preload("res://assets/audio/grave/plunge.ogg"), 1.2, -8.0)
	else:
		_sound(preload("res://assets/audio/grave/stroke.ogg"), 1.35, -6.0)
	var open: Tween = create_tween()
	open.tween_method(func(blue: float) -> void: _set_lens(&"blue", blue), 1.0, 0.0,
			(0.9 if down else 0.45) * pace)
	open.tween_callback(func() -> void: _waterline.visible = false)
	return true


func _set_under(below: bool) -> void:
	var turned: bool = under != below
	under = below
	deep.from_above = not below
	storm.visible = not below
	sea.visible = not below
	storm.fog = 0.0 if below else 1.0
	_eye.environment = deep_air if below else null
	_moon.visible = below
	for sky: NodePath in [^"Sun", ^"Fill", ^"SkySun"]:
		(get_node(sky) as Light3D).visible = not below
	_ambience().submerged = below
	if turned:
		_mix_dread()
	_model.afloat = 0.0


func _frame(eye: Vector3, focus: Vector3, fov: float) -> void:
	# It rocks with the boat, nearly as much, so nobody bobs out of the picture.
	var rock: Basis = Basis().slerp(boat.global_basis.orthonormalized(), _rides)
	var at: Transform3D = Transform3D(rock, boat.global_position)
	_holding = true
	_held_eye = eye
	_held_focus = focus
	_eye.global_position = at * eye
	_eye.look_at(at * focus)
	_eye.fov = fov
	_key.global_position = at * (eye.lerp(focus, 0.35) + Vector3.UP * 0.5)


# Takes every part of [param body] out of every camera's sight, and gives back
# the layers each was on.
func _unsee(body: Node3D) -> Dictionary[VisualInstance3D, int]:
	var was: Dictionary[VisualInstance3D, int] = {}
	for found: Node in body.find_children("*", "VisualInstance3D", true, false):
		var part: VisualInstance3D = found as VisualInstance3D
		was[part] = part.layers
		part.layers = 0
	return was


# A cut on which you've moved: in this one frame, or physics interpolation
# shows the old shot with you already somewhere else.
func _cut(eye: Vector3, focus: Vector3, fov: float) -> void:
	_frame(eye, focus, fov)
	_you.reset_physics_interpolation()
	_eye.reset_physics_interpolation()


func _deep_frame(middle: Vector3, eye: Vector3, focus: Vector3, fov: float) -> void:
	var sway: Vector3 = Vector3(sin(_time * 0.41), sin(_time * 0.53) * 0.7, 0.0) * 0.035
	_eye.global_position = middle + eye + sway
	_eye.look_at(middle + focus + sway * 0.4)
	_eye.fov = fov


func _face_shot(t: float) -> void:
	_turn_to(_eye.global_position)
	_frame(FACE.lerp(FACE_NEAR, t), HOOK + Vector3(0.0, -0.02, 0.0), 32.0)


func _open_veil(radius: float) -> void:
	_veil.visible = radius < 5.0
	var material: ShaderMaterial = _veil.material as ShaderMaterial
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var glass: Vector3 = lantern.global_position + Vector3.DOWN * 0.03
	material.set_shader_parameter(&"centre", _eye.unproject_position(glass) / screen)
	material.set_shader_parameter(&"aspect", screen.x / screen.y)
	material.set_shader_parameter(&"radius", radius)


func _set_lens(what: StringName, value: float) -> void:
	(_waterline.material as ShaderMaterial).set_shader_parameter(what, value)


# ---------------------------------------------------------------- him and you

# How bright he burns, and how far he holds the fog off.
func _shine(level: float, bubble: float) -> void:
	_light_level = level
	_bubble = bubble
	# In the black he's an ember, warm however small.
	var least: float = 0.45 if beat == Beat.DRIFT else 0.0
	lantern.strength = clampf(level, least, 1.0)


# Fire's never still, and the fog leans on it.
func _breathe() -> void:
	var flicker: float = 1.0 + 0.06 * sin(_time * 7.3) * sin(_time * 3.1) + 0.03 * sin(_time * 23.0)
	lantern_light.global_position = lantern.global_position + Vector3.UP * 0.06
	lantern_light.light_color = AMBER
	lantern_light.light_energy = _light_level * flicker * (2.3 if under else 3.0)
	lantern_light.omni_range = 10.0 if under else 3.0 + _bubble * 1.6
	lantern_light.light_volumetric_fog_energy = 2.2
	var fought: float = 1.0 + 0.07 * sin(_time * 0.9) + 0.05 * sin(_time * 2.3 + 1.0)
	var at: Vector3 = lantern.global_position
	storm.sanctuary = Vector4(at.x, at.y, at.z, _bubble * fought)
	deep.light_from(at, AMBER, _light_level * flicker)
	var halo: ShaderMaterial = _halo.material_override as ShaderMaterial
	var near: float = lerpf(0.22, 1.0,
			smoothstep(1.0, 4.5, _eye.global_position.distance_to(lantern.global_position)))
	halo.set_shader_parameter(&"glow", _light_level * flicker * near * (0.8 if under else 0.42))
	halo.set_shader_parameter(&"reach", 0.26 if under else 0.08 + _bubble * 0.09)
	if under:
		# The last of the sky, on your back and your face: you're never lost.
		_key.light_color = Color(0.50, 0.82, 0.95)
		_key.light_energy = 0.95 if beat == Beat.SWIM or deep.giant_gloom > 0.0 else 0.45
		_key.global_position = _you.global_position.lerp(_eye.global_position, 0.55) + Vector3.UP * 0.6
	else:
		_key.light_color = Color(1.0, 0.76, 0.52)
		_key.light_energy = 0.45 * clampf(_light_level, 0.0, 1.0)


func _ray_strength(amount: float) -> void:
	(_halo.material_override as ShaderMaterial).set_shader_parameter(&"shafts", amount)


func _turn_to(point: Vector3) -> void:
	var way: Vector3 = lantern.global_position.direction_to(point)
	lantern.rotation.y = atan2(-way.x, -way.z)


# Turned to [param point], but enough to the camera to see what he feels.
func _show_face(point: Vector3) -> void:
	var at: Vector3 = lantern.global_position
	_turn_to(at + at.direction_to(point) + at.direction_to(_eye.global_position) * 2.6)


func _turn_him(point: Vector3, seconds: float) -> void:
	var way: Vector3 = lantern.global_position.direction_to(point)
	var to: float = lerp_angle(lantern.rotation.y, atan2(-way.x, -way.z), 1.0)
	create_tween().tween_property(lantern, "rotation:y", to, seconds * pace) \
			.set_trans(Tween.TRANS_SINE)


func _place_you(at: Vector3, turn: float) -> void:
	_aboard = false
	if _you.get_parent() != boat:
		_you.reparent(boat)
	_you.transform = Transform3D(Basis(Vector3.UP, turn), at)


# Head first along [param way], belly down.
func _point_you(way: Vector3, share: float) -> void:
	if _you.get_parent() != self:
		_you.reparent(self)
	_you.global_basis = _you.global_basis.orthonormalized().slerp(_heading(way), share)


# How you lie in the water, swimming [param way].
func _heading(way: Vector3) -> Basis:
	var back: Vector3 = Vector3.UP
	var side: Vector3 = back.cross(way).normalized() if absf(way.y) < 0.99 else Vector3.RIGHT
	var front: Vector3 = side.cross(way).normalized()
	var wanted: Basis = Basis(side, way, front)
	if front.y < 0.0:
		wanted = Basis(-side, way, -front)
	return wanted


# Adrift: upright, tipped back, turning a little, going where the water goes.
func _adrift(middle: Vector3, turn: float) -> Transform3D:
	var bob: Vector3 = Vector3(sin(_time * 0.43) * 0.03, sin(_time * 0.7) * 0.05, 0.0)
	return Transform3D(Basis.from_euler(Vector3(0.48 + sin(_time * 0.5) * 0.07,
			PI + 0.35 - turn * 0.4, 0.10 + sin(_time * 0.37) * 0.07)), middle + LIE_HIGH + bob)


func _adrift_at(middle: Vector3, turn: float, off: Vector3, tumble: Vector3) -> void:
	if _you.get_parent() != self:
		_you.reparent(self)
	var at: Transform3D = _adrift(middle + off, turn)
	_you.global_transform = Transform3D(Basis.from_euler(tumble) * at.basis, at.origin)


func _lay_you(middle: Vector3, turn: float) -> void:
	_adrift_at(middle, turn, Vector3.ZERO, Vector3.ZERO)


func _head() -> Vector3:
	return _you.to_global(Vector3(0.0, 0.95, -0.05))


# His flame. The hand is part of it, and comes out through his door.
func _flame() -> Vector3:
	return lantern.to_global(Vector3(0.0, -0.055, -0.02))


# Goes on with a move, or starts it if you're doing something else.
func _keep_doing(clip: StringName) -> void:
	if _doing != clip:
		_do(clip, &"loop")


# A move of yours. Without the clip (no art), the body just floats.
func _do(clip: StringName, mode: StringName) -> void:
	_doing = clip
	if not _model.direct(clip, mode):
		_model.direct(&"Swim_Idle", &"loop")


func _mood(mood: StringName, much: float) -> void:
	var face: FacePerformer = FacePerformer.of(_model)
	if face != null:
		face.set_mood(mood, much, 0.35)


# Closes your eyes, 1 shut and 0 open, with the lids they blink with.
func _shut_eyes(to: float, seconds: float = 0.0) -> void:
	if _lids != null and _lids.is_valid():
		_lids.kill()
	var face: ShapeFace = FacePerformer.of(_model) as ShapeFace
	if face == null:
		return
	if seconds <= 0.0:
		face.closed_amount = to
		return
	_lids = create_tween()
	_lids.tween_property(face, "closed_amount", to, seconds * pace).set_trans(Tween.TRANS_SINE)


# ---------------------------------------------------------------- running it

func _new_run() -> int:
	_run += 1
	return _run


func _stop_film() -> void:
	_new_run()
	_goes_on(Callable())
	_heart = 0.0
	_limbs.hands = 0.0
	_limbs.tight = 0.0
	prompt.hide_prompt()
	($Drain as LightFlow).flow = 0.0
	if _tween != null and _tween.is_valid():
		_tween.kill()
	if conversation.is_active():
		conversation.stop()


# Runs [param shot] from 0 to 1. False if the film has moved on without it.
func _over(seconds: float, shot: Callable, run: int) -> bool:
	_tween = create_tween()
	_tween.tween_method(shot, 0.0, 1.0, maxf(seconds * pace, 0.01))
	return await _let_run(_tween, run)


func _wait(seconds: float, run: int) -> bool:
	_tween = create_tween()
	_tween.tween_interval(maxf(seconds * pace, 0.01))
	return await _let_run(_tween, run)


# A killed tween never finishes, so watch it rather than wait on its signal.
func _let_run(tween: Tween, run: int) -> bool:
	while run == _run and tween.is_valid() and tween.is_running():
		await get_tree().process_frame
		if not is_inside_tree():
			return false
	return run == _run


# One slow move, in the boat's space: [from, to] for the eye and its focus.
func _shot(seconds: float, eye: PackedVector3Array, focus: PackedVector3Array, fov: float,
		run: int) -> bool:
	return await _over(seconds, func(t: float) -> void:
		var u: float = smoothstep(0.0, 1.0, t)
		_frame(eye[0].lerp(eye[1], u), focus[0].lerp(focus[1], u), fov), run)


# He says a section, and it waits to be read. [param on] is told of each
# section it goes on to from there.
func _say(section: StringName, run: int, on: Callable = Callable()) -> bool:
	if not conversation.play(LINES, null, section):
		push_warning("IntoTheGrave: couldn't play '%s' from '%s'" % [LINES, section])
	var last: StringName = section
	while run == _run and conversation.is_active():
		if on.is_valid() and conversation.section() != last:
			last = conversation.section()
			on.call(last)
		await get_tree().process_frame
		if not is_inside_tree():
			return false
	return run == _run


# Has [param what] go on every frame while something else is waited for, told
# how many seconds it's been. An empty Callable stops it.
func _goes_on(what: Callable) -> void:
	_meanwhile = what
	_meanwhile_for = 0.0


# You shout something, [param after] seconds from now, and nothing waits for it.
func _shout(section: StringName, after: float, seconds: float, run: int) -> void:
	await get_tree().create_timer(after * pace).timeout
	if not is_inside_tree() or run != _run or conversation.is_active():
		return
	conversation.play(LINES, null, section)
	await get_tree().create_timer(seconds * pace).timeout
	if is_inside_tree() and run == _run and conversation.section() == section:
		conversation.stop()


func _watch_for_skip(delta: float) -> void:
	var pressed: bool = Input.is_action_pressed(SKIP_ACTION)
	_skip_spent = _skip_spent and pressed
	# While he's speaking the conversation watches for it itself, but it won't
	# skip a question: here the whole film goes, and the question with it.
	var he_speaks: bool = conversation.is_active() and conversation.choices_waiting() == 0
	if beat == Beat.WAITING or beat == Beat.DONE or he_speaks or not pressed or _skip_spent:
		_skip_held = 0.0
		return
	_skip_held += delta
	if _skip_held >= SKIP_HOLD_SECONDS:
		_skip_held = 0.0
		skip()


func _ambience() -> Ambience:
	return storm.weather.get_node(^"Ambience") as Ambience


func _sound(stream: AudioStream, pitch: float, level: float) -> AudioStreamPlayer:
	var player: AudioStreamPlayer = AudioStreamPlayer.new()
	player.stream = stream
	player.pitch_scale = pitch
	player.volume_db = level
	add_child(player)
	_sounds.append(player)
	player.finished.connect(_sound_over.bind(player))
	player.play()
	return player


# Off the list before it goes: a released game dies reading a freed one there.
func _sound_over(player: AudioStreamPlayer) -> void:
	_sounds.erase(player)
	player.queue_free()


# Your heart, louder and quicker as your air goes.
func _beat_heart(delta: float) -> void:
	_heart_in -= delta
	if _heart <= 0.02 or _heart_in > 0.0:
		return
	_heart_in = lerpf(1.15, 0.62, _heart)
	_sound(preload("res://assets/audio/grave/heart.ogg"), 1.0, lerpf(-20.0, -4.0, _heart))


# The place itself, above and below, both going from the start so that ducking
# under is only a change in which you hear.
func _begin_dread() -> void:
	var above: AudioStreamOggVorbis = preload("res://assets/audio/grave/fog_dread.ogg")
	var below: AudioStreamOggVorbis = preload("res://assets/audio/grave/deep_dread.ogg")
	above.loop = true
	below.loop = true
	var water: AudioStreamOggVorbis = preload("res://assets/audio/grave/deep_water.ogg")
	water.loop = true
	_fog_sound = _sound(above, 1.0, -60.0)
	_deep_sound = _sound(below, 1.0, -60.0)
	_water_sound = _sound(water, 1.0, -60.0)
	if ResourceLoader.exists(LAMPS_SWAY):
		var lamps: AudioStreamOggVorbis = load(LAMPS_SWAY) as AudioStreamOggVorbis
		lamps.loop = true
		_lamps_sound = _sound(lamps, 1.0, -60.0)
	_mix_dread()


# Under the sea with nobody left awake, there is almost nothing to hear.
func _hush_the_deep(by: float, seconds: float) -> void:
	if _deep_sound == null:
		return
	var turn: Tween = _new_mix()
	turn.tween_property(_deep_sound, "volume_db", -12.0 + by, seconds * pace)
	turn.tween_property(_water_sound, "volume_db", -3.0 + by, seconds * pace)
	if _lamps_sound != null:
		turn.tween_property(_lamps_sound, "volume_db", -2.0 + by, seconds * pace)


func _mix_dread() -> void:
	if _fog_sound == null:
		return
	var turn: Tween = _new_mix()
	# The first of it comes up slowly, out of the black.
	var seconds: float = 0.5 if beat != Beat.DRIFT or under else 5.0
	turn.tween_property(_fog_sound, "volume_db", -60.0 if under else -9.0, seconds * pace)
	turn.tween_property(_deep_sound, "volume_db", -12.0 if under else -60.0, seconds * pace)
	turn.tween_property(_water_sound, "volume_db", -3.0 if under else -60.0, 0.12 * pace)
	if _lamps_sound != null:
		turn.tween_property(_lamps_sound, "volume_db", -2.0 if under else -60.0, 2.5 * pace)


# One at a time: a slow fade still running would win over a quick one.
func _new_mix() -> Tween:
	if _mixing != null:
		_mixing.kill()
	_mixing = create_tween().set_parallel()
	return _mixing


func _hear(stream: AudioStream, level: float, pitch: float) -> void:
	var player: AudioStreamPlayer = _sound(stream, pitch, -50.0)
	create_tween().tween_property(player, "volume_db", level, 2.0 * pace)
