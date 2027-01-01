class_name WatchHouse
extends Node3D
## The Imperial Watch's house on the hill over the jetty: the watch room, a bunk room, the commander's
## cabin and a lookout deck, and the three who share them. Its [code]Marks[/code] are where people stand, sit and sleep, its
## [code]Ways[/code] how they get about. It is modelled by [code]tools/props/watch_house.py[/code];
## the boxes under [code]Solid[/code] carry feet and shadows.
##
## By itself it keeps the hour of whatever light the island has: First Voyage's round of the
## clock, or the last evening. [method set_hour] takes that over.

## Each time the signal lamp has said all of a pattern.
signal flashed(pattern: String)

const Leaf = preload("res://scripts/props/watch_door.gd")
## How long a dot is, in seconds. A dash is three, and so is the gap between letters.
const DOT: float = 0.26
## The lamps come on over this stretch of the evening's steps ([EveningLight]).
const LAMPS_FROM: float = 0.6
const LAMPS_TO: float = 2.6
## The room's own light, that comes from nowhere in particular, by day and by night.
const DAY: Color = Color(0.93, 0.89, 0.82)
const NIGHT: Color = Color(0.46, 0.44, 0.5)
const DAY_FILL: float = 0.62
const NIGHT_FILL: float = 0.34
## The stove by day, when the sun does most of the work, against the evening's.
const STOVE_BY_DAY: float = 0.55
## Lamplight in the lantern glass, lit and not.
const GLASS_LIT: float = 2.6
## The Watch takes its flag in at last light and puts it up again at dawn, by the clock. With no
## clock it comes in once the twins are sent to bed.
const COLOURS_UP: float = 330.0
const COLOURS_DOWN: float = 1260.0
const BEDTIME: Array[StringName] = [&"home_bedtime", &"home_sent_up", &"home_twins_asleep"]
## How long taking it in or putting it up takes, in seconds.
const COLOURS_SECONDS: float = 5.0
## How long before it looks again for a clock to keep, and how often it reads it.
const READS_EVERY: float = 0.25
const GROUP: StringName = &"watch_house"
## Nobody fits under these floors, down to this deep and this far past their edges, in metres:
## there's stone under the rooms, and no headroom under the near end of the deck.
const FOOTING: Dictionary[String, float] = {"Room": -3.0, "Cabin": -3.0, "Deck": -1.8}
const PAST: float = 0.45
const UNDER: float = -0.25

## Lights that burn once the lamps are lit.
@export var lamps: Array[Light3D] = []
## The glow round the lamps out of doors, which is what shows from the jetty.
@export var halos: Array[GeometryInstance3D] = []
@export var stove: Flicker
## Each room's own light: a probe that fills it.
@export var room_lights: Array[ReflectionProbe] = []
@export var pane_glass: ShaderMaterial
@export var lamp_glass: StandardMaterial3D
@export var signal_beam: SpotLight3D
@export var signal_lens: MeshInstance3D
@export var signal_glare: MeshInstance3D
## The signal lamp's shutter, a clack for each flash, in turn.
@export var shutters: Array[OptionalSound3D] = []
@export var flag_sound: OptionalSound3D
@export var flag: Node3D
@export var banner: ShaderMaterial
## What's chalked on the deck's slate once the Watch has reported the white arch, for good.
@export var slate_arch: Node3D

## How dark the sky is, 0 to 1, and how far the lamps are lit.
var dark: float = 0.6
var lit: float = 1.0
## The minute of the day it was last told.
var minute_shown: float = 1140.0
## What the signal lamp is saying, or nothing.
var saying: String = ""

var _told: bool = false
var _sky: VoyageSky
var _evening: EveningLight
var _wait: float = 0.0
var _looks: int = 0
var _full: Array[float] = []
var _stove_full: float = 1.0
var _is_lamp_on: bool = false
var _beats: Array[Vector2] = []
var _beat_left: float = 0.0
var _clacks: int = 0
## How far the flag is in, 0 flying to 1 put away.
var _flag_in: float = -1.0

@onready var door: Leaf = $Door
@onready var _marks: Node3D = $Marks


func _enter_tree() -> void:
	add_to_group(GROUP)


func _ready() -> void:
	for light: Light3D in lamps:
		var flicker: Flicker = light as Flicker
		_full.append(flicker.base_energy if flicker != null else light.light_energy)
	_stove_full = stove.base_energy
	_show_lamp(false)
	_show_hour()
	_mind_the_flag(INF)


func _process(delta: float) -> void:
	_keep_signalling(delta)
	_mind_the_flag(delta)
	slate_arch.visible = Game.dialogue.is_set(WatchSignal.SENT)
	_wait -= delta
	if _told or _wait > 0.0:
		return
	_wait = READS_EVERY
	_read_the_light()


## Where to stand somebody whose voyage was kept at [param point] (world): there, or outside on the
## terrace if the house has been built over it since.
static func clear_of(tree: SceneTree, point: Vector3) -> Vector3:
	var house: WatchHouse = tree.get_first_node_in_group(GROUP) as WatchHouse
	if house == null:
		return point
	for title: String in FOOTING:
		var room: RoomFloor = house.get_node("Floors/" + title) as RoomFloor
		var there: Vector3 = room.to_local(point)
		if absf(there.x) < room.size.x * 0.5 + PAST and there.y > FOOTING[title] \
				and absf(there.z) < room.size.z * 0.5 + PAST and there.y < UNDER:
			return house.mark(&"Terrace1").global_position
	return point


## The marker called [param title] in [code]Marks[/code], or null.
func mark(title: StringName) -> Marker3D:
	return _marks.get_node_or_null(NodePath(title)) as Marker3D


