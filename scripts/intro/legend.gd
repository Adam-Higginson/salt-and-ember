@tool
class_name Legend
extends Control
## The legend the game opens with (#851): five woodcut pictures that move like
## a paper theatre, each with a line of words, its own sound and a storyteller
## reading the words aloud.
##
## Its scene is a [Stage] ([code]@stage legend[/code]), and the clip
## [code]legend[/code] plays it: open the scene, select Clips, and scrub. The
## clip moves [member time] along, fades each caption and starts each sound, so
## those are all keys to drag. This script only poses the pictures for whatever
## [member time] says, in the editor as in the game.
##
## Carved things move twelve times a second. Only the camera glides.

## How one picture gives way to the next: the fog rolls over it, or the new one
## opens out from the light that was in the old.
enum Turn { NONE = 0, FOG = 2, LIGHT = 3 }

## The size the pictures are painted at, and shown at.
const PAINTED: Vector2 = Vector2(1672.0, 941.0)
const SHOWN: Vector2 = Vector2(1280.0, 720.0)
## Shown pixels to each painted one.
const FIT: float = SHOWN.x / PAINTED.x
## Close enough that a painting's rough edge is out of sight.
const UNEDGED: float = 1.035
## How often a carved thing moves, in times a second.
const STEPS: float = 12.0
## How fast everything in the pictures goes: below 1 is slower. The times in the
## poses below are the pictures' own seconds, before this. The sounds are made to
## the same pace ([code]tools/art/sound_legend.py[/code]).
const PACE: float = 0.89
## How the pictures arrive, and over how many seconds.
const TURNS: Array[Turn] = [Turn.NONE, Turn.FOG, Turn.LIGHT, Turn.LIGHT, Turn.LIGHT]
const TURN_SECONDS: Array[float] = [0.0, 3.6, 2.6, 2.4, 2.5]
## The light each picture opens from (x and y, as shown), and how wide it
## already is.
const LIGHTS: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3(362.0, 479.0, 0.0),
		Vector3(514.0, 289.0, 277.0), Vector3(714.0, 70.0, 0.0)]

## Seconds into the legend. The clip moves this.
@export_range(0.0, 60.0, 0.01) var time: float = 0.0:
	set(value):
		time = value
		if is_node_ready():
			_pose()
## The second each picture begins. Move one and its caption and sound in the
## clip want moving with it.
@export var starts: Array[float] = [0.0, 7.2, 16.4, 27.4, 38.2]
## How long the island's own sea and gulls take to come back afterwards.
@export var sea_returns_seconds: float = 2.0
## How far a picture's own sound drops while the storyteller speaks, in decibels.
@export_range(0.0, 24.0, 0.5, "suffix:dB") var makes_room_db: float = 5.0
## How long that sound takes to drop, and to come back.
@export var makes_room_seconds: float = 0.4

var _sea_returns: Tween
var _room: Tween
# How loud each picture's sound is set to be.
var _levels: Array[float] = []

@onready var _screen: TextureRect = $Frame/Picture/Screen
@onready var _turn: ShaderMaterial = _screen.material as ShaderMaterial
@onready var _stages: Array[SubViewport] = [
		$Pages/Mainland, $Pages/FogComes, $Pages/Lantern, $Pages/Chained, $Pages/Spring]
@onready var _sounds: Node = $Sounds
@onready var _voice: Node = $Voice


func _ready() -> void:
	if Engine.is_editor_hint():
		_pose()
		return
	for sound: AudioStreamPlayer in _sounds.get_children():
		_levels.append(sound.volume_db)
	_rest()
	var stage: Stage = get_parent() as Stage
	if stage != null:
		stage.opened.connect(_on_opened)
		stage.closed.connect(_on_closed)


## The picture showing at [param seconds], from 0: the new one, while one is
## giving way to the next.
func picture_at(seconds: float) -> int:
	var now: int = 0
	for i: int in starts.size():
		if seconds >= starts[i]:
			now = i
	return now


