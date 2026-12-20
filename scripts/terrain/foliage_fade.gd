class_name FoliageFade
extends RefCounted
## Thins foliage out between the follow camera and the player, and right in
## front of the camera (#635), so the camera can see through a wood instead
## of sitting inside a crown. Leaves have no collision, so this is only a
## matter of what is drawn.
##
## How it works: the leaf shaders ([code]island_leaf.gdshader[/code] and
## [code]leaf_card.gdshader[/code], through [code]foliage_fade.gdshaderinc[/code])
## drop a leaf fragment when a screen-space dither falls below how faded its
## world position is. The fade is a function of distance, so it is smooth as
## the camera or the player moves (nothing pops), and it costs a few
## multiplies per fragment however many trees there are. Trunks, branches,
## rock and ground below head height never fade. Every tree built from the
## island kit or by the [TreePlanter] shares those materials, so it needs no
## setup.
##
## The shared leaf materials are tracked here ([method track], done by
## [IslandLeaves] and [TreeCrowns]); a [FollowCamera] calls [method set_view]
## every frame it is the camera on screen, and [method clear_view] when it
## is not. [method amount_at] is the same sum as the shader's, for tests.

## The tube between camera and player inside which leaves thin out.
const TUBE: float = 1.8
## How far in front of the camera everything thins out.
const NEAR: float = 3.0
## How close to the player's end the tube stops, so the canopy over their
## head stays.
const CLEAR: float = 2.5
## Leaves this far above the player's feet (and higher) fade; grass and low
## bushes beside the path stay.
const FLOOR_ABOVE_FEET: float = 0.9

static var _tracked: Array[WeakRef] = []
static var _camera: Vector3 = Vector3.ZERO
static var _focus: Vector3 = Vector3.ZERO
static var _tube: float = 0.0
static var _near: float = NEAR
static var _clear: float = CLEAR
static var _floor: float = -1000.0


## Starts fading [param material] (a leaf material), now and whenever the
## view changes.
static func track(material: ShaderMaterial) -> void:
	if material == null:
		return
	for ref: WeakRef in _tracked:
		var known: Object = ref.get_ref()
		if known == material:
			return
	_tracked.append(weakref(material))
	_push(material)


## Fades what is between [param camera] and [param focus] (the player's feet
## or body): a tube [param tube] metres across at its widest and everything
## within [param near] of the camera. [param feet_y] is the height of the
## player's feet, below which nothing fades.
static func set_view(camera: Vector3, focus: Vector3, feet_y: float, tube: float = TUBE,
		near: float = NEAR, clear: float = CLEAR) -> void:
	_camera = camera
	_focus = focus
	_tube = tube
	_near = near
	_clear = clear
	_floor = feet_y + FLOOR_ABOVE_FEET
	_push_all()


## Turns the fade off: nothing is thinned.
static func clear_view() -> void:
	if _tube == 0.0:
		return
	_tube = 0.0
	_push_all()


## Whether a view is being faded now.
static func is_active() -> bool:
	return _tube > 0.0


## How many leaf materials are tracked now (the ones still alive).
static func tracked_count() -> int:
	_prune()
	return _tracked.size()


## How faded a leaf at [param point] is, from 0 (fully there) to 1 (gone),
## for a camera at [param camera] looking at [param focus]. The shader's own
## sum (foliage_fade.gdshaderinc); [param tube] of zero is off.
static func amount_at(point: Vector3, camera: Vector3, focus: Vector3, tube: float = TUBE,
		near: float = NEAR, clear: float = CLEAR, floor_y: float = -1000.0) -> float:
	if tube <= 0.0:
		return 0.0
	var ray: Vector3 = focus - camera
	var span: float = maxf(ray.length(), 0.001)
	var dir: Vector3 = ray / span
	var rel: Vector3 = point - camera
	var along: float = rel.dot(dir)
	var off: float = (rel - dir * along).length()
	var between: float = (1.0 - smoothstep(tube * 0.55, tube, off)) \
			* smoothstep(0.0, 1.0, along) \
			* (1.0 - smoothstep(span - clear, span - clear * 0.45, along))
	var close: float = 1.0 - smoothstep(near * 0.5, near, rel.length())
	return maxf(between, close) * smoothstep(floor_y, floor_y + 0.8, point.y)


static func _push_all() -> void:
	_prune()
	for ref: WeakRef in _tracked:
		var held: Object = ref.get_ref()
		var material: ShaderMaterial = held as ShaderMaterial
		if material != null:
			_push(material)


static func _push(material: ShaderMaterial) -> void:
	material.set_shader_parameter(&"fade_camera", _camera)
	material.set_shader_parameter(&"fade_focus", _focus)
	material.set_shader_parameter(&"fade_tube", _tube)
	material.set_shader_parameter(&"fade_near", _near)
	material.set_shader_parameter(&"fade_clear", _clear)
	material.set_shader_parameter(&"fade_floor", _floor)


static func _prune() -> void:
	var alive: Array[WeakRef] = []
	for ref: WeakRef in _tracked:
		var held: Object = ref.get_ref()
		if held != null:
			alive.append(ref)
	_tracked = alive
