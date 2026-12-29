class_name VoyageSky
extends Node
## First Voyage's light, all the way round the clock: the island, the sea, the reef under it and
## the horizon, from one [SkyDay]. It owns no lights. It hands the island's own [EveningLight] a
## day's worth of looks and moves it along them, and does the same for the reef's [ReefOptics].
##
## Call [method prepare] before the island is in the tree, [method setup] after.

const DAY: SkyDay = preload("res://data/first_voyage/days/sky_day.tres")
## What of a [ReefLook] eases from hour to hour.
const REEF_PARTS: Array[StringName] = [&"swell", &"soak", &"murk", &"water_glow", &"daylight",
	&"sunlight", &"bed_light", &"from_air", &"caustics", &"shafts", &"sky_glow", &"eyes_open",
	&"reef_shows"]
## The keys that say where the light comes from.
const TURNS: Array[String] = ["sun:rotation", "sky_sun:rotation"]
## Light comes into the water no flatter than this, as a share of straight down.
const LOWEST_SUN: float = 0.14

## Real seconds between one touch of the brush and the next. Each has the sky baked again for
## the light it throws, and the sun moves a twentieth of a degree.
var brush_seconds: float = 0.25
## How dark it is, 0 by day and 1 at night.
var dark: float = 0.0
## How far the lamps are lit, 0 to 1.
var lamps: float = 0.0
## The minute of the day it is showing.
var minute_shown: float = 0.0
var evening: EveningLight

var _world: ReefWaters
var _storm: IslandStorm
var _reef: ReefLook = ReefLook.new()
var _far: Array[GeometryInstance3D] = []
var _far_was: PackedFloat32Array = PackedFloat32Array()
var _since: float = INF


## Gives [param world] the whole day's looks before it reads its own dusk. Must be called
## before the island goes into the tree, or it won't know what to put back.
static func prepare(world: ReefWaters) -> void:
	DayLamps.prepare(world)
	DayLife.prepare(world)
	var light: EveningLight = world.get_node(^"EveningLight") as EveningLight
	light.looks = looks_of(DAY)
	light.start_step = 0
	light.follow_errand = false
	# Its keys walk the last evening. Here they would fight the clock.
	light.debug_keys = false


## A day as [EveningLight] wants it: a list it can move along. Where the light turns (see
## [member SkyHour.turns_after]) there are two of the one look, facing either way. The first
## is on the end as well, to run into.
static func looks_of(day: SkyDay) -> Array[EveningLook]:
	var looks: Array[EveningLook] = []
	for i: int in day.hours.size():
		var here: SkyHour = day.hours[i]
		looks.append(here.land)
		if here.turns_after:
			var next: EveningLook = day.hours[(i + 1) % day.hours.size()].land
			var turned: EveningLook = here.land.duplicate(true) as EveningLook
			for key: String in TURNS:
				turned.values[key] = next.values[key]
			looks.append(turned)
	looks.append(day.hours[0].land)
	return looks


func setup(world: ReefWaters) -> void:
	_world = world
	evening = world.get_node(^"EveningLight") as EveningLight
	_storm = world.get_node(^"IslandStorm") as IslandStorm
	# The reef put one hour on as it woke, with its own looks. The day has the say from now on.
	evening.looks = looks_of(DAY)
	for dial: StringName in IslandStorm.DIALS:
		_storm.ease_dial(dial, 0.0)
	for far: Node3D in _storm.far_things:
		if far == null:
			continue
		for found: Node in far.find_children("*", "GeometryInstance3D", true, false):
			_far.append(found as GeometryInstance3D)
			_far_was.append((found as GeometryInstance3D).transparency)
	_reef.spray_own_colours = true
	_world.optics.look = _reef


## Shows [param minute] of the day, now and then rather than every frame. [param at_once] for
## a time jumped to.
func show_time(minute: float, delta: float, at_once: bool = false) -> void:
	_since += delta
	if not at_once and _since < brush_seconds:
		return
	_since = 0.0
	minute_shown = minute
	var where: Vector2 = DAY.at(minute)
	var from: int = int(where.x)
	var here: SkyHour = DAY.hours[from]
	var next: SkyHour = DAY.hours[(from + 1) % DAY.hours.size()]
	dark = lerpf(here.dark, next.dark, where.y)
	lamps = lerpf(here.land.lamps, next.land.lamps, where.y)
	evening.evening = float(_step_of(from)) + where.y
	_show_the_water(here.water, next.water, where.y)
	_world.set_horizon(lerpf(1.0, _storm.night_horizon, dark), 0.0)
	for i: int in _far.size():
		if is_instance_valid(_far[i]):
			_far[i].transparency = lerpf(_far_was[i], 1.0, dark * 0.85)


## Towards the sun, or the moon, in the sky.
func towards_light() -> Vector3:
	return evening.sky_sun.global_basis.z


# Where hour [param index] is in the evening's list, past the turns before it. The stretch
# after a turn starts from the second of its two.
func _step_of(index: int) -> int:
	var step: int = index
	for i: int in index + 1:
		if DAY.hours[i].turns_after:
			step += 1
	return step


func _show_the_water(from: ReefLook, to: ReefLook, along: float) -> void:
	for part: StringName in REEF_PARTS:
		_reef.set(part, EveningLight.blend(from.get(part), to.get(part), along))
	var sun: Vector3 = towards_light()
	sun.y = maxf(sun.y, LOWEST_SUN)
	_reef.sun_towards = sun.normalized()
	_world.optics.refresh()
	_world.show_swell()