## The storyteller reads caption [param number] (1 is the first). The clip calls
## this: drag its key to move when he starts. His recordings are in the private
## art library, so without them there are only the words.
func tell(number: int) -> void:
	# A skip jumps the clip to its end, which sets off every key left in it.
	var stage: Stage = get_parent() as Stage
	if Engine.is_editor_hint() or stage == null or not stage.is_open:
		return
	hush()
	var line: OptionalSound = _voice.get_child(number - 1) as OptionalSound
	if not line.has_recording():
		return
	line.play()
	_room = create_tween()
	_room.tween_method(_make_room, 0.0, -makes_room_db, makes_room_seconds)
	_room.tween_interval(maxf(line.stream.get_length() - makes_room_seconds, 0.0))
	_room.tween_method(_make_room, -makes_room_db, 0.0, makes_room_seconds)


## Stops the storyteller at once, and gives the pictures' sounds back their level.
func hush() -> void:
	if _room != null:
		_room.kill()
	_make_room(0.0)
	for line: AudioStreamPlayer in _voice.get_children():
		line.stop()


func _make_room(by_db: float) -> void:
	for i: int in _levels.size():
		(_sounds.get_child(i) as AudioStreamPlayer).volume_db = _levels[i] + by_db


func _on_opened() -> void:
	time = 0.0
	# Started again before the sea was back: it has to wait once more.
	if _sea_returns != null:
		_sea_returns.kill()
	var bed: SoundBed = get_tree().get_first_node_in_group(SoundBed.GROUP) as SoundBed
	if bed != null:
		bed.hush = 1.0


func _on_closed() -> void:
	hush()
	_rest()
	var bed: SoundBed = get_tree().get_first_node_in_group(SoundBed.GROUP) as SoundBed
	if bed != null:
		_sea_returns = bed.create_tween()
		_sea_returns.tween_property(bed, ^"hush", 0.0, sea_returns_seconds)


# Nothing is drawn while the stage is away.
func _rest() -> void:
	for stage: SubViewport in _stages:
		stage.render_target_update_mode = SubViewport.UPDATE_DISABLED


func _pose() -> void:
	var now: int = picture_at(time)
	var into: float = time - starts[now]
	var turning: bool = now > 0 and into < TURN_SECONDS[now]
	for i: int in _stages.size():
		# All of them for a moment at the start, in the dark, so none has its
		# first drawing to do in the middle of a turn.
		var drawn: bool = i == now or (turning and i == now - 1) or time < 0.2
		_stages[i].render_target_update_mode = SubViewport.UPDATE_ALWAYS if drawn \
				else SubViewport.UPDATE_DISABLED
	# By the shader alone: nothing is redrawn while the island is being built behind this
	# (see [BuildWatch]), so another texture on the screen itself wouldn't show until after.
	if _screen.texture == null:
		_screen.texture = _stages[0].get_texture()
	_turn.set_shader_parameter(&"showing", _stages[now - 1 if turning else now].get_texture())
	var step: float = floorf(time * STEPS) / STEPS
	_turn.set_shader_parameter(&"next", _stages[now].get_texture())
	_turn.set_shader_parameter(&"kind", int(TURNS[now]) if turning else int(Turn.NONE))
	_turn.set_shader_parameter(&"from", Vector2(LIGHTS[now].x, LIGHTS[now].y))
	_turn.set_shader_parameter(&"small", LIGHTS[now].z)
	_turn.set_shader_parameter(&"k", into / maxf(TURN_SECONDS[now], 0.01))
	_turn.set_shader_parameter(&"t", step)
	_pose_mainland((step - starts[0]) * PACE, (time - starts[0]) * PACE)
	_pose_fog_comes((step - starts[1]) * PACE, (time - starts[1]) * PACE)
	_pose_lantern((step - starts[2]) * PACE, (time - starts[2]) * PACE)
	_pose_chained((step - starts[3]) * PACE, (time - starts[3]) * PACE)
	_pose_spring((step - starts[4]) * PACE, (time - starts[4]) * PACE)


