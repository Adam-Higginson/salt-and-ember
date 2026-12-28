class_name DayLamps
extends Node
## The lamps and lights [EveningLight] doesn't know about, kept in step with it round the clock:
## lanterns that were always lit, sunbeams that were always shining, and the smoke, which has a
## colour of its own and would glow in the dark. The windows of a house go dim once everybody
## in it is in and has had time to go to bed.

## Places whose lanterns are somebody else's to light.
const NOT_OURS: Array[String] = ["Island/Lamps", "Player", "NellsCottage", "Kitchen", "DayRowing",
	"Rowboat", "Hud3D", "Islanders", "Buoy"]
## Lights that are lamps without being a [Lantern].
const LAMPS: Array[NodePath] = [^"Island/Cottage4/DeliveryShelter/Lamp/LanternGlow",
	^"Promenade/Bakehouse/WindowLight", ^"ShrineWood/Hideout/Shelter/PaperGlow",
	^"Promenade/Fishmonger/Stall/ShelfLight"]
## A fire that burns all day, and what it throws in full sun, where it would only bleach the sand.
const FIRE: NodePath = ^"CoveShore/Fire/Glow"
const FIRE_BY_DAY: float = 0.12
## Lights that are the sun, or the sky through leaves.
const DAYLIGHT: Array[NodePath] = [^"ShrineWood/Glade/Sun", ^"ShrineWood/Lights/ThresholdFill",
	^"ShrineWood/Lights/DeepWoodFill", ^"ShrineWood/Lights/ClearingBounce",
	^"ShrineWood/Lights/ShrineRim", ^"ShrineWood/Lights/ShrineSun",
	^"ShrineWood/Lights/DeckWelcome", ^"ShrineWood/Light/StoneLight",
	^"ShrineWood/Light/BarkLight", ^"ShrineWood/Light/BendSun", ^"ShrineWood/Light/WoodFork",
	^"ShrineWood/Light/ClearingEntrance", ^"ShrineWood/Light/StoneFoot",
	^"AskTheBees/Patch/LastLight", ^"Promenade/Fishmonger/Stall/Joinery/Workroom/Daylight",
	^"Promenade/Fishmonger/Stall/Joinery/Workroom/Bounce"]
## What is left of them at night: moonlight, through the same leaves.
const MOONLIT: float = 0.1
const MOON: Color = Color(0.55, 0.68, 1.0)
const SMOKE_BY_NIGHT: Color = Color(0.2, 0.22, 0.38)
## Minutes of the clock a house stays lit once the last of them is in, and to dim.
const UP_FOR: float = 35.0
const DIMS_IN: float = 12.0
## A banked fire, behind the curtains.
const ASLEEP: float = 0.12
## Whose door is whose windows.
const HOUSES: Dictionary[StringName, NodePath] = {&"Garden": ^"Island/Cottage2",
	&"Porch": ^"Island/Cottage4", &"Field": ^"Island/Cottage5", &"Ridge": ^"Island/Cottage6",
	&"Jetty": ^"Island/JettyCottage"}
const LANTERN: PackedScene = preload("res://scenes/prototype/props/lantern.tscn")
const GLOWS: Array[StringName] = [&"window_glow", &"glow"]
## The mill's lamps are hung close to pale boards, and shout over whoever is crossing.
const BRIDGE: float = 0.6
const MILL_RUN: float = 0.45


## A light and how bright it is when it's all there.
class LightKept:
	var light: Light3D
	var energy: float
	var colour: Color


## One house's windows, on top of what the evening makes of them.
class House:
	var door: DayDoor
	var light: Light3D
	var panes: Array[StandardMaterial3D] = []
	var glass: Array[ShaderMaterial] = []
	## How long everybody has been in, in minutes of the clock.
	var quiet: float = 0.0
	var level: float = 1.0


var _sky: VoyageSky
var _village: VillageDay
var _clock: VoyageClock
var _lanterns: Array[Lantern] = []
var _lamps: Array[LightKept] = []
var _beams: Array[LightKept] = []
var _fires: Array[LightKept] = []
var _smoke: Array[ParticleProcessMaterial] = []
var _houses: Array[House] = []
var _bridge: Node3D
var _seen: float = -1.0
var _was_lit: float = -1.0
var _was_dark: float = -1.0


