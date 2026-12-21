@tool
class_name WorldLooks
extends RefCounted
## Which looks a location has, read from its own systems: its sky (any
## location with a WorldEnvironment), its evening ([EveningLight]), its time
## of day at sea ([TimeOfDay]), its weather ([Weather]) and the home island's
## night and storm ([IslandStorm]). Also where each look's parts are, for the
## preview.

const EVENING_LIGHT: String = "evening_light.gd"
const TIME_OF_DAY: String = "time_of_day.gd"
const WEATHER_SCRIPT: String = "weather.gd"
const PAINTED_LOOK: String = "painted_look.gd"
const ISLAND_STORM: String = "island_storm.gd"

## The times of day offered: [code][id, title, dawn, clear][/code].
const TIMES: Array[Array] = [
	["night", "Storm at night", 0.0, 0.0],
	["dawn", "Misty morning", 1.0, 0.0],
	["clear", "Clear day", 1.0, 1.0],
]
## The home island's nights offered: [code][id, title, night, rain, fog][/code]
## (#747). The first is the island as built.
const STORMS: Array[Array] = [
	["dusk", "Dusk, dry and clear", 0.0, 0.0, 0.0],
	["night", "Night", 1.0, 0.0, 0.0],
	["rain", "Night, pouring", 1.0, 0.9, 0.0],
	["fog_coming", "Night, the fog rolling in", 1.0, 0.6, 0.5],
	["beacon_out", "The beacon out: storm and fog", 1.0, 0.9, 1.0],
]
## The rains offered: [code][id, title, how hard][/code]. The harder two are
## [TimeOfDay]'s own night and dawn rain.
const RAINS: Array[Array] = [
	["dry", "Dry", 0.0],
	["drizzle", "Drizzle", 0.15],
	["downpour", "Downpour", 0.8],
]


## The looks [param root] can be shown in, grouped in [WorldLook]'s order.
## [param skies] are the paths of the environments to offer.
static func for_scene(root: Node, skies: PackedStringArray) -> Array[WorldLook]:
	var found: Array[WorldLook] = []
	if root == null:
		return found
	var world: WorldEnvironment = world_of(root)
	if world != null:
		for path: String in skies:
			var environment: Environment = load(path) as Environment
			if environment == null:
				continue
			var sky: WorldLook = WorldLook.make("sky:" + path.get_file().get_basename(),
					WorkspaceNames.words(path.get_file().get_basename()), WorldLook.SKY)
			sky.environment = environment
			sky.change(world, &"environment", environment)
			found.append(sky)
	found.append_array(_evenings(root))
	found.append_array(_times(root, world))
	found.append_array(_rains(root))
	found.append_array(_storms(root))
	return found


## The first node below [param root] (itself included) whose script's file is
## named [param script_file], or null.
static func find_script(root: Node, script_file: String) -> Node:
	# Read along the list as it grows: taking from its front is slow in a
	# location with thousands of nodes.
	var waiting: Array[Node] = [root]
	var at: int = 0
	while at < waiting.size():
		var node: Node = waiting[at]
		at += 1
		var attached: Variant = node.get_script()
		if attached is Script:
			var script: Script = attached
			if script.resource_path.get_file() == script_file:
				return node
		waiting.append_array(node.get_children())
	return null


## The node [param holder]'s exported [param property] names. The editor's
## stand-in scripts hold some as paths.
static func node_of(holder: Node, property: StringName) -> Node:
	if holder == null:
		return null
	var value: Variant = holder.get(property)
	if value is Node:
		var node: Node = value
		return node
	if value is NodePath:
		var path: NodePath = value
		return holder.get_node_or_null(path)
	return null


static func world_of(root: Node) -> WorldEnvironment:
	if root == null:
		return null
	if root is WorldEnvironment:
		return root as WorldEnvironment
	var found: Array[Node] = root.find_children("*", "WorldEnvironment", true, false)
	return found[0] as WorldEnvironment if not found.is_empty() else null


## Where each part a look's keys name is in [param root]: [code]env[/code]
## (the Environment), [code]sun[/code], [code]fill[/code], [code]sky_sun[/code]
## and [code]moon[/code] (lights) and [code]water[/code] (the sea's material).
## A part the location has none of is left out.
static func parts(root: Node) -> Dictionary[String, Object]:
	var found: Dictionary[String, Object] = {}
	if root == null:
		return found
	var evening: Node = find_script(root, EVENING_LIGHT)
	var time: Node = find_script(root, TIME_OF_DAY)
	var world: WorldEnvironment = world_of(root)
	for holder: Node in [evening, time]:
		var own: WorldEnvironment = node_of(holder, &"world") as WorldEnvironment
		if own != null:
			world = own
	if world != null and world.environment != null:
		found["env"] = world.environment
	for part: String in ["sun", "fill", "sky_sun"]:
		var light: DirectionalLight3D = node_of(evening, StringName(part)) as DirectionalLight3D
		if light != null:
			found[part] = light
	var moon: DirectionalLight3D = node_of(time, &"moon") as DirectionalLight3D
	if moon != null:
		found["moon"] = moon
	if not found.has("sun"):
		var named: Node = root.find_child("Sun", true, false)
		if named is DirectionalLight3D:
			found["sun"] = named
	var water: Material = _water(root, evening)
	if water != null:
		found["water"] = water
	return found


## The location's [PaintedLook], or null.
static func painted_of(root: Node) -> Node:
	return find_script(root, PAINTED_LOOK) if root != null else null


