class_name EveningLight
extends Node
## The home island's last evening (#298): the light steps down from a golden
## sunset to dusk as the errand goes on, never on a clock. Each step eases
## over a few seconds: the sun sinks and reddens, the sky, fog and grade
## darken, the sea mirrors it, and at the last step the lamps come on up the
## path and the windows glow.
##
## Driven by one number, [member evening]: 0 is the first of [member looks]
## and [method dusk_step] (one past the last look) is dusk. Dusk isn't a
## file: it is the scene as built, read when the scene starts, and put back
## value for value when the evening gets there, so the row out, the buoy and
## the break look exactly as they always have. Earlier steps are
## [EveningLook]s holding only what they change.
##
## It follows the errand (#297): each thing done moves it on a step, in
## whatever order ([member step_flags], [method step_for]). [method step_to]
## moves it on by hand.
## Getting into the boat always brings dusk. In a debug build the [ and ]
## keys step it back and forth.
##
## Past dusk there is [member night] (#747): 0 is dusk as built and 1 the
## [member night_look], full dark with the lamps still burning. Nothing on the
## last evening sets it, so the evening stops at dusk; a scene that wants the
## night asks for it ([IslandStorm]). It only shows once the evening is at
## dusk.

## Emitted when the evening has eased all the way to a step.
signal step_reached(step: int)
## Emitted each time the evening has written its look into the scene, so
## whatever lays its own changes over the look ([IslandStorm]'s overcast)
## can lay them again.
signal applied

## The steps, in order. The errand pushes each after its beat (#297).
## Of the fish, the herbs and the chain, in any order:
const LAMPLIT: EveningLook = preload("res://data/art/evening/lamplit.tres")
const SUNSET: int = 0 ## The start, on the jetty: a golden sun about 14 degrees up.
const LOW_SUN: int = 1 ## The first of the three done.
const SINKING: int = 2 ## The second: a few windows lit.
const LAST_LIGHT: int = 3 ## The third.
const DUSK: int = 4 ## The sundown bells: the lamps come on. As home waters is built.

## The group this node is in, so the errand can find it.
const GROUP: StringName = &"evening_light"
## The parts a look's keys can name (see [EveningLook]).
const PARTS: PackedStringArray = ["sun", "fill", "sky_sun", "env", "sky", "water", "grade"]
## The uniforms a window-glow shader is dimmed by: the Meshy glass's
## (meshy_prop.gdshader) and a window pane's (window_pane.gdshader, #306).
const WINDOW_GLOWS: Array[StringName] = [&"window_glow", &"glow"]
## The shader parameters that point at the sun, which follow [member sky_sun].
const SUN_PARAMETERS: PackedStringArray = ["sky_sun_direction", "sun_direction"]

## The looks before dusk, in order: [constant SUNSET] first.
@export var looks: Array[EveningLook] = []
## How long one step takes to ease, in seconds.
@export var step_seconds: float = 6.0
## Where the evening starts: a step, or -1 for [constant SUNSET] when the
## game starts on the jetty (the title and the walk) and dusk otherwise.
@export var start_step: int = -1
## Whether the evening follows the errand's progress.
@export var follow_errand: bool = true
## The flags it follows: the light steps with how many of them are set, in
## whatever order. Each is one thing done on the last evening (#465).
@export var step_flags: Array[StringName] = [
	&"home_asked", &"home_fish", &"home_herbs", &"home_chain", &"home_bells",
]
## Whether [ and ] step the evening in a debug build (until #297 drives it).
@export var debug_keys: bool = true
## Full dark, past dusk (#747): what [member night] eases towards. Its lamps
## and windows are ignored: at night they burn as at dusk.
@export var night_look: EveningLook

