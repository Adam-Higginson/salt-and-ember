extends "res://scripts/first_voyage/bay_joinery.gd"
## All positions are relative to the stones. The same board and pot stay in
## place when leaning down to chop or looking into the broth.

const Clay = preload("res://scripts/intro/kitchen_pottery.gd")
const Broth = preload("res://scripts/first_voyage/camp_broth.gd")
const Stream = preload("res://scripts/cleaning/pour.gd")
const PAGE := "res://assets/first_voyage/grans_broth.png"
const JUG := Vector3(0.49, 0.535, 0.36)
const FISH := Vector3(-0.13, 0.642, 0.61)
const KNIFE := Vector3(0.184, 0.624, 0.62)

var jug := Clay.new()
var fish: Array[Node3D] = []
var knife: Node3D
var liquid: MeshInstance3D
var surface := ShaderMaterial.new()
var stream := Stream.new()
var sprig: Node3D
var spoon := Node3D.new()
var bowls: Array[MeshInstance3D] = []
var flakes: Array[MeshInstance3D] = []
var swirl: float = 0.0
var tilt: float = 0.0
var steam_light: OmniLight3D


func build() -> void:
	light_at(Vector3(-0.14, 0.91, 0.75), 0.32, 0.61)
	var wood: Material = stain("e6b983")
	for i: int in 3:
		box(Vector3(0.072, 0.509, 0.374 + i * 0.184), Vector3(1.346, 0.052, 0.18), wood)
	for x: float in [-0.62, 0.62]:
		box(Vector3(x, 0.18, 0.55), Vector3(0.108, 0.62, 0.42), bark)
	var board: ThirdPartyModel = art("res://assets/third_party/meshy/chopping_board/model/model.glb",
			Vector3(-0.11, 0.535, 0.59), Vector3(0.42, 0.072, 0.79), PI * 0.5)
	if board.model == null:
		box(Vector3(-0.11, 0.571, 0.59), Vector3(0.79, 0.072, 0.42), oak)
	for path: String in [NetFishing.HERRING.model_path, NetFishing.HERRING.cut_stages[0],
			NetFishing.HERRING.cut_stages[1], "res://assets/third_party/meshy/herring/stages/fillet.glb"]:
		var fillet: bool = fish.size() == 3
		var length: float = [0.47, 0.38, 0.34, 0.32][fish.size()]
		var part: ThirdPartyModel = art(path, FISH, Vector3(length, 0.06, 0.14) if fillet
				else Vector3(0.074, 0.15, length), 0)
		if not fillet:
			part.basis = Basis(Vector3.UP, PI / 2) * Basis(Vector3.BACK, PI / 2)
			part.position.z -= 0.075
		else:
			part.position.y -= 0.035
		if part.model == null:
			var stub: MeshInstance3D = box(FISH, Vector3(length, 0.065, 0.12), sea)
			fish.append(stub)
		else:
			fish.append(part)
	var blade: ThirdPartyModel = art("res://assets/third_party/meshy/kitchen_knife/model/model.glb",
			KNIFE, Vector3(0.326, 0.074, 0.021), 0)
	knife = blade if blade.model != null else box(KNIFE, Vector3(0.32, 0.054, 0.018), faded)
	sprig = art("res://assets/placeholder/households/thyme_bunch.glb",
			Vector3(-0.36, 0.61, 0.456), Vector3(0.17, 0.065, 0.092), -0.3)
	_card()
	_pottery()
	_pot()


func _card() -> void:
	var at := Vector3(-0.565, 0.763, 0.313)
	var plank: MeshInstance3D = box(at, Vector3(0.324, 0.49, 0.036), bark)
	plank.rotation.x = -0.32
	var paper := QuadMesh.new()
	paper.size = Vector2(0.291, 0.437)
	var ink := StandardMaterial3D.new()
	ink.albedo_texture = preload(PAGE)
	ink.roughness = 1.0
	var note: MeshInstance3D = piece(at + plank.basis.z * 0.02, paper, ink)
	note.basis = plank.basis
	var pin: Vector3 = note.position + note.basis.y * 0.20
	rod(pin, pin + note.basis.z * 0.01, 0.012, brass)