## Gives each house glass of its own, before anybody reads what it's made of: they share one
## pane between them, so none could go dark alone.
static func prepare(world: Node3D) -> void:
	for at: StringName in HOUSES:
		for node: Node in world.get_node(HOUSES[at]).find_children("*", "GeometryInstance3D",
				true, false):
			var shape: GeometryInstance3D = node as GeometryInstance3D
			if shape.material_override is ShaderMaterial:
				shape.material_override = shape.material_override.duplicate() as Material


func setup(world: Node3D, sky: VoyageSky, village: VillageDay, clock: VoyageClock) -> void:
	_sky = sky
	_village = village
	_clock = clock
	for node: Node in world.find_children("*", "Node3D", true, false):
		if node is Lantern and not _is_theirs(str(world.get_path_to(node))):
			_lanterns.append(node as Lantern)
			if world.get_node(^"MillRun").is_ancestor_of(node):
				(node as Lantern).shade(MILL_RUN)
		elif node is GPUParticles3D and node.name == &"Smoke":
			_take_smoke(node as GPUParticles3D)
	_hang_the_porch_light(village.get_node(^"Rest/HutPorchLight") as Node3D)
	_keep(world, LAMPS, _lamps)
	_keep(world, [FIRE], _fires)
	_keep(world, DAYLIGHT, _beams)
	for i: int in _beams.size():
		for child: Node in _beams[i].light.find_children("*", "Light3D", true, false):
			_beams.append(_as_kept(child as Light3D))
	for name_of: StringName in HOUSES:
		_houses.append(_house(world.get_node(HOUSES[name_of]) as Node3D,
				village.get_node("Doors/" + name_of) as DayDoor))
	_bridge = world.get_node_or_null(^"Island/MillBridge") as Node3D
	if _bridge != null:
		# It reads how late it is from where the evening ends, and a day has no end.
		_bridge.set_process(false)
	sky.evening.applied.connect(_dim_the_windows)
	show_now()


## Everything as the sky has it now.
func show_now() -> void:
	if not is_equal_approx(_was_lit, _sky.lamps):
		_was_lit = _sky.lamps
		for lantern: Lantern in _lanterns:
			lantern.set_lit(_sky.lamps > 0.02)
			lantern.set_glow(_sky.lamps)
		for lamp: LightKept in _lamps:
			lamp.light.light_energy = lamp.energy * _sky.lamps
		for fire: LightKept in _fires:
			fire.light.light_energy = fire.energy * lerpf(FIRE_BY_DAY, 1.0, _sky.lamps)
		for house: House in _houses:
			house.door.glow = clampf(_sky.lamps, 0.0, 1.0)
		_light_the_bridge(_sky.lamps)
	if not is_equal_approx(_was_dark, _sky.dark):
		_was_dark = _sky.dark
		for beam: LightKept in _beams:
			beam.light.light_energy = beam.energy * lerpf(1.0, MOONLIT, _sky.dark)
			beam.light.light_color = beam.colour.lerp(MOON, _sky.dark)
		for puffs: ParticleProcessMaterial in _smoke:
			puffs.color = Color.WHITE.lerp(SMOKE_BY_NIGHT, _sky.dark)


func _process(_delta: float) -> void:
	show_now()
	var passed: float = _clock.total - _seen
	_seen = _clock.total
	if passed <= 0.0:
		return
	for house: House in _houses:
		house.quiet = house.quiet + passed if _village.all_in(house.door) else 0.0
		# Jumped to in the small hours, they've been in bed for ages.
		if passed > UP_FOR and house.quiet > 0.0:
			house.quiet = UP_FOR + DIMS_IN
		house.level = lerpf(1.0, ASLEEP, clampf((house.quiet - UP_FOR) / DIMS_IN, 0.0, 1.0))