@export_group("The scene")
@export var world: WorldEnvironment
## The warm key light on the island.
@export var sun: DirectionalLight3D
## The cool fill from the other side.
@export var fill: DirectionalLight3D
## The sun the sky paints. The sea, its spray and the wake follow its turn.
@export var sky_sun: DirectionalLight3D
## The sea, whose material mirrors the sky.
@export var sea: GeometryInstance3D
## Nodes whose materials have a sun direction to keep with the sky's sun:
## the spray and the wake.
@export var sun_followers: Array[Node] = []
## The node the lamp posts are under. Every lantern under it lights, lowest
## first, so they come on from the jetty up the path; lamps added or moved
## later are found by themselves.
@export var lamps_root: Node3D
## The cottages whose windows glow.
@export var cottages: Array[Node3D] = []
## The walk ashore: whether the game starts on the jetty, and when you get in
## the boat.
@export var walk: HomeWalk
@export_group("")

## How much of the lamps' rise each lamp takes to fade up: lower lights them
## more one at a time.
@export_range(0.05, 1.0) var lamp_spread: float = 0.3
## The colour of a window pane with no light behind it, in daylight.
@export var unlit_pane: Color = Color(0.2, 0.16, 0.15)
## How much wider a lamp's halo spreads as the fog front reaches it, before
## the fog drowns it (#747): 1 doubles it.
@export_range(0.0, 4.0) var halo_bloom: float = 1.4

## Where the evening is now: 0 [constant SUNSET] up to [method dusk_step].
## Setting it shows that light at once; [method step_to] eases there.
var evening: float = 0.0:
	set(value):
		evening = clampf(value, 0.0, float(dusk_step()))
		if _captured:
			_apply()

## The step being eased to (or reached).
var target: int = 0

## How far past dusk it is: 0 dusk as built, 1 [member night_look]. Shows only
## at dusk. Setting it shows that light at once.
var night: float = 0.0:
	set(value):
		night = clampf(value, 0.0, 1.0)
		if _captured:
			_apply()

## Dusk as the scene has it: "<part>:<property>" to value.
var _dusk: Dictionary[String, Variant] = {}
## Every lit thing's own state at dusk, put back exactly at dusk.
var _lanterns: Array[Lantern] = []
var _lantern_lit: Array[bool] = []
var _halos: Array[GeometryInstance3D] = []
var _halo_transparency: Array[float] = []
var _halo_scale: Array[Vector3] = []
## The fog front drowning the lamps (#747): where it comes from, how far from
## there it has reached (-INF none) and how deep over a lamp it drowns it.
var _fog_origin: Vector3 = Vector3.ZERO
var _fog_front: float = -INF
var _fog_depth: float = 1.0
# The lamps' level as last lit, so the fog can drown them without the whole
# look being written again.
var _lamps_level: float = 1.0
var _windows_level: float = 1.0
var _blackout_origin: Vector3
var _blackout_front: float = -INF
# What the evening last wrote to each key of its look.
var _written: Dictionary[String, Variant] = {}
var _windows: Array[CottageWindows] = []
## Materials with a sun direction, and their direction at dusk.
var _sun_materials: Array[ShaderMaterial] = []
var _sun_parameters: PackedStringArray = []
var _sun_at_dusk: Array[Vector3] = []
var _sky_sun_at_dusk: Vector3 = Vector3.FORWARD
var _captured: bool = false
var _tween: Tween = null


## One cottage's lit windows and their light, dimmed with copies of the
## shared glow so each cottage can come on by itself.
class CottageWindows:
	var cottage: Node3D
	## Panes drawn with an emissive StandardMaterial3D (the greybox glow):
	## swapped for [member dimmed], this cottage's own copy.
	var panes: Array[GeometryInstance3D] = []
	var glow: StandardMaterial3D = null
	var dimmed: StandardMaterial3D = null
	## Shader materials with a glow uniform (the Meshy glass's window_glow,
	## a pane's glow, #306): the uniform is scaled in place and put back.
	var shaders: Array[ShaderMaterial] = []
	var shader_parameters: Array[StringName] = []
	var shader_levels: Array[float] = []
	var light: OmniLight3D = null
	var light_energy: float = 0.0
	var light_visible: bool = true


