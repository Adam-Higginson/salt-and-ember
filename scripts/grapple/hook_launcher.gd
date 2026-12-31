class_name HookLauncher
extends Node3D
## One of the two chain launchers (#873): the gun in a hand, its hook, and the chain
## between them. [Grapple] fires it and says when the hook has bitten; this carries the
## hook, hangs the chain with its weight, and makes the steam, the kick and the rumble.

enum Mode {
	## The hook is in the muzzle.
	HOME,
	OUT,
	## Bitten into something.
	HELD,
	## Being wound back in.
	COMING,
}

## The real models, and the greybox ones that stand in when the art isn't there.
const PUFF: Shader = preload("res://scripts/combat/briar_puff.gdshader")
const GUN_ART: String = "res://assets/third_party/tripo/chain_launcher/launcher.glb"
const HOOK_ART: String = "res://assets/third_party/tripo/chain_launcher/launcher_hook.glb"
const GUN: PackedScene = preload("res://assets/placeholder/tools/launcher.glb")
const HOOK: PackedScene = preload("res://assets/placeholder/tools/launcher_hook.glb")
const CLANK: AudioStream = preload("res://assets/audio/combat/impactMetal_heavy_003.ogg")
## Where the chain leaves the gun, and where the hook's bite sits when it's home.
const MUZZLE: Vector3 = Vector3(0, 0.080, -0.21)
const SEAT: Vector3 = Vector3(0, 0.080, -0.32)
## From the hook's bite back to the ring the chain is tied to, in metres.
const EYE: float = 0.10
## How low the chain hangs, as a share of its length, going out and coming back.
const OUT_SAG: float = 0.10
const BACK_SAG: float = 0.17
const GLOW: Color = Color(0.34, 0.24, 0.18)
const STEAM: Color = Color(0.95, 0.94, 0.96, 0.42)
const SPARK: Color = Color("ff8a2a")
const FLASH: float = 1.3

## How fast the hook leaves, and how slow it is by the end of its reach: every metre of
## chain it drags out weighs on it. In metres per second.
var quick: float = 44.0
var slow: float = 18.0
var reach: float = 15.0
## How fast the chain winds back in.
var wind_in: float = 30.0

var mode: Mode = Mode.HOME
var tip: Vector3 = Vector3.ZERO
## Which hand it's in.
var left: bool = false
## The kick of firing, 1 fading to 0.
var kick: float = 0.0

var _gun: Node3D = null
var _hook: Node3D = null
var _chain: RopeLine = null
var _steam: CPUParticles3D = null
var _sparks: CPUParticles3D = null
var _flash: OmniLight3D = null
var _from: Vector3 = Vector3.ZERO
var _slack: float = 0.0
var _purr: float = 0.0
var _strike: CPUParticles3D
var _quiet: float = 0.0


func _init() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _ready() -> void:
	_gun = model_of(GUN_ART, GUN)
	add_child(_gun)
	_gun.add_to_group(CameraRig.IN_HAND)
	_hook = model_of(HOOK_ART, HOOK)
	_hook.top_level = true
	add_child(_hook)
	_chain = RopeLine.chain()
	add_child(_chain)
	_steam = _puff(9, 0.6, 0.3, STEAM)
	# The same painted puffs as everywhere else, not soft grey balls.
	var painted: ShaderMaterial = ShaderMaterial.new()
	painted.shader = PUFF
	(_steam.mesh as QuadMesh).material = painted
	_steam.spread = 16.0
	_steam.initial_velocity_min = 1.5
	_steam.initial_velocity_max = 5.5
	_steam.damping_min = 7.0
	_steam.damping_max = 10.0
	_steam.gravity = Vector3(0, 1.2, 0)
	var swell: Curve = Curve.new()
	swell.add_point(Vector2(0, 0.35))
	swell.add_point(Vector2(1, 1.6))
	_steam.scale_amount_curve = swell
	_sparks = _puff(16, 0.35, 0.03, SPARK)
	_sparks.spread = 24.0
	_sparks.initial_velocity_min = 4.0
	_sparks.initial_velocity_max = 9.0
	_sparks.gravity = Vector3(0, -12, 0)
	_strike = _puff(13, 0.22, 0.075, SPARK)
	_strike.top_level = true
	_strike.spread = 165.0
	_strike.initial_velocity_min = 1.5
	_strike.initial_velocity_max = 4.2
	_strike.gravity = Vector3.DOWN * 6.0
	_flash = OmniLight3D.new()
	_flash.light_color = SPARK
	_flash.omni_range = 3.0
	_flash.light_energy = 0.0
	_flash.position = MUZZLE
	add_child(_flash)