## How lit the windows behind [param door] are, 0 to 1 of what the hour makes them.
func windows_of(door: DayDoor) -> float:
	for house: House in _houses:
		if house.door == door:
			return house.level
	return 1.0


# The evening has just written every window afresh, so this never piles up.
func _dim_the_windows() -> void:
	for house: House in _houses:
		if house.level >= 1.0:
			continue
		if house.light != null:
			house.light.light_energy *= house.level
		for pane: StandardMaterial3D in house.panes:
			pane.emission_energy_multiplier *= house.level
		for glass: ShaderMaterial in house.glass:
			for glow: StringName in GLOWS:
				var set_to: Variant = glass.get_shader_parameter(glow)
				if set_to is float:
					var bright: float = set_to
					glass.set_shader_parameter(glow, bright * house.level)


func _light_the_bridge(level: float) -> void:
	if _bridge == null:
		return
	for side: String in ["East", "West"]:
		(_bridge.get_node(side + "/Light") as Flicker).level = level * BRIDGE
		(_bridge.get_node(side + "/Halo") as MeshInstance3D).transparency = 1.0 - level
	var paper: ShaderMaterial = (_bridge.get_node(^"East") as MeshInstance3D) \
			.get_active_material(0) as ShaderMaterial
	paper.set_shader_parameter(&"glow", level)
	(_bridge.get_node(^"Fireflies") as Node3D).visible = level > 0.45
	var cricket: SoundSpot = _bridge.get_node(^"Cricket") as SoundSpot
	cricket.automatic = level > 0.45
	if not cricket.automatic:
		cricket.stop()


# Its windows, with copies of its own: some houses share their glass with the next.
func _house(cottage: Node3D, door: DayDoor) -> House:
	var house: House = House.new()
	house.door = door
	house.light = cottage.get_node_or_null(^"WindowLight") as Light3D
	for node: Node in cottage.find_children("*", "GeometryInstance3D", true, false):
		var shape: GeometryInstance3D = node as GeometryInstance3D
		_add_look(house, shape.material_override)
		var mesh: MeshInstance3D = shape as MeshInstance3D
		if mesh != null:
			for i: int in mesh.get_surface_override_material_count():
				_add_look(house, mesh.get_surface_override_material(i))
	return house


func _add_look(house: House, look: Material) -> void:
	var glass: ShaderMaterial = look as ShaderMaterial
	var pane: StandardMaterial3D = look as StandardMaterial3D
	if glass != null and _glows(glass) and not house.glass.has(glass):
		house.glass.append(glass)
	elif pane != null and pane.emission_enabled and not house.panes.has(pane):
		house.panes.append(pane)


func _glows(look: ShaderMaterial) -> bool:
	for glow: StringName in GLOWS:
		if look.get_shader_parameter(glow) is float:
			return true
	return false


func _take_smoke(puffs: GPUParticles3D) -> void:
	var own: ParticleProcessMaterial = puffs.process_material as ParticleProcessMaterial
	if own != null:
		own = own.duplicate() as ParticleProcessMaterial
		puffs.process_material = own
		_smoke.append(own)


# By the way in at the hut, so the way back can be seen from the path. It goes where its mark is.
func _hang_the_porch_light(mark: Node3D) -> void:
	var lantern: Lantern = LANTERN.instantiate() as Lantern
	lantern.light_colour = Color("ffb34e")
	lantern.light_range = 6.0
	lantern.light_energy = 2.2
	lantern.casts_shadows = false
	mark.add_child(lantern)
	_lanterns.append(lantern)


func _keep(world: Node3D, paths: Array[NodePath], into: Array[LightKept]) -> void:
	for path: NodePath in paths:
		var light: Light3D = world.get_node_or_null(path) as Light3D
		if light != null:
			into.append(_as_kept(light))


func _as_kept(light: Light3D) -> LightKept:
	var kept: LightKept = LightKept.new()
	kept.light = light
	kept.energy = light.light_energy
	kept.colour = light.light_color
	return kept


func _is_theirs(path: String) -> bool:
	for place: String in NOT_OURS:
		if path == place or path.begins_with(place + "/"):
			return true
	return false