func _ready() -> void:
	add_to_group(GROUP)
	_capture()
	if walk != null:
		Game.dialogue.restored.connect(_restore_walk_home)
		if Game.dialogue.is_set(&"home_bedtime"):
			_restore_walk_home.call_deferred()
	var first: int = start_step
	if first < 0:
		first = SUNSET if walk != null and walk.walks else dusk_step()
	var on_the_jetty: bool = start_step < 0 and first == SUNSET
	if follow_errand and on_the_jetty:
		# A restored voyage comes back with some of the round already done.
		snap_to(errand_step())
	else:
		snap_to(first)
	if follow_errand:
		_listen_to_the_errand()
	Kept.join(self)


func _exit_tree() -> void:
	if Game.dialogue.flag_changed.is_connected(_on_flag_changed):
		Game.dialogue.flag_changed.disconnect(_on_flag_changed)
	# The sky, the sea and the spray share their materials with every scene
	# that loads them: leave them as they were.
	if _captured:
		_kill_tween()
		_restore_dusk()


func _process(_delta: float) -> void:
	if walk != null and walk.phase == HomeWalk.Phase.BOARDING and target < dusk_step():
		step_to(dusk_step(), walk.boarding_seconds)


func _unhandled_input(event: InputEvent) -> void:
	if not debug_keys or not OS.is_debug_build():
		return
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode == KEY_BRACKETRIGHT:
		step_to(mini(target + 1, dusk_step()))
	elif key.keycode == KEY_BRACKETLEFT:
		snap_to(maxi(target - 1, 0))
	else:
		return
	print("Evening: step %d (%s)" % [target, step_name(target)])
	get_viewport().set_input_as_handled()


## The last step: dusk, as home waters is built.
func dusk_step() -> int:
	return looks.size()


## The step for [param steps_done] of [member step_flags] (your twin asking,
## then the fish, the herbs and the chain in any order, then the bells; the
## stew and the boat come after the last step, so they stay at dusk).
static func step_for(steps_done: int) -> int:
	return clampi(steps_done - 1, SUNSET, DUSK)


## The step the errand is at now: how many of [member step_flags] are set.
func errand_step() -> int:
	# The first watch starts under the film's low sun. Rolling the sky
	# back to the earlier errand would also put the lamps out again.
	if Game.dialogue.is_set(&"home_first_watch"):
		return dusk_step()
	return step_for(_steps_done())


## Whether it's dusk now (the lamps lit, the light as built).
func is_dusk() -> bool:
	return evening >= float(dusk_step())


## Whether the light is still easing to a step.
func is_easing() -> bool:
	return _tween != null and _tween.is_valid() and _tween.is_running()


## A step's name, for captions and debug output.
func step_name(step: int) -> String:
	if step >= dusk_step():
		return "dusk"
	return looks[step].label if step >= 0 and not looks[step].label.is_empty() else str(step)


## Every step's name, [constant SUNSET] first and dusk last. What a script
## may write after [code]@evening[/code].
func step_names() -> PackedStringArray:
	var names: PackedStringArray = PackedStringArray()
	for step: int in dusk_step() + 1:
		names.append(step_name(step))
	return names


## The step called [param wanted_name] (see [method step_name]), or -1 if no
## step is. Case and surrounding space don't matter.
func step_named(wanted_name: String) -> int:
	var wanted: String = wanted_name.strip_edges().to_lower()
	for step: int in dusk_step() + 1:
		if step_name(step).to_lower() == wanted:
			return step
	return -1


## Eases the light on to [param step] over [param seconds] (by default
## [member step_seconds]). The evening only goes forward: an earlier step
## does nothing.
func step_to(step: int, seconds: float = -1.0) -> void:
	step = clampi(step, 0, dusk_step())
	if step <= target:
		return
	ease_to(step, seconds)


## Eases the light to [param step] over [param seconds] (by default
## [member step_seconds]), forward or back. The evening itself only goes
## forward ([method step_to]); this is for a cutscene handing the island back
## to the errand's own light, which can be earlier than the one it played in.
func ease_to(step: int, seconds: float = -1.0) -> void:
	step = clampi(step, 0, dusk_step())
	target = step
	_kill_tween()
	var time: float = step_seconds if seconds < 0.0 else seconds
	if time <= 0.0:
		snap_to(step)
		return
	_tween = create_tween()
	_tween.tween_property(self, ^"evening", float(step), time) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_callback(_reached.bind(step))