# In each of these, s is seconds into the picture in carved steps, and t the
# same but smooth, for the camera.

# A calm evening harbour, two boats coming in.
func _pose_mainland(s: float, t: float) -> void:
	var page: Node2D = _page(0)
	_paint(page, ^"Plate", &"t", s)
	_place(page, ^"BoatA", Vector2(150.0 + 9.0 * s, 702.0 + 2.0 * sin(s * 2.2)),
			1.6 * sin(s * 1.6))
	_place(page, ^"BoatB", Vector2(520.0 + 13.0 * s, 737.0 + 2.5 * sin(s * 1.9 + 1.0)),
			1.8 * sin(s * 1.4 + 0.6))
	_look(page, 1.05, Vector2(836.0, 520.0), 24.0 - 6.0 * t)


# The fog crosses the town, its windows go out, and one boat leaves.
func _pose_fog_comes(s: float, t: float) -> void:
	var page: Node2D = _page(1)
	_paint(page, ^"Plate", &"t", s)
	_paint(page, ^"Bank", &"t", s)
	_paint(page, ^"Bank", &"at", Vector2(1560.0 - 760.0 * smoothstep(1.5, 7.5, s), -170.0))
	var come: float = smoothstep(1.0, 9.0, s)
	var near: float = 0.72 + 0.5 * come
	var boat: Vector2 = Vector2(556.0, 668.0 + 72.0 * come + 2.0 * sin(s * 2.0))
	_place(page, ^"Boat", boat, 1.5 * sin(s * 1.5), near)
	_paint(page, ^"Boat", &"t", s)
	_place(page, ^"Glow", boat + Vector2(0.0, -98.0) * near, 0.0,
			near * (0.86 + 0.03 * sin(s * 8.0)))
	_paint(page, ^"Glow", &"t", s)
	_place(page, ^"Gold", boat, 0.0, near)
	var gold: Node = page.get_node(^"Gold")
	for i: int in gold.get_child_count():
		(gold.get_child(i) as Node2D).position.x = 5.0 * sin(s * 3.0 + i * 1.9)
	# It keeps the first picture's framing while the fog crosses, so the arch
	# stays put behind it.
	var in_closer: float = smoothstep(2.8, 9.0, t)
	_look(page, 1.05 + 0.05 * in_closer,
			Vector2(836.0, 520.0).lerp(Vector2(560.0, 560.0), in_closer),
			24.0 - 6.0 * (starts[1] * PACE + t))


# Two people walk in a ring of light, and the ones without are lost.
func _pose_lantern(s: float, t: float) -> void:
	var page: Node2D = _page(2)
	_paint(page, ^"Plate", &"t", s)
	_paint(page, ^"Plate", &"gone", Vector4(smoothstep(1.8, 4.0, s), smoothstep(3.2, 5.8, s),
			smoothstep(4.6, 7.2, s), 0.85 * smoothstep(5.6, 8.8, s)))
	# One small dip for each step.
	_place(page, ^"Traveller",
			Vector2(492.0 + 19.0 * s, 379.0 - 3.0 * absf(sin(s * 3.6))), 0.0)
	_paint(page, ^"Traveller", &"t", s)
	_look(page, UNEDGED + 0.04 * t / 9.0, Vector2(760.0, 400.0))


# One island stays by its chain and its fire. One drifts off into the fog.
func _pose_chained(s: float, t: float) -> void:
	var page: Node2D = _page(3)
	for painted: NodePath in [^"Plate", ^"BankBehind", ^"BankBefore"] as Array[NodePath]:
		_paint(page, painted, &"t", s)
	var away: float = pow(clampf((s - 1.0) / 7.6, 0.0, 1.0), 1.5)
	_place(page, ^"Island",
			Vector2(1345.0 + 235.0 * away, 680.0 - 12.0 * away + 3.0 * sin(s * 1.7)),
			-4.0 + 7.0 * away + 1.3 * sin(s * 1.3), 1.0 - 0.12 * away)
	_paint(page, ^"Island", &"lost", 0.9 * away)
	_place(page, ^"Wake", Vector2(-25.0 + 150.0 * away, 2.0 * sin(s * 2.1)), 0.0)
	(page.get_node(^"Wake") as Node2D).modulate.a = 1.0 - 0.75 * smoothstep(0.55, 1.0, away)
	_paint(page, ^"BankBehind", &"at", Vector2(1090.0 - 120.0 * away, -75.0))
	_paint(page, ^"BankBefore", &"at", Vector2(1370.0 - 560.0 * away, -70.0))
	# Closing in on a spot this low keeps the water still under the words.
	_look(page, 1.015 + 0.05 * smoothstep(0.0, 9.0, t), Vector2(980.0, 800.0))


