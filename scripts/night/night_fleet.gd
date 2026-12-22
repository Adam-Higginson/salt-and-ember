extends Node3D
## The Returners' ships on the night of the storm (#834): three of them,
## anchored off the reef with a lantern on each bow, sending up red flares. The
## same three are there from Nell's window and from her doorstep, until the fog
## comes over them.

const TRAIL: int = 14
const FLARE_SECONDS: float = 7.5
const BURST: float = 2.3
const RED: Color = Color(1.0, 0.2, 0.07)
const LAMP: Color = Color(1.0, 0.72, 0.34)
const SHIPS: Array[String] = ["ShipLeft", "ShipRight", "ShipTiny"]
## Where each lies: seen from Nell's window, and either side of the beacon from her step.
const BERTHS: Array[Vector3] = [
	Vector3(-163.0, 0.2, -104.0), Vector3(-116.0, 0.2, -104.0), Vector3(-131.0, 0.2, -176.0)]
const HEADINGS: Dictionary[String, float] = {
	"ShipLeft": 118.0, "ShipRight": 62.0, "ShipTiny": 100.0}

var ships: Array[FarShip] = []
var _lamps: Array[MeshInstance3D] = []
var _lost: Array[bool] = []
var _sky: Texture2D
var _time: float = 0.0
var _next: float = INF
var _turn: int = 0
var _flares: Array[Flare] = []


func begin(world: Node3D) -> void:
	_sky = _halo()
	for called: String in SHIPS:
		var ship: FarShip = world.get_node_or_null("FarWorld/Ships/" + called) as FarShip
		if ship == null:
			continue
		ships.append(ship)
		_anchor(ship)
		_lost.append(false)
		var lamp: MeshInstance3D = _light(LAMP)
		add_child(lamp)
		_lamps.append(lamp)
	_next = 3.0


# The evening may still have them under way, closing on the reef
# (scripts/intro/returning_fleet.gd), so this is asked of them every frame.
func _anchor(ship: FarShip) -> void:
	var called: String = ship.name
	ship.speed = 0.0
	ship.global_position = BERTHS[SHIPS.find(called)]
	if not is_equal_approx(ship.heading_degrees, HEADINGS[called]):
		ship.heading_degrees = HEADINGS[called]


## Sends one up now from ship [param from], and leaves the others their turns.
func fire(from: int) -> void:
	if from >= ships.size() or _lost[from]:
		return
	var flare: Flare = Flare.new()
	flare.origin = ships[from].global_position + Vector3.UP * ships[from].hull_length * 0.8
	flare.drift = randf_range(-2.4, 2.4)
	for i: int in TRAIL:
		var bead: MeshInstance3D = _light(RED if i > 0 else Color(1.0, 0.42, 0.24))
		add_child(bead)
		flare.beads.append(bead)
	flare.glow = OmniLight3D.new()
	flare.glow.light_color = RED
	flare.glow.omni_range = 95.0
	flare.glow.light_volumetric_fog_energy = 0.0
	add_child(flare.glow)
	_flares.append(flare)
	_next = _time + randf_range(5.5, 9.0)


## The fog has reached them. They go one after another over [param seconds].
func swallow(seconds: float) -> void:
	_next = INF
	var going: Tween = create_tween()
	for i: int in ships.size():
		going.tween_interval(seconds / ships.size())
		going.tween_callback(func() -> void:
			_lost[i] = true
			ships[i].hide())


func _process(delta: float) -> void:
	_time += delta
	if _time >= _next:
		fire(_turn % maxi(1, ships.size()))
		_turn += 1
	for i: int in ships.size():
		var ship: FarShip = ships[i]
		_anchor(ship)
		_lamps[i].visible = not _lost[i]
		var bow: Vector3 = ship.heading_vector() * ship.hull_length * 0.55
		_lamps[i].global_position = ship.global_position + bow \
				+ Vector3.UP * (ship.hull_length * 0.17 + sin(_time * 0.8 + i * 2.0) * 0.3)
		_lamps[i].scale = Vector3.ONE * (12.0 + 0.8 * sin(_time * 5.0 + i * 1.7))
	for flare: Flare in _flares.duplicate():
		flare.age += delta
		if flare.age > FLARE_SECONDS:
			for bead: MeshInstance3D in flare.beads:
				bead.queue_free()
			flare.glow.queue_free()
			_flares.erase(flare)
		else:
			_draw(flare)


# Up fast, a burst, and then a long slow fall while it gutters.
func _draw(flare: Flare) -> void:
	for i: int in flare.beads.size():
		var t: float = flare.age - 0.06 * i
		var bead: MeshInstance3D = flare.beads[i]
		bead.visible = t > 0.0
		if t <= 0.0:
			continue
		bead.global_position = _where(flare, t)
		var fading: float = 1.0 - smoothstep(FLARE_SECONDS * 0.6, FLARE_SECONDS, flare.age)
		var size: float = 3.0 * (1.0 - float(i) / flare.beads.size())
		if i == 0:
			var burst: float = exp(-pow((flare.age - BURST) * 3.0, 2.0))
			size = 6.0 + 9.0 * smoothstep(BURST - 0.2, BURST, flare.age) + 16.0 * burst
			size *= 1.0 + 0.12 * sin(flare.age * 31.0)
			flare.glow.light_energy = size * 0.7 * fading
			flare.glow.global_position = bead.global_position
		bead.scale = Vector3.ONE * maxf(0.01, size * fading)


func _where(flare: Flare, t: float) -> Vector3:
	var up: float = 36.0 * (1.0 - pow(1.0 - minf(t / BURST, 1.0), 2.2))
	up -= maxf(0.0, t - BURST) * 2.7
	return flare.origin + Vector3(flare.drift * t, up, 0.0)


func _light(colour: Color) -> MeshInstance3D:
	var coat: StandardMaterial3D = StandardMaterial3D.new()
	coat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	coat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	coat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	coat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	coat.billboard_keep_scale = true
	coat.disable_fog = true
	coat.albedo_texture = _sky
	coat.albedo_color = colour
	var lamp: MeshInstance3D = MeshInstance3D.new()
	lamp.mesh = QuadMesh.new()
	lamp.material_override = coat
	lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return lamp


func _halo() -> GradientTexture2D:
	var ring: Gradient = Gradient.new()
	ring.offsets = PackedFloat32Array([0.0, 0.1, 0.24, 0.55, 1.0])
	ring.colors = PackedColorArray([Color.WHITE, Color.WHITE, Color(1, 1, 1, 0.4),
			Color(1, 1, 1, 0.1), Color(1, 1, 1, 0)])
	var texture: GradientTexture2D = GradientTexture2D.new()
	texture.gradient = ring
	texture.width = 128
	texture.height = 128
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(0.5, 0.0)
	return texture


class Flare:
	var origin: Vector3
	var drift: float = 0.0
	var age: float = 0.0
	var beads: Array[MeshInstance3D] = []
	var glow: OmniLight3D