## Shows [param step]'s light at once, forward or back (the start, the debug
## keys and capture sheets).
func snap_to(step: int) -> void:
	_kill_tween()
	target = clampi(step, 0, dusk_step())
	evening = float(target)
	_reached(target)


## [param from] blended towards [param to] by [param t]: numbers, colours,
## vectors and colour lists. Anything else jumps at halfway.
static func blend(from: Variant, to: Variant, t: float) -> Variant:
	# A look file writes 3.0 as 3: numbers of either kind blend as numbers.
	var numbers: Array[int] = [TYPE_INT, TYPE_FLOAT]
	if numbers.has(typeof(from)) and numbers.has(typeof(to)):
		var x: float = from
		var y: float = to
		return lerpf(x, y, t)
	if typeof(from) != typeof(to):
		return to if t >= 0.5 else from
	match typeof(from):
		TYPE_FLOAT, TYPE_INT:
			var a: float = from
			var b: float = to
			return lerpf(a, b, t)
		TYPE_COLOR:
			var a: Color = from
			var b: Color = to
			return a.lerp(b, t)
		TYPE_VECTOR3:
			var a: Vector3 = from
			var b: Vector3 = to
			return a.lerp(b, t)
		TYPE_PACKED_COLOR_ARRAY:
			var a: PackedColorArray = from
			var b: PackedColorArray = to
			if a.size() != b.size():
				return to if t >= 0.5 else from
			var out: PackedColorArray = PackedColorArray()
			for i: int in a.size():
				out.append(a[i].lerp(b[i], t))
			return out
	return to if t >= 0.5 else from


## How lit lamp [param index] of [param count] is when the lamps as a whole
## are [param level] lit: each fades up in its turn over [param spread] of the
## rise, the first at 0 and the last finishing at 1.
static func lamp_level(level: float, index: int, count: int, spread: float) -> float:
	if count <= 1:
		return clampf(level, 0.0, 1.0)
	var start: float = (1.0 - spread) * float(index) / float(count - 1)
	return smoothstep(start, start + spread, level)


## The failure runs ahead of the fog. Keep it separate from mist density
## so the next evening update cannot relight a street the twins just lost.
func blackout(origin: Vector3, front: float) -> void:
	_blackout_origin = origin
	_blackout_front = front
	if _captured:
		_light_lamps(_lamps_level)
		_light_windows(_windows_level)


func power_at(point: Vector3) -> float:
	if _blackout_front == -INF:
		return 1.0
	var offset: Vector3 = point - _blackout_origin
	var distance: float = Vector2(offset.x, offset.z).length()
	return 1.0 - smoothstep(distance, distance + 1.25, _blackout_front)


## How drowned a lamp [param distance] from where a fog front came from is,
## once the front has come [param front] from there: 0 while it is still
## ahead of the lamp, 1 once the fog over it is [param depth] deep.
static func drowning(distance: float, front: float, depth: float) -> float:
	return clampf((front - distance) / maxf(depth, 0.001), 0.0, 1.0)


## A fog front coming in from [param origin] has reached [param front] metres
## from it, and drowns each lamp it passes: the nearest to where it came from
## first (#747). Its halo blooms as the fog reaches it, then the lamp fades
## out. A [param front] of -INF drowns nothing, and gives every lamp back.
func drown_lamps(origin: Vector3, front: float, depth: float) -> void:
	_fog_origin = origin
	_fog_front = front
	_fog_depth = depth
	if not _captured:
		return
	if front == -INF:
		# Every lamp given back exactly as the evening has it.
		_apply()
	else:
		_light_lamps(_lamps_level)


## How drowned lamp [param index] of [method lanterns] is now, 0 to 1.
func drowned(index: int) -> float:
	if _fog_front == -INF or index < 0 or index >= _lanterns.size():
		return 0.0
	var at: Vector3 = _lanterns[index].global_position
	var distance: float = Vector2(at.x - _fog_origin.x, at.z - _fog_origin.z).length()
	return drowning(distance, _fog_front, _fog_depth)


## What the evening last wrote to [param key] of its look (null if it hasn't
## written it).
func written(key: String) -> Variant:
	return _written.get(key)


