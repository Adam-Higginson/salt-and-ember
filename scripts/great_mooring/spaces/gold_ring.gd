extends Grip
## A gold ring for the clawshot. Every ring in the mooring looks like this one,
## and every one carries you: only a lit ring can be hooked.

const Finish = preload("res://scripts/great_mooring/finish.gd")
const GOLD: Color = Color("e7a646")
## What it looks like while it can't be hooked.
const COLD: Color = Color("5d4a2e")
## Bright gold carries you to it. A ring of this green comes to you, as the aiming mark says.
const COMES: Color = Color("2f7d72")
const COMES_GLOW: Color = Color("8fe8d6")
const RADIUS: float = 0.62
const MOUNT: String = "res://assets/third_party/tripo/mooring_ring_mount/mount.glb"
## Across the plate, and how far its eye stands out.
const PLATE: float = 0.95

var _mouth: Marker3D = Marker3D.new()
var _foot: Marker3D = Marker3D.new()
var _glow: OmniLight3D = OmniLight3D.new()
var _band: TorusMesh = TorusMesh.new()


func _init() -> void:
	_mouth.name = "Ring"
	_foot.name = "Landing"
	add_child(_mouth)
	add_child(_foot)
	_band.outer_radius = RADIUS
	_band.inner_radius = RADIUS * 0.7
	_band.rings = 32
	_band.ring_segments = 10
	_band.material = Finish.surface(GOLD, false)
	var view: MeshInstance3D = MeshInstance3D.new()
	view.name = "Band"
	view.mesh = _band
	view.rotation.x = PI / 2
	add_child(view)
	_glow.light_color = Color("ffd488")
	_glow.omni_range = 4.5
	_glow.light_energy = 2.2
	_glow.light_specular = 0.2
	_glow.position = Vector3(0, 0, 0.7)
	add_child(_glow)


## A ring at [param at] that faces [param out] and sets you down at [param foot],
## all in the coordinates of the node it will be added to.
static func make(at: Vector3, foot: Vector3, out: Vector3, forgiving: float = 3.0,
		on_wall: bool = false) -> Grip:
	var ring_node: Grip = new()
	if on_wall:
		_mount(ring_node)
	var axes: Basis = Basis.looking_at(-out.slide(Vector3.UP).normalized())
	ring_node.transform = Transform3D(axes, at)
	(ring_node.get_node(^"Landing") as Marker3D).position = axes.inverse() * (foot - at)
	ring_node.help = forgiving
	return ring_node


# An iron plate for it to hang from, on whatever is behind it.
static func _mount(ring_node: Grip) -> void:
	if not ResourceLoader.exists(MOUNT):
		return
	var plate: Node3D = (load(MOUNT) as PackedScene).instantiate() as Node3D
	# Studio models face +X.
	plate.rotation.y = -PI / 2
	plate.scale = Vector3.ONE * PLATE
	plate.position = Vector3(0, RADIUS + 0.2, 0.2)
	ring_node.add_child(plate)


## The claws close on the band and not on the air in the middle: under it if you'll hang from
## it, or on the side you fired from.
func caught(who: Player3D = null) -> HookCatch:
	var found: HookCatch = super(who)
	var way: Vector3 = Vector3.DOWN
	if not hangs and who != null:
		way = (who.global_position + Vector3.UP * HookAim.HEAD - ring()).slide(global_basis.z)
		way = way.normalized() if way.length() > 0.1 else Vector3.DOWN
	found.rim = way * RADIUS * 0.85 + global_basis.z.normalized() * 0.06
	return found


## Makes it the ring of something loose, which comes to whoever hooks it.
func be_loose() -> void:
	_band.material = Finish.surface(COMES, false)
	_glow.light_color = COMES_GLOW
	_glow.light_energy = 0.7


## Working loose under somebody, from 0 to 1: it shakes, and its light goes red.
func work_loose(much: float) -> void:
	var band: Node3D = get_node(^"Band") as Node3D
	band.position = Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * 0.07 * much
	_glow.light_color = Color("ffd488").lerp(Color("ff3a1c"), much)
	_glow.light_energy = lerpf(2.2, 6.0, much)


## Whether it can be hooked. An unlit ring still hangs there to be seen.
func set_lit(lit: bool) -> void:
	if _glow.visible != lit:
		_glow.visible = lit
		_band.material = Finish.surface(GOLD if lit else COLD, false)
	if lit and not is_in_group(GROUP):
		add_to_group(GROUP)
	elif not lit and is_in_group(GROUP):
		remove_from_group(GROUP)