func _physics_process(delta: float) -> void:
	_quiet = maxf(0.0, _quiet - delta)
	if mode == Mode.COMING:
		tip = tip.move_toward(muzzle(), wind_in * delta)
		if tip.distance_to(muzzle()) < 0.25:
			_seat()
	if _quiet <= 0.0 and mode in [Mode.OUT, Mode.COMING]:
		# The links running over the muzzle, felt one by one.
		_purr -= delta
		if _purr <= 0.0:
			_purr = 0.06
			rumble(0.22 if mode == Mode.OUT else 0.12, 0.0, 0.04)


func _process(delta: float) -> void:
	_flash.light_energy = move_toward(_flash.light_energy, 0.0, delta * FLASH / 0.12)
	kick = move_toward(kick, 0.0, delta * 5.0)
	var goal: float = 0.0
	if mode == Mode.OUT:
		goal = OUT_SAG
	elif mode == Mode.COMING:
		goal = BACK_SAG
	# It falls slack slowly, and snaps tight.
	_slack = move_toward(_slack, goal, delta * (0.55 if goal > _slack else 1.8))


## Buzzes every controller there is: the light motor, the heavy one, and how long.
static func rumble(light: float, heavy: float, seconds: float) -> void:
	for device: int in Input.get_connected_joypads():
		Input.start_joy_vibration(device, light, heavy, seconds)


func muzzle() -> Vector3:
	return global_transform * MUZZLE


## Out it goes from [param from], towards wherever [method carry] sends it.
func fire(from: Vector3) -> void:
	mode = Mode.OUT
	tip = from
	_from = from
	_slack = 0.02
	kick = 1.0
	_flash.light_energy = FLASH
	_steam.restart()
	_sparks.restart()
	_quiet = 0.065
	rumble(0.45, 0.32, _quiet)


## Takes the hook on towards [param to]. Returns whether it's there.
func carry(to: Vector3, delta: float) -> bool:
	var spent: float = clampf(tip.distance_to(_from) / reach, 0.0, 1.0)
	tip = tip.move_toward(to, lerpf(quick, slow, spent) * delta)
	return tip.is_equal_approx(to)


## The hook has bitten and the chain snaps tight.
func hold(at: Vector3, sparks: bool = false) -> void:
	mode = Mode.HELD
	tip = at
	_chain.shiver = 0.10
	if sparks:
		_strike.global_position = at
		_strike.restart()
	rumble(0.85, 0.55, 0.075)


## Something at the other end is fighting it, [param hard] from 0 to 1: the chain shivers
## and the controller strains.
func strain(hard: float) -> void:
	_chain.shiver = maxf(_chain.shiver, 0.05 * hard)
	_purr -= get_physics_process_delta_time()
	if _purr <= 0.0:
		_purr = 0.07
		rumble(0.28 * hard, 0.4 * hard, 0.09)


## Lets go of whatever it had, and winds back in.
func reel(quiet_seconds: float = 0.0) -> void:
	if mode != Mode.HOME:
		# A small tick from the reel would replace a yank or landing on the pad.
		_quiet = quiet_seconds
		mode = Mode.COMING


## How it should lie to point [param way], the top of it turned so [param right] is on
## its right.
func lie(way: Vector3, right: Vector3) -> Basis:
	way = way.normalized()
	var up: Vector3 = right.cross(way)
	if up.length() < 0.1:
		up = Vector3.UP if absf(way.y) < 0.9 else Vector3.BACK
	elif mode in [Mode.OUT, Mode.HELD] and up.y < 0.0:
		# Looking away from what it's holding: still the right way up.
		up = -up
	# Firing throws the muzzle up.
	return Basis.looking_at(way, up.normalized()) * Basis(Vector3.RIGHT, kick * kick * 0.4)