## The value of [param key] the scene had at dusk.
func dusk_value(key: String) -> Variant:
	return _dusk.get(key)


## The value of [param key] in the scene now.
func value_now(key: String) -> Variant:
	return _read(key)


## Every "<part>:<property>" any look changes.
func keys() -> PackedStringArray:
	return PackedStringArray(_dusk.keys())


## The lanterns this lights, in order.
func lanterns() -> Array[Lantern]:
	return _lanterns


func _listen_to_the_errand() -> void:
	Game.dialogue.flag_changed.connect(_on_flag_changed)


func _on_flag_changed(flag: StringName, _value: int) -> void:
	if flag in step_flags:
		step_to(errand_step())


func _steps_done() -> int:
	var done: int = 0
	for flag: StringName in step_flags:
		if Game.dialogue.is_set(flag):
			done += 1
	return done


func _reached(step: int) -> void:
	step_reached.emit(step)


func _kill_tween() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null


# --- Dusk, read from the scene ---

func _capture() -> void:
	var all_looks: Array[EveningLook] = looks.duplicate()
	if night_look != null:
		all_looks.append(night_look)
	for look: EveningLook in all_looks:
		learn(look)
	_capture_sun_materials()
	_capture_lamps()
	_capture_windows()
	_captured = true


## Remembers how everything [param look] changes was built, so a look that comes along after the
## scene has started is shown whole, and put back whole when the scene goes.
func learn(look: EveningLook) -> void:
	for key: String in look.values:
		if _dusk.has(key):
			continue
		if not _knows(key):
			push_warning("EveningLight: '%s' in look '%s' names nothing in the scene."
					% [key, look.label])
			continue
		_dusk[key] = _copy(_read(key))


func _capture_sun_materials() -> void:
	if sky_sun != null:
		_sky_sun_at_dusk = _toward_sun(sky_sun.rotation)
	var water: ShaderMaterial = _water()
	if water != null:
		_add_sun_material(water)
	for follower: Node in sun_followers:
		if follower == null:
			continue
		for found: Node in [follower] + follower.find_children("*", "", true, false):
			for material: Material in _materials_of(found):
				var shader_material: ShaderMaterial = material as ShaderMaterial
				if shader_material != null:
					_add_sun_material(shader_material)


func _add_sun_material(material: ShaderMaterial) -> void:
	if _sun_materials.has(material):
		return
	for parameter: String in SUN_PARAMETERS:
		var value: Variant = material.get_shader_parameter(parameter)
		if value == null and material.shader != null:
			value = RenderingServer.shader_get_parameter_default(material.shader.get_rid(),
					parameter)
		if typeof(value) == TYPE_VECTOR3:
			_sun_materials.append(material)
			_sun_parameters.append(parameter)
			var direction: Vector3 = value
			_sun_at_dusk.append(direction)
			return


# The materials a node draws with that could point at the sun: its override,
# a particle system's process material and its draw passes' materials.
func _materials_of(node: Node) -> Array[Material]:
	var out: Array[Material] = []
	var geometry: GeometryInstance3D = node as GeometryInstance3D
	if geometry != null and geometry.material_override != null:
		out.append(geometry.material_override)
	var particles: GPUParticles3D = node as GPUParticles3D
	if particles != null:
		if particles.process_material != null:
			out.append(particles.process_material)
		for i: int in particles.draw_passes:
			var mesh: Mesh = particles.get_draw_pass_mesh(i)
			if mesh != null:
				for surface: int in mesh.get_surface_count():
					var surface_material: Material = mesh.surface_get_material(surface)
					if surface_material != null:
						out.append(surface_material)
	var multimesh: MultiMeshInstance3D = node as MultiMeshInstance3D
	if multimesh != null and multimesh.multimesh != null and multimesh.multimesh.mesh != null:
		var multi_mesh: Mesh = multimesh.multimesh.mesh
		for surface: int in multi_mesh.get_surface_count():
			var surface_material: Material = multi_mesh.surface_get_material(surface)
			if surface_material != null:
				out.append(surface_material)
	return out


