extends RefCounted
## The things people hold in Nell's house (#834): a candle, three mugs, and
## Vale's sword and torch. The modelled ones come from tools/props/arms.py and
## tools/props/cellar.py.

const PaintedProp = preload("res://scripts/art/painted_prop.gd")
const CHAMBERSTICK: PackedScene = preload("res://scenes/prototype/dressing/chamberstick.tscn")
const CANDLE_FLAME: Shader = preload("res://shaders/candle_flame.gdshader")
const FIRE: Shader = preload("res://shaders/hearth_flame.gdshader")
const LIQUID: Shader = preload("res://shaders/liquid_surface.gdshader")
const MUG: PackedScene = preload("res://assets/placeholder/night/mug.glb")
const FLASK: PackedScene = preload("res://assets/placeholder/night/flask.glb")
const TORCH: PackedScene = preload("res://assets/placeholder/night/torch.glb")
const SWORD: PackedScene = preload("res://assets/placeholder/night/sword.glb")
const CHOCOLATE: Color = Color("4a2415")
## Where the wick is on the chamberstick, and where drink sits in a mug: empty
## and brimming.
const WICK: float = 0.104
const DREGS: float = 0.016
const BRIM: float = 0.086
## How bright the torch burns when it is steady.
const TORCHLIGHT: float = 0.8


## A candle in its dish. [code]Flame[/code] and [code]Glow[/code] go out
## together (see [method snuff]).
static func candle() -> Node3D:
	var whole: Node3D = Node3D.new()
	whole.add_child(CHAMBERSTICK.instantiate())
	var flame: MeshInstance3D = MeshInstance3D.new()
	flame.name = "Flame"
	flame.mesh = _quad(Vector2(0.17, 0.17), CANDLE_FLAME)
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The flame's foot is a fifth of the way up its quad.
	flame.position.y = WICK + 0.051
	whole.add_child(flame)
	var glow: OmniLight3D = OmniLight3D.new()
	glow.name = "Glow"
	glow.light_color = Color("ffb566")
	glow.light_energy = 0.9
	glow.omni_range = 4.2
	# Gentle close to, or the wax and whoever holds it burn out white.
	glow.omni_attenuation = 0.75
	glow.light_volumetric_fog_energy = 0.2
	glow.position.y = WICK + 0.15
	whole.add_child(glow)
	return whole


## How a flame is doing: [param strength] from out (0) to steady (1), how
## [param cold] the room is on it, and how far a draught [param lean]s it.
static func trouble(whole: Node3D, strength: float, cold: float, lean: float) -> void:
	var coat: ShaderMaterial = ((whole.get_node(^"Flame") as MeshInstance3D).mesh as QuadMesh) \
			.material as ShaderMaterial
	coat.set_shader_parameter(&"strength", strength)
	coat.set_shader_parameter(&"cold", cold)
	coat.set_shader_parameter(&"lean", lean)


static func snuff(whole: Node3D) -> void:
	(whole.get_node(^"Flame") as Node3D).hide()
	(whole.get_node(^"Glow") as OmniLight3D).hide()
	var smoke: CPUParticles3D = PanFeel.make_steam()
	smoke.position.y = WICK
	smoke.amount = 10
	smoke.lifetime = 2.2
	smoke.one_shot = true
	smoke.scale_amount_min = 1.0
	smoke.scale_amount_max = 1.0
	smoke.scale_amount_curve = null
	smoke.emission_sphere_radius = 0.004
	smoke.color = Color(0.42, 0.48, 0.62, 0.3)
	smoke.emitting = true
	whole.add_child(smoke)