static func _water(root: Node, evening: Node) -> Material:
	var sea: GeometryInstance3D = node_of(evening, &"sea") as GeometryInstance3D
	if sea == null:
		sea = find_script(root, "sea.gd") as GeometryInstance3D
	return sea.material_override if sea != null else null


static func _evenings(root: Node) -> Array[WorldLook]:
	var found: Array[WorldLook] = []
	var evening: Node = find_script(root, EVENING_LIGHT)
	if evening == null:
		return found
	var value: Variant = evening.get(&"looks")
	if not value is Array:
		return found
	var looks: Array = value
	var step: int = 0
	for each: Variant in looks:
		if not each is Resource:
			step += 1
			continue
		var resource: Resource = each
		var label: String = str(resource.get(&"label"))
		var look: WorldLook = WorldLook.make("evening:%d" % step, WorkspaceNames.words(label),
				WorldLook.EVENING)
		var values: Variant = resource.get(&"values")
		if values is Dictionary:
			var table: Dictionary = values
			for key: String in table:
				look.values[key] = table[key]
		look.note = "Lamps and windows show when you play."
		look.change(evening, &"start_step", step)
		found.append(look)
		step += 1
	var dusk: WorldLook = WorldLook.make("evening:dusk", "Dusk, as built", WorldLook.EVENING)
	dusk.change(evening, &"start_step", looks.size())
	found.append(dusk)
	return found


static func _times(root: Node, world: WorldEnvironment) -> Array[WorldLook]:
	var found: Array[WorldLook] = []
	var time: Node = find_script(root, TIME_OF_DAY)
	if time == null:
		return found
	var night_rain: float = _number(time, &"night_rain", 0.8)
	var dawn_rain: float = _number(time, &"dawn_rain", 0.15)
	for each: Array in TIMES:
		var id: String = each[0]
		var title: String = each[1]
		var dawn: float = each[2]
		var clear: float = each[3]
		var look: WorldLook = WorldLook.make("time:" + id, title, WorldLook.TIME)
		look.values = SeaLight.values(dawn, clear, night_rain, dawn_rain)
		var holder: WorldEnvironment = node_of(time, &"world") as WorldEnvironment
		var environment: Environment = holder.environment if holder != null else null
		if environment == null and world != null:
			environment = world.environment
		if environment != null:
			var grade: GradientTexture1D = (environment.adjustment_color_correction
					as GradientTexture1D)
			if grade != null and grade.gradient != null:
				look.values["grade:colors"] = SeaLight.grade_colours(
						grade.gradient.offsets, grade.gradient.colors, clear)
		look.note = "Rain and the moving sea show when you play."
		look.change(time, &"dawn", dawn)
		look.change(time, &"clear", clear)
		found.append(look)
	return found


static func _rains(root: Node) -> Array[WorldLook]:
	var found: Array[WorldLook] = []
	var weather: Node = find_script(root, WEATHER_SCRIPT)
	# The island's storm sets its own rain: its looks say how hard.
	if weather == null or find_script(root, ISLAND_STORM) != null:
		return found
	var time: Node = find_script(root, TIME_OF_DAY)
	var clear: float = _number(time, &"clear", 0.0) if time != null else 0.0
	for each: Array in RAINS:
		var id: String = each[0]
		var title: String = each[1]
		var rain: float = each[2]
		var look: WorldLook = WorldLook.make("weather:" + id, title, WorldLook.WEATHER)
		# The time of day eases the rain off as it clears ([SeaLight]).
		var falls: float = SeaLight.number_of(rain, rain, 0.0, 0.0, clear)
		look.values["weather:intensity"] = falls
		look.note = "The preview shows wet surfaces; falling rain shows when you play."
		if rain > 0.0 and is_zero_approx(falls):
			look.blocked = true
			look.note = "A clear day has no rain. Apply another time of day first."
		elif falls < rain:
			look.note = "The sky is partly clear, so less rain falls."
		if time != null:
			# The time of day sets the rain, so its rains are what change.
			look.change(time, &"night_rain", rain)
			look.change(time, &"dawn_rain", rain)
		else:
			look.change(weather, &"intensity", rain)
		found.append(look)
	return found


static func _storms(root: Node) -> Array[WorldLook]:
	var found: Array[WorldLook] = []
	var storm: Node = find_script(root, ISLAND_STORM)
	if storm == null:
		return found
	var dark: Dictionary = {}
	var evening: Node = node_of(storm, &"evening")
	var night_look: Variant = evening.get(&"night_look") if evening != null else null
	if night_look is Resource:
		var resource: Resource = night_look
		var values: Variant = resource.get(&"values")
		if values is Dictionary:
			dark = values
	for each: Array in STORMS:
		var id: String = each[0]
		var title: String = each[1]
		var night: float = each[2]
		var look: WorldLook = WorldLook.make("storm:" + id, title, WorldLook.WEATHER)
		# The preview shows the night's light; it is all or nothing here.
		if night > 0.0:
			for key: String in dark:
				look.values[key] = dark[key]
		look.note = "The preview shows the light; rain, fog and lamps show when you play."
		look.change(storm, &"night", night)
		look.change(storm, &"rain", each[3])
		look.change(storm, &"fog", each[4])
		found.append(look)
	return found


static func _number(node: Node, property: StringName, fallback: float) -> float:
	var value: Variant = node.get(property)
	if value is float:
		var number: float = value
		return number
	return fallback