func _capture_lamps() -> void:
	if lamps_root == null:
		return
	var found_lanterns: Array[Lantern] = []
	for found: Node in lamps_root.find_children("*", "", true, false):
		var found_lantern: Lantern = found as Lantern
		if found_lantern != null:
			found_lanterns.append(found_lantern)
	found_lanterns.sort_custom(_lower_first)
	for lantern: Lantern in found_lanterns:
		_lanterns.append(lantern)
		_lantern_lit.append(lantern.lit)
		var halo: GeometryInstance3D = lantern.find_child("Halo", true, false) as GeometryInstance3D
		_halos.append(halo)
		_halo_transparency.append(halo.transparency if halo != null else 0.0)
		_halo_scale.append(halo.scale if halo != null else Vector3.ONE)


static func _lower_first(a: Lantern, b: Lantern) -> bool:
	return a.global_position.y < b.global_position.y


func _capture_windows() -> void:
	for cottage: Node3D in cottages:
		if cottage == null:
			continue
		var windows: CottageWindows = CottageWindows.new()
		windows.cottage = cottage
		for child: Node in cottage.get_children():
			var pane: GeometryInstance3D = child as GeometryInstance3D
			if pane != null and String(child.name).contains("Window"):
				var standard: StandardMaterial3D = pane.material_override as StandardMaterial3D
				if standard != null and standard.emission_enabled:
					windows.panes.append(pane)
					windows.glow = standard
			var light: OmniLight3D = child as OmniLight3D
			if light != null and child.name == &"WindowLight":
				windows.light = light
				windows.light_energy = light.light_energy
				windows.light_visible = light.visible
		# Anything in the cottage drawn with a window-glow shader, at any depth:
		# a model's glass (its surface overrides) or a pane's override.
		for found: Node in cottage.find_children("*", "", true, false):
			var geometry: GeometryInstance3D = found as GeometryInstance3D
			if geometry != null:
				_add_glow_shader(windows, geometry.material_override)
			var mesh_instance: MeshInstance3D = found as MeshInstance3D
			if mesh_instance != null:
				for surface: int in mesh_instance.get_surface_override_material_count():
					_add_glow_shader(windows,
							mesh_instance.get_surface_override_material(surface))
		if windows.glow != null:
			windows.dimmed = windows.glow.duplicate() as StandardMaterial3D
		if windows.glow != null or windows.light != null or not windows.shaders.is_empty():
			_windows.append(windows)


# Keeps [param material] if it's a shader with a window-glow uniform.
func _add_glow_shader(windows: CottageWindows, material: Material) -> void:
	var shader_material: ShaderMaterial = material as ShaderMaterial
	if shader_material == null or windows.shaders.has(shader_material):
		return
	for parameter: StringName in WINDOW_GLOWS:
		var value: Variant = _shader_value(shader_material, parameter)
		if typeof(value) == TYPE_FLOAT:
			var level: float = value
			windows.shaders.append(shader_material)
			windows.shader_parameters.append(parameter)
			windows.shader_levels.append(level)
			return


# --- Showing the light ---

## The quiet walk after Vale. Start from dusk so the lamps and windows
## stay on. Only touch properties this controller can restore on exit.
func show_lamplit_quay() -> void:
	snap_to(dusk_step())
	for key: String in LAMPLIT.values:
		if _dusk.has(key):
			_write(key, _copy(LAMPLIT.values[key]))
	_follow_the_sun()


func _restore_walk_home() -> void:
	if Game.dialogue.is_set(&"home_bedtime") and not Game.dialogue.is_set(&"home_twins_asleep"):
		show_lamplit_quay()


func _apply() -> void:
	_apply_look()
	applied.emit()


func _apply_look() -> void:
	if evening >= float(dusk_step()):
		if night > 0.0 and night_look != null:
			_apply_night()
		else:
			_restore_dusk()
		return
	var from_step: int = floori(evening)
	var t: float = evening - float(from_step)
	var from_look: EveningLook = _look(from_step)
	var to_look: EveningLook = _look(from_step + 1)
	for key: String in _dusk:
		_write(key, blend(_look_value(from_look, key), _look_value(to_look, key), t))
	_follow_the_sun()
	var lamps_level: float = lerpf(_lamps_of(from_look), _lamps_of(to_look), t)
	var windows_level: float = lerpf(_windows_of(from_look), _windows_of(to_look), t)
	_light_lamps(lamps_level)
	_light_windows(windows_level)