## A thick potter's mug with fishes painted round it. [code]Drink[/code] rises as it is filled.
static func mug(colour: Color) -> Node3D:
	var whole: Node3D = PaintedProp.make(MUG)
	var body: MeshInstance3D = whole.find_children("*", "MeshInstance3D", true, false)[0] \
			as MeshInstance3D
	for i: int in body.mesh.get_surface_count():
		var coat: StandardMaterial3D = body.mesh.surface_get_material(i) as StandardMaterial3D
		if coat.resource_name == "MugGlaze":
			coat = coat.duplicate() as StandardMaterial3D
			coat.albedo_color = colour
			coat.set_meta(&"warm", colour)
			body.set_surface_override_material(i, coat)
			whole.set_meta(&"glaze", coat)
	var drink: MeshInstance3D = MeshInstance3D.new()
	drink.name = "Drink"
	var top: CylinderMesh = CylinderMesh.new()
	top.top_radius = 0.0415
	top.bottom_radius = 0.0405
	top.height = 0.004
	top.radial_segments = 28
	top.material = chocolate(4.5)
	drink.mesh = top
	drink.hide()
	whole.add_child(drink)
	return whole


## The stew's own liquid, the colour of chocolate. [param ripples] fit across it.
static func chocolate(ripples: float) -> ShaderMaterial:
	var surface: ShaderMaterial = ShaderMaterial.new()
	surface.shader = LIQUID
	surface.set_shader_parameter(&"colour", CHOCOLATE)
	surface.set_shader_parameter(&"ripple_scale", ripples)
	surface.set_shader_parameter(&"ripple_strength", 0.8)
	return surface


## How full a mug is, from empty (0) to brimming (1).
static func fill(of: Node3D, amount: float) -> void:
	var drink: Node3D = of.get_node(^"Drink") as Node3D
	drink.visible = amount > 0.02
	drink.position.y = lerpf(DREGS, BRIM, clampf(amount, 0.0, 1.0))


## Nell's flask with its cork out. [code]Drink[/code] is what shows down its neck.
static func flask() -> Node3D:
	var whole: Node3D = PaintedProp.make(FLASK)
	# How much higher than a mug the pot is held over it.
	whole.set_meta(&"tall", 0.078)
	var drink: MeshInstance3D = MeshInstance3D.new()
	drink.name = "Drink"
	var top: CylinderMesh = CylinderMesh.new()
	top.top_radius = 0.0184
	top.bottom_radius = 0.0184
	top.height = 0.003
	top.radial_segments = 20
	top.material = chocolate(9.0)
	drink.mesh = top
	drink.hide()
	whole.add_child(drink)
	cork(whole, false)
	return whole


## Puts a flask's cork in, or takes it out.
static func cork(flask_model: Node3D, inside: bool) -> void:
	(flask_model.find_child("Cork", true, false) as Node3D).visible = inside


## What shows in the neck of a flask [param amount] full: nothing until it is nearly there.
static func fill_flask(of: Node3D, amount: float) -> void:
	var drink: Node3D = of.get_node(^"Drink") as Node3D
	drink.visible = amount > 0.6
	drink.position.y = lerpf(0.151, 0.166, smoothstep(0.6, 1.0, amount))


## Paints a mug anywhere from warm (0) to frozen white (1).
static func chill(of: Node3D, cold: float) -> void:
	var glaze: StandardMaterial3D = of.get_meta(&"glaze")
	var warm: Color = glaze.get_meta(&"warm")
	glaze.albedo_color = warm.lerp(Color("dcecff"), smoothstep(0.1, 1.0, cold) * 0.85)


static func steam_over(of: Node3D) -> CPUParticles3D:
	var steam: CPUParticles3D = PanFeel.make_steam()
	steam.position.y = 0.11
	steam.emission_sphere_radius = 0.022
	steam.amount = 7
	steam.lifetime = 1.3
	steam.scale_amount_min = 1.0
	steam.scale_amount_max = 1.0
	steam.scale_amount_curve = null
	steam.initial_velocity_min = 0.08
	steam.initial_velocity_max = 0.16
	# It throws no shadow, and thins out against whatever it drifts into.
	steam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var soft: StandardMaterial3D = (steam.mesh as QuadMesh).material as StandardMaterial3D
	soft.proximity_fade_enabled = true
	soft.proximity_fade_distance = 0.05
	steam.emitting = true
	of.add_child(steam)
	return steam