## Shows the house at [param minute] of the day, under a sky this [param night] (0 to 1). From then
## on it waits to be told.
func set_hour(minute: float, night: float) -> void:
	_told = true
	_show(minute, night, _lamps_at(minute, night))


## Holds the signal lamp's shutter open, or shuts it. Either way it stops what it was saying.
func set_lamp(on: bool) -> void:
	_beats.clear()
	saying = ""
	_show_lamp(on)


## Sends [param pattern] with the signal lamp: dots, dashes, and a space between letters.
## Anything still being sent gives way.
func flash(pattern: String) -> void:
	set_lamp(false)
	_beats = beats_of(pattern)
	if _beats.is_empty():
		return
	saying = pattern
	_next_beat()


## Whether the signal lamp is lit just now.
func is_lamp_on() -> bool:
	return _is_lamp_on


## Whether the flag should be flying now.
func are_colours_up() -> bool:
	if _told or is_instance_valid(_sky):
		return minute_shown >= COLOURS_UP and minute_shown < COLOURS_DOWN
	return not BEDTIME.any(Game.dialogue.is_set)


## What the lamp does for [param pattern], in turn: (1 lit or 0 dark, for how many seconds).
static func beats_of(pattern: String) -> Array[Vector2]:
	var beats: Array[Vector2] = []
	for letter: String in pattern:
		if letter == "." or letter == "-":
			beats.append(Vector2(1.0, DOT if letter == "." else DOT * 3.0))
			beats.append(Vector2(0.0, DOT))
		elif letter == " " and not beats.is_empty():
			beats[-1].y = DOT * 3.0
	return beats


func _mind_the_flag(delta: float) -> void:
	var aim: float = 0.0 if are_colours_up() else 1.0
	if is_equal_approx(_flag_in, aim):
		return
	# The first look at it finds it already up or down.
	_flag_in = aim if _flag_in < 0.0 else move_toward(_flag_in, aim, delta / COLOURS_SECONDS)
	flag.visible = _flag_in < 1.0
	banner.set_shader_parameter(&"gathered", smoothstep(0.0, 1.0, _flag_in))
	if flag_sound.stream == null:
		return
	if flag.visible and not flag_sound.playing:
		flag_sound.play()
	elif not flag.visible:
		flag_sound.stop()


func _keep_signalling(delta: float) -> void:
	if saying.is_empty():
		return
	_beat_left -= delta
	while _beat_left <= 0.0 and not saying.is_empty():
		_next_beat()


func _next_beat() -> void:
	if _beats.is_empty():
		var said: String = saying
		saying = ""
		_show_lamp(false)
		flashed.emit(said)
		return
	var beat: Vector2 = _beats.pop_front()
	_beat_left = maxf(_beat_left, -DOT) + beat.y if _beat_left < 0.0 else beat.y
	_show_lamp(beat.x > 0.5)


func _show_lamp(on: bool) -> void:
	if on and not _is_lamp_on:
		_clack()
	_is_lamp_on = on
	signal_beam.visible = on
	signal_glare.visible = on
	var lens: StandardMaterial3D = signal_lens.material_override as StandardMaterial3D
	lens.emission_energy_multiplier = 9.0 if on else 0.25 * lit


func _clack() -> void:
	if shutters.is_empty():
		return
	var shutter: OptionalSound3D = shutters[_clacks % shutters.size()]
	_clacks += 1
	if shutter.stream != null:
		shutter.play()


# The island's light: First Voyage's sky, if this is First Voyage, or else the last evening's.
func _read_the_light() -> void:
	if _sky == null and _looks < 20:
		_looks += 1
		_sky = _find_sky()
	if is_instance_valid(_sky):
		_show(_sky.minute_shown, _sky.dark, _sky.lamps)
		return
	if _evening == null:
		_evening = get_tree().get_first_node_in_group(EveningLight.GROUP) as EveningLight
	if _evening != null:
		_show(1080.0 + _evening.evening * 20.0 + _evening.night * 120.0, _evening.night,
				smoothstep(LAMPS_FROM, LAMPS_TO, _evening.evening))


func _find_sky() -> VoyageSky:
	var above: Node = get_parent()
	while above != null:
		var held: Variant = above.get(&"days")
		if held is VoyageDays:
			var days: VoyageDays = held
			return days.sky
		above = above.get_parent()
	return null


func _lamps_at(minute: float, night: float) -> float:
	var evening: float = smoothstep(1060.0, 1120.0, minute)
	var morning: float = 1.0 - smoothstep(380.0, 430.0, minute)
	return maxf(maxf(evening, morning), smoothstep(0.1, 0.5, night))


func _show(minute: float, night: float, lamps_lit: float) -> void:
	minute_shown = minute
	if is_equal_approx(dark, night) and is_equal_approx(lit, lamps_lit):
		return
	dark = night
	lit = lamps_lit
	_show_hour()


func _show_hour() -> void:
	for i: int in lamps.size():
		var flicker: Flicker = lamps[i] as Flicker
		if flicker != null:
			flicker.level = lit
		else:
			lamps[i].light_energy = _full[i] * lit
		lamps[i].visible = lit > 0.01
	for halo: GeometryInstance3D in halos:
		halo.transparency = 1.0 - lit
		halo.visible = lit > 0.01
	stove.base_energy = _stove_full * lerpf(STOVE_BY_DAY, 1.0, lit)
	pane_glass.set_shader_parameter(&"glow", lit)
	lamp_glass.emission_energy_multiplier = GLASS_LIT * lit
	var night: float = maxf(lit * 0.6, dark)
	for room: ReflectionProbe in room_lights:
		room.ambient_color = DAY.lerp(NIGHT, night)
		room.ambient_color_energy = lerpf(DAY_FILL, NIGHT_FILL, night)
	if not _is_lamp_on:
		_show_lamp(false)