# Dusk blended towards the night look by [member night], the lamps and windows
# burning as at dusk.
func _apply_night() -> void:
	for key: String in _dusk:
		var dark: Variant = night_look.values.get(key, _dusk[key])
		_write(key, blend(_dusk[key], dark, night))
	_follow_the_sun()
	_light_lamps(1.0)
	_light_windows(1.0)


# Dusk exactly as the scene was built: every captured value put back.
func _restore_dusk() -> void:
	for key: String in _dusk:
		_write(key, _copy(_dusk[key]))
	for i: int in _sun_materials.size():
		if is_instance_valid(_sun_materials[i]):
			_sun_materials[i].set_shader_parameter(_sun_parameters[i], _sun_at_dusk[i])
	for i: int in _lanterns.size():
		if is_instance_valid(_lanterns[i]):
			_lanterns[i].set_lit(_lantern_lit[i])
		if _halos[i] != null and is_instance_valid(_halos[i]):
			_halos[i].transparency = _halo_transparency[i]
			_halos[i].scale = _halo_scale[i]
	# Dusk lights every lamp in full, so a fog that comes later starts from there.
	_lamps_level = 1.0
	if _fog_front != -INF:
		_light_lamps(1.0)
	for windows: CottageWindows in _windows:
		for pane: GeometryInstance3D in windows.panes:
			if is_instance_valid(pane):
				pane.material_override = windows.glow
		for k: int in windows.shaders.size():
			if is_instance_valid(windows.shaders[k]):
				windows.shaders[k].set_shader_parameter(windows.shader_parameters[k],
						windows.shader_levels[k])
		if windows.light != null and is_instance_valid(windows.light):
			windows.light.light_energy = windows.light_energy
			windows.light.visible = windows.light_visible


# The sea, its spray and the wake paint the sun where the sky does: turn each
# one's dusk direction by however far the sky's sun has turned from dusk.
func _follow_the_sun() -> void:
	if sky_sun == null:
		return
	var now: Vector3 = _toward_sun(sky_sun.rotation)
	var turn: Quaternion = Quaternion(_sky_sun_at_dusk, now) \
			if not _sky_sun_at_dusk.is_equal_approx(now) else Quaternion.IDENTITY
	for i: int in _sun_materials.size():
		_sun_materials[i].set_shader_parameter(_sun_parameters[i], turn * _sun_at_dusk[i])


func _light_lamps(level: float) -> void:
	_lamps_level = level
	var count: int = _lanterns.size()
	for i: int in count:
		var own: float = lamp_level(level, i, count, lamp_spread) if _lantern_lit[i] else 0.0
		var under: float = drowned(i)
		own *= 1.0 - smoothstep(0.35, 1.0, under)
		own *= power_at(_lanterns[i].global_position)
		_lanterns[i].set_glow(own)
		if _halos[i] != null:
			_halos[i].transparency = lerpf(1.0, _halo_transparency[i], own)
			_halos[i].scale = _halo_scale[i] * (1.0 + halo_bloom * smoothstep(0.0, 0.5, under))


func _light_windows(level: float) -> void:
	_windows_level = level
	var count: int = _windows.size()
	for i: int in count:
		var windows: CottageWindows = _windows[i]
		var own: float = lamp_level(level, i, count, 0.6) * power_at(windows.cottage.global_position)
		if windows.glow != null:
			windows.dimmed.emission_energy_multiplier = \
					windows.glow.emission_energy_multiplier * own
			windows.dimmed.albedo_color = unlit_pane.lerp(windows.glow.albedo_color, own)
			for pane: GeometryInstance3D in windows.panes:
				pane.material_override = windows.dimmed
		for k: int in windows.shaders.size():
			windows.shaders[k].set_shader_parameter(windows.shader_parameters[k],
					windows.shader_levels[k] * own)
		if windows.light != null:
			# Leave the panes warm, but keep their spill close to the house at night.
			windows.light.light_energy = windows.light_energy * own * lerpf(1.0, 0.32, night)
			windows.light.visible = windows.light_visible and own > 0.001