func _pottery() -> void:
	jug.glaze = Color("388698")
	jug.slip = Color("ffd995")
	jug.scale = Vector3(1.42, 1.68, 1.42)
	jug.position = JUG
	add_child(jug)
	var handle: MeshInstance3D = ring(Vector3.ZERO, 0.065, 0.012, colour("387e84"))
	handle.reparent(jug, false)
	handle.position = Vector3(0.092, 0.095, 0)
	handle.rotation.x = PI / 2
	for i: int in 2:
		var bowl := Clay.new()
		bowl.form = Clay.Form.BOWL
		bowl.glaze = Color("c57d46")
		bowl.slip = Color("f6c58a")
		bowl.position = Vector3(0.413 + 0.217 * i, 0.535, 0.69 - 0.07 * i)
		bowl.scale = Vector3.ONE * 0.88
		add_child(bowl)
		var soup: MeshInstance3D = rod(bowl.position + Vector3.UP * 0.053,
				bowl.position + Vector3.UP * 0.06, 0.089, colour("e39532", 0.23))
		bowls.append(soup)
	add_child(stream)
	stream.layers = 1
	stream.drips.layers = 1
	stream.throw = 0.03
	stream.girth = 0.022
	stream.be(Color("a4dfe8"))


func _pot() -> void:
	var iron := Clay.new()
	iron.form = Clay.Form.BOWL
	iron.glaze = Color("473737")
	iron.slip = Color("24202a")
	iron.scale = Vector3(1.97, 2.81, 1.97)
	iron.position.y = 0.439
	add_child(iron)
	for side: int in [-1, 1]:
		var ear: MeshInstance3D = ring(Vector3(side * 0.279, 0.626, 0), 0.052, 0.012, colour("38292a"))
		ear.rotation.x = 0.48
	surface.shader = preload("res://shaders/liquid_surface.gdshader")
	surface.set_shader_parameter(&"ripple_scale", 11.0)
	surface.set_shader_parameter(&"ripple_strength", 1.0)
	var pool := CylinderMesh.new()
	pool.radial_segments = 64
	pool.top_radius = 0.214
	pool.bottom_radius = 0.214
	pool.height = 0.008
	liquid = piece(Vector3.UP * 0.638, pool, surface)
	steam_light = light_at(Vector3(0, 0.91, 0.08), 0.18, 0.8)
	for i: int in 18:
		var flake := SphereMesh.new()
		flake.radius = 0.014
		flake.height = 0.018
		var bit: MeshInstance3D = piece(Vector3.ZERO, flake,
				colour("608535" if i % 2 else "ffd8a8"))
		bit.scale.x = 1.7
		flakes.append(bit)
	add_child(spoon)
	var grip: MeshInstance3D = rod(Vector3.ZERO, Vector3(0.22, 0.28, 0.14), 0.011, oak)
	grip.reparent(spoon, false)
	var scoop := Clay.new()
	scoop.glaze = Color("b86c38")
	scoop.form = Clay.Form.BOWL
	scoop.scale = Vector3.ONE * 0.43
	spoon.add_child(scoop)


func arrange(food: Broth, delta: float, pouring: bool, turning: bool, served: bool) -> void:
	for i: int in fish.size():
		fish[i].visible = not served and not food.heating and i == food.cuts
	sprig.visible = not food.seasoned
	tilt = move_toward(tilt, 1.0 if pouring else 0.0, delta * 2.6)
	jug.position = JUG.lerp(Vector3(0.368, 0.92, 0.012), smoothstep(0.0, 0.8, tilt))
	jug.rotation.z = 1.81 * smoothstep(0.32, 1.0, tilt)
	liquid.visible = food.water > 0 and not served
	liquid.position.y = lerpf(0.526, 0.639, food.water)
	liquid.scale = Vector3(1, 0, 1) * lerpf(0.71, 1.0, food.water) + Vector3.UP
	stream.ends_at = liquid.position.y
	stream.cut_at = liquid.position.y
	stream.advance(jug.transform * Vector3(-0.048, 0.184, 0), 1.0 if pouring and tilt > 0.86 else 0.0, 0, delta)
	var tint: Color = Color("88c5cf").lerp(Color("e68629"), food.progress())
	surface.set_shader_parameter(&"colour", Color("ffd453") if food.golden() else tint)
	steam_light.light_energy = 0.32 if food.golden() else 0.15
	swirl += delta * (4.5 if turning else 0.39)
	for i: int in flakes.size():
		var bit: MeshInstance3D = flakes[i]
		bit.visible = food.heating and (i % 2 == 0 or food.seasoned)
		var a: float = i * 2.4 + swirl
		bit.position = Vector3(cos(a), 0, sin(a)) * (0.06 + 0.032 * (i % 5))
		bit.position.y = 0.644 + 0.005 * sin(a * 3.0)
		bit.rotation.y = -a
	spoon.visible = food.heating
	spoon.position = Vector3(0.12 * cos(swirl), 0.615, 0.12 * sin(swirl)) if turning else Vector3(0.13, 0.617, 0)
	for bowl: MeshInstance3D in bowls:
		bowl.visible = served