# Three ships go off into the fog, furthest first, and last of all we go in to
# the beacon: the film opens on the real one.
func _pose_spring(s: float, t: float) -> void:
	var page: Node2D = _page(4)
	_paint(page, ^"Plate", &"t", s)
	_paint(page, ^"Bank", &"t", s)
	_paint(page, ^"Bank", &"at", Vector2(1560.0 - 55.0 * maxf(s, 0.0), -130.0))
	_pose_ship(page, 0, s, Vector2(849.0, 697.0), Vector2(36.0, -7.0), Vector2(116.0, -98.0),
			0.62, smoothstep(4.6, 8.4, s))
	_pose_ship(page, 1, s, Vector2(1145.0, 594.0), Vector2(26.0, -6.0), Vector2(92.0, -82.0),
			0.5, smoothstep(2.6, 5.4, s))
	_pose_ship(page, 2, s, Vector2(1398.0, 500.0), Vector2(18.0, -4.0), Vector2(70.0, -61.0),
			0.38, smoothstep(0.8, 3.4, s))
	# Not before the words are nearly done: going in brings the pale fog behind them.
	_look(page, UNEDGED + 0.8 * smoothstep(5.9, 9.5, t), Vector2(490.0, 190.0))


func _pose_ship(page: Node2D, which: int, s: float, from: Vector2, sails: Vector2,
		lamp: Vector2, glow: float, lost: float) -> void:
	var ship: NodePath = NodePath("Ship%d" % which)
	var light: NodePath = NodePath("Lamp%d" % which)
	var out: float = maxf(s, 0.0)
	var at: Vector2 = from + sails * out + Vector2(0.0, 2.5 * sin(s * 1.9 + which * 2.0))
	var big: float = 1.0 - 0.018 * out
	_place(page, ship, at, 1.6 * sin(s * 1.5 + which), big)
	_paint(page, ship, &"lost", lost)
	_paint(page, ship, &"t", s + which)
	_place(page, light, at + lamp * big, 0.0, glow * (1.0 + 0.04 * sin(s * 8.0 + which)))
	_paint(page, light, &"t", s)
	_paint(page, light, &"power", 0.75 - 0.35 * lost)


func _page(which: int) -> Node2D:
	return _stages[which].get_node(^"Page") as Node2D


func _paint(page: Node2D, piece: NodePath, key: StringName, value: Variant) -> void:
	var material_of: ShaderMaterial = (page.get_node(piece) as CanvasItem).material \
			as ShaderMaterial
	material_of.set_shader_parameter(key, value)


func _place(page: Node2D, piece: NodePath, at: Vector2, degrees: float,
		big: float = 1.0) -> void:
	var moved: Node2D = page.get_node(piece) as Node2D
	moved.position = at
	moved.rotation_degrees = degrees
	moved.scale = Vector2.ONE * big


# The camera: this many times closer, towards a painted spot, and slid along.
# It never looks past the edge of the picture.
func _look(page: Node2D, closer: float, spot: Vector2, slide: float = 0.0) -> void:
	var big: float = FIT * closer
	page.scale = Vector2.ONE * big
	var corner: Vector2 = spot * (FIT - big) + Vector2(slide, 0.0)
	page.position = corner.clamp(SHOWN - PAINTED * big, Vector2.ZERO)