func _look(step: int) -> EveningLook:
	return looks[step] if step >= 0 and step < looks.size() else null


func _look_value(look: EveningLook, key: String) -> Variant:
	if look != null and look.values.has(key):
		return look.values[key]
	return _dusk[key]


func _lamps_of(look: EveningLook) -> float:
	return look.lamps if look != null else 1.0


func _windows_of(look: EveningLook) -> float:
	return look.windows if look != null else 1.0


# Which way the sun is from a DirectionalLight3D turned by [param rotation]:
# the light shines along its -Z, so the sun is along +Z.
static func _toward_sun(rotation: Vector3) -> Vector3:
	return Basis.from_euler(rotation).z.normalized()


# --- Reading and writing one key ---

# A shader parameter's value, or the shader's own default when the material
# leaves it unset (null when there's neither).
static func _shader_value(material: ShaderMaterial, parameter: StringName) -> Variant:
	var value: Variant = material.get_shader_parameter(parameter)
	if value == null and material.shader != null:
		value = RenderingServer.shader_get_parameter_default(material.shader.get_rid(), parameter)
	return value


func _knows(key: String) -> bool:
	var part: String = key.get_slice(":", 0)
	if not PARTS.has(part) or not key.contains(":"):
		return false
	return _read(key) != null


func _read(key: String) -> Variant:
	var part: String = key.get_slice(":", 0)
	var property: String = key.substr(key.find(":") + 1)
	match part:
		"sun", "fill", "sky_sun", "env":
			var target_object: Object = _object(part)
			return target_object.get(property) if target_object != null else null
		"sky", "water":
			var material: ShaderMaterial = _sky() if part == "sky" else _water()
			if material == null or material.shader == null:
				return null
			var value: Variant = material.get_shader_parameter(property)
			if value == null:
				# Left at the shader's own default, which the material doesn't store.
				value = RenderingServer.shader_get_parameter_default(
						material.shader.get_rid(), property)
			return value
		"grade":
			var gradient: Gradient = _grade()
			return gradient.get(property) if gradient != null else null
	return null


func _write(key: String, value: Variant) -> void:
	_written[key] = value
	var part: String = key.get_slice(":", 0)
	var property: String = key.substr(key.find(":") + 1)
	match part:
		"sun", "fill", "sky_sun", "env":
			var target_object: Object = _object(part)
			if target_object != null and is_instance_valid(target_object):
				target_object.set(property, value)
		"sky", "water":
			var material: ShaderMaterial = _sky() if part == "sky" else _water()
			if material != null:
				material.set_shader_parameter(property, value)
		"grade":
			var gradient: Gradient = _grade()
			if gradient != null:
				gradient.set(property, value)


func _object(part: String) -> Object:
	match part:
		"sun":
			return sun
		"fill":
			return fill
		"sky_sun":
			return sky_sun
		"env":
			return world.environment if world != null else null
	return null


func _sky() -> ShaderMaterial:
	if world == null or world.environment == null or world.environment.sky == null:
		return null
	return world.environment.sky.sky_material as ShaderMaterial


func _water() -> ShaderMaterial:
	return sea.material_override as ShaderMaterial if sea != null else null


func _grade() -> Gradient:
	if world == null or world.environment == null:
		return null
	var texture: GradientTexture1D = \
			world.environment.adjustment_color_correction as GradientTexture1D
	return texture.gradient if texture != null else null


# Colour lists are shared by reference when read; keep our own copy of dusk.
static func _copy(value: Variant) -> Variant:
	if typeof(value) == TYPE_PACKED_COLOR_ARRAY:
		var colours: PackedColorArray = value
		return colours.duplicate()
	return value


## For a save: how far on the evening is (see [Kept]).
func to_dict() -> Dictionary:
	return {"step": target}


func restore(data: Dictionary) -> void:
	if data.has("step"):
		snap_to(str(data["step"]).to_int())