## Puts it where the hand has it. [param floor_at] is how low the chain may hang.
func place(at: Transform3D, floor_at: float) -> void:
	global_transform = at
	_steam.position = MUZZLE
	_sparks.position = MUZZLE
	var away: bool = mode != Mode.HOME
	_chain.visible = away and visible
	_hook.visible = visible
	# In the muzzle it goes when the launcher does. Out in the world it stays to be seen.
	if away == _hook.is_in_group(CameraRig.IN_HAND):
		if away:
			_hook.remove_from_group(CameraRig.IN_HAND)
		else:
			_hook.add_to_group(CameraRig.IN_HAND)
	if not away:
		_hook.global_transform = global_transform * Transform3D(Basis.IDENTITY, SEAT)
		return
	var from: Vector3 = muzzle()
	var line: Vector3 = tip - from
	if line.length() < 0.05:
		line = -global_basis.z * 0.05
	var facing: Basis = Basis.looking_at(line,
			Vector3.UP if absf(line.normalized().y) < 0.98 else Vector3.RIGHT)
	# Keep the hook distinct from the links as it recedes.
	var scale_out: float = 1.0 + 0.75 * smoothstep(0.5, 4.0, line.length())
	_hook.global_transform = Transform3D(facing.scaled(Vector3.ONE * scale_out), tip)
	var eye: Vector3 = tip + facing.z * minf(EYE * scale_out, line.length() * 0.5)
	var sag: float = minf(line.length() * _slack,
			maxf((from.y + eye.y) * 0.5 - floor_at - 0.05, 0.02))
	if mode == Mode.OUT:
		_chain.shiver = minf(0.14, line.length() * 0.018)
	_chain.lay(from, eye, sag, sag * 0.5)
	_chain.draw()


func _seat() -> void:
	mode = Mode.HOME
	kick = maxf(kick, 0.25)
	if _quiet <= 0.0:
		rumble(0.3, 0.25, 0.07)
	var speaker: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	speaker.stream = CLANK
	speaker.pitch_scale = 1.7
	speaker.volume_db = -12.0
	add_child(speaker)
	speaker.finished.connect(speaker.queue_free)
	speaker.play()


static func model_of(art: String, greybox: PackedScene) -> Node3D:
	var scene: PackedScene = load(art) as PackedScene if ResourceLoader.exists(art) else greybox
	var model: Node3D = scene.instantiate() as Node3D
	for part: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (part as MeshInstance3D).mesh
		for i: int in mesh.get_surface_count():
			_warm(mesh.surface_get_material(i) as StandardMaterial3D)
	return model


# Brass turns olive in the sea's blue shade, so it keeps a little of its own colour.
static func _warm(look: StandardMaterial3D) -> void:
	if look == null:
		return
	look.emission_enabled = true
	look.emission_texture = look.albedo_texture
	look.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	look.emission = GLOW * look.albedo_color


func _puff(many: int, seconds: float, size: float, colour: Color) -> CPUParticles3D:
	var puff: CPUParticles3D = CPUParticles3D.new()
	puff.emitting = false
	puff.one_shot = true
	puff.explosiveness = 0.92
	puff.amount = many
	puff.lifetime = seconds
	puff.local_coords = false
	puff.direction = Vector3.FORWARD
	puff.position = MUZZLE
	puff.scale_amount_min = 0.6
	var fade: Gradient = Gradient.new()
	fade.set_color(0, colour)
	fade.set_color(1, Color(colour, 0.0))
	puff.color_ramp = fade
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE * size
	var soft: GradientTexture2D = GradientTexture2D.new()
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(1.0, 0.5)
	soft.gradient = Gradient.new()
	soft.gradient.set_color(0, Color.WHITE)
	soft.gradient.set_color(1, Color(1, 1, 1, 0))
	var look: StandardMaterial3D = StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.vertex_color_use_as_albedo = true
	look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	look.albedo_texture = soft
	quad.material = look
	puff.mesh = quad
	puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(puff)
	return puff