static func sword() -> Node3D:
	return PaintedProp.make(SWORD)


## Vale's torch, burning. [code]Fire[/code] is its light.
static func torch() -> Node3D:
	var whole: Node3D = PaintedProp.make(TORCH)
	# Three tongues, each its own height and its own weather.
	var sizes: Array[Vector2] = [Vector2(0.24, 0.42), Vector2(0.17, 0.34), Vector2(0.13, 0.24)]
	var across: Array[float] = [0.0, -0.035, 0.04]
	for i: int in 3:
		var tongue: MeshInstance3D = MeshInstance3D.new()
		tongue.name = "Tongue%d" % i
		var sheet: QuadMesh = _quad(sizes[i], FIRE)
		(sheet.material as ShaderMaterial).set_shader_parameter(&"seed", 3.7 * i)
		(sheet.material as ShaderMaterial).set_shader_parameter(&"speed", 1.9 + 0.5 * i)
		(sheet.material as ShaderMaterial).set_shader_parameter(&"intensity", 0.85)
		(sheet.material as ShaderMaterial).set_shader_parameter(&"core", Color(1.0, 0.74, 0.3))
		tongue.mesh = sheet
		tongue.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tongue.position = Vector3(across[i], 0.27 + sizes[i].y * 0.5, 0.0)
		whole.add_child(tongue)
	var sparks: CPUParticles3D = CPUParticles3D.new()
	sparks.amount = 16
	sparks.lifetime = 1.1
	sparks.local_coords = false
	sparks.direction = Vector3.UP
	sparks.spread = 24.0
	sparks.gravity = Vector3(0.3, 0.7, 0)
	sparks.initial_velocity_min = 0.3
	sparks.initial_velocity_max = 0.9
	sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	sparks.emission_sphere_radius = 0.05
	var bit: QuadMesh = QuadMesh.new()
	bit.size = Vector2(0.009, 0.009)
	var hot: StandardMaterial3D = StandardMaterial3D.new()
	hot.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hot.albedo_color = Color(2.6, 1.1, 0.3)
	hot.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	bit.material = hot
	sparks.mesh = bit
	sparks.position.y = 0.42
	whole.add_child(sparks)
	var fire: OmniLight3D = OmniLight3D.new()
	fire.name = "Fire"
	fire.light_color = Color("ff8a3c")
	fire.light_energy = TORCHLIGHT
	fire.omni_range = 7.0
	# Gentle close to, or it bleaches the hand and face beside it.
	fire.omni_attenuation = 0.35
	fire.position.y = 0.5
	whole.add_child(fire)
	return whole


static func _quad(size: Vector2, shader: Shader) -> QuadMesh:
	var sheet: QuadMesh = QuadMesh.new()
	sheet.size = size
	var coat: ShaderMaterial = ShaderMaterial.new()
	coat.shader = shader
	sheet.material = coat
	return sheet


## A bank of fog with lightning in it, to stand something dark in front of. Its
## colour's alpha is how bright it is.
static func lit_fog() -> MeshInstance3D:
	var fade: Gradient = Gradient.new()
	fade.set_color(0, Color(0.72, 0.84, 1.0, 1.0))
	fade.set_color(1, Color(0.3, 0.45, 0.9, 0.0))
	var soft: GradientTexture2D = GradientTexture2D.new()
	soft.gradient = fade
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(0.5, 0.0)
	var glow: StandardMaterial3D = StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.albedo_texture = soft
	glow.cull_mode = BaseMaterial3D.CULL_DISABLED
	glow.disable_fog = true
	var sheet: QuadMesh = QuadMesh.new()
	sheet.size = Vector2(9.0, 7.0)
	var bank: MeshInstance3D = MeshInstance3D.new()
	bank.mesh = sheet
	bank.material_override = glow
	bank.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return bank
