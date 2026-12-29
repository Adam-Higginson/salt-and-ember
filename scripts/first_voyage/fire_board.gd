extends "res://scripts/first_voyage/bay_joinery.gd"
## PIT locates the stones relative to the bench. The same board and pot stay in
## place when leaning down to chop or looking into the broth.

const Serving = preload("res://scripts/visuals/stew_serving.gd")
const PIT := Vector3(0, 0.178, -0.125)
const Clay = preload("res://scripts/intro/kitchen_pottery.gd")
const Broth = preload("res://scripts/first_voyage/camp_broth.gd")
const Stream = preload("res://scripts/cleaning/pour.gd")
const PAGE := "res://assets/first_voyage/grans_broth.png"
const JUG := Vector3(0.475, 0.535, 0.412)
const FISH := Vector3(-0.13, 0.642, 0.61)
const KNIFE := Vector3(0.184, 0.624, 0.62)

var jug := Node3D.new()
var lip := Vector3(-0.048, 0.184, 0)
var fish: Array[Node3D] = []
var knife: Node3D
var liquid: MeshInstance3D
var surface := ShaderMaterial.new()
var stream := Stream.new()
var sprig: Node3D
var herb_home: Vector3
var pinch: float = 0.0
var spoon := Node3D.new()
var spoonful: MeshInstance3D
var bowls: Array[Node3D] = []
var flakes: Array[MeshInstance3D] = []
var swirl: float = 0.0
var tilt: float = 0.0
var steam := Serving.wisps(Vector2(0.4, 0.46))
var steam_light: OmniLight3D


func build() -> void:
	light_at(Vector3(-0.14, 0.91, 0.75), 0.32, 0.61)
	var bench: ThirdPartyModel = art(
			"res://assets/third_party/tripo/fireside_driftwood_bench/fireside_driftwood_bench.glb",
			Vector3(0.065, -0.035, 0.556), Vector3(0.607, 0.595, 1.51), PI / 2)
	if bench.model == null:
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
		var length: float = [0.53, 0.38, 0.34, 0.32][fish.size()]
		var part: ThirdPartyModel = art(path, FISH, Vector3(length, 0.06, 0.14) if fillet
				else Vector3(0.074, 0.174, length), 0)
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
	var thyme: ThirdPartyModel = art(
			"res://assets/third_party/tripo/fireside_wild_thyme/fireside_wild_thyme.glb",
			Vector3(-0.257, 0.638, 0.49), Vector3(0.062, 0.235, 0.205), 0)
	if thyme.model != null:
		thyme.basis = Basis(Vector3.UP, 0.77) * Basis(Vector3.BACK, PI / 2)
		thyme.position -= thyme.basis.y * 0.11
		sprig = thyme
	else:
		sprig = art("res://assets/placeholder/households/thyme_bunch.glb",
				Vector3(-0.36, 0.61, 0.456), Vector3(0.17, 0.065, 0.092), -0.3)
	herb_home = sprig.position
	_card()
	_pottery()
	# Lower the work surface and leave a gap for the stones behind it.
	var hearth := Node3D.new()
	add_child(hearth)
	var first: int = get_child_count()
	_pot()
	for child: Node in get_children().slice(first):
		child.reparent(hearth, false)
	hearth.position = PIT


func _card() -> void:
	var at := Vector3(-0.522, 0.805, 0.477)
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
	add_child(jug)
	jug.position = JUG
	var pitcher: ThirdPartyModel = art(
			"res://assets/third_party/tripo/fireside_wave_jug/fireside_wave_jug.glb",
			Vector3.ZERO, Vector3(0.223, 0.298, 0.277), -PI / 2)
	pitcher.reparent(jug, false)
	if pitcher.model != null:
		lip = Vector3(-0.12, 0.27, 0.0)
	else:
		var vessel := Clay.new()
		vessel.glaze = Color("388698")
		vessel.slip = Color("ffd995")
		vessel.scale = Vector3(1.42, 1.68, 1.42)
		jug.add_child(vessel)
		var handle: MeshInstance3D = ring(Vector3.ZERO, 0.065, 0.012, colour("387e84"))
		handle.reparent(vessel, false)
		handle.position = Vector3(0.092, 0.095, 0)
		handle.rotation.x = PI / 2
	for i: int in 2:
		var seat := Vector3(0.418 + 0.213 * i, 0.535, 0.718 - 0.082 * i)
		var wooden: ThirdPartyModel = art(
				"res://assets/third_party/tripo/fireside_wooden_bowl/fireside_wooden_bowl.glb",
				seat, Vector3(0.19, 0.163, 0.194), 0)
		var level: float = 0.088
		if wooden.model != null:
			# The scan rests at an angle. Level the rim before adding soup.
			wooden.rotation.z = PI / 6
			wooden.position += Vector3(0.013, 0.074, 0) - wooden.basis.y * 0.0815
		else:
			level = 0.06
			var bowl := Clay.new()
			bowl.form = Clay.Form.BOWL
			bowl.glaze = Color("c57d46")
			bowl.slip = Color("f6c58a")
			bowl.position = seat
			bowl.scale = Vector3.ONE * 0.88
			add_child(bowl)
		var soup: Node3D = Serving.potful(0.079)
		soup.position = seat + Vector3.UP * level
		add_child(soup)
		var mist: MeshInstance3D = Serving.wisps(Vector2(0.17, 0.21), float(i))
		mist.position.y = 0.1
		soup.add_child(mist)
		bowls.append(soup)
	add_child(stream)
	stream.layers = 1
	stream.drips.layers = 1
	stream.throw = 0.03
	stream.girth = 0.022
	stream.be(Color("a4dfe8"))


func _pot() -> void:
	art("res://assets/third_party/tripo/fireside_stone_campfire/fireside_stone_campfire.glb",
			Vector3(0, 0.012, 0), Vector3(0.84, 0.334, 0.85), 0)
	var kettle: ThirdPartyModel = art(
			"res://assets/third_party/tripo/fireside_iron_pot/fireside_iron_pot.glb",
			Vector3(0, 0.435, 0), Vector3(0.553, 0.295, 0.62), -PI / 2)
	if kettle.model == null:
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
	pool.top_radius = 0.207
	pool.bottom_radius = 0.207
	pool.height = 0.008
	liquid = piece(Vector3.UP * 0.638, pool, surface)
	add_child(steam)
	steam.position.y = 0.895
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
	spoonful = rod(Vector3.ZERO, Vector3.UP * 0.005, 0.046, colour("efad4f"))
	spoonful.hide()
	var ladle: ThirdPartyModel = art(
			"res://assets/third_party/tripo/fireside_ladle/fireside_ladle.glb",
			Vector3.ZERO, Vector3(0.129, 0.163, 0.416), 0)
	if ladle.model != null:
		ladle.reparent(spoon, false)
		# Rotate about the scoop, leaving the handle clear of the rim.
		ladle.basis = Basis(Vector3.UP, -2.12) * Basis(Vector3.RIGHT, 0.57)
		ladle.position = ladle.basis * Vector3(0, -0.054, -0.127)
	else:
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
	pinch = maxf(0.0, pinch - delta)
	sprig.visible = not food.seasoned or pinch > 0.0
	if pinch > 0.0:
		var toss: float = 1.0 - pinch / 0.56
		sprig.position = herb_home.lerp(PIT + Vector3.UP * 0.598, toss)
		sprig.position.y += 0.29 * sin(PI * toss)
		sprig.rotation.y += delta * 4.0
	tilt = move_toward(tilt, 1.0 if pouring else 0.0, delta * 2.6)
	jug.position = JUG.lerp(PIT + Vector3(0.286, 0.968, 0.012), smoothstep(0.0, 0.8, tilt))
	jug.rotation.z = 1.48 * smoothstep(0.32, 1.0, tilt)
	liquid.visible = food.water > 0 and not served
	liquid.position.y = lerpf(0.544, 0.674, food.water)
	liquid.scale = Vector3(1, 0, 1) * lerpf(0.99, 1.0, food.water) + Vector3.UP
	if not served:
		stream.ends_at = PIT.y + liquid.position.y
		stream.cut_at = stream.ends_at
		stream.advance(jug.transform * lip, 1.0 if pouring and tilt > 0.86 else 0.0, 0, delta)
	var tint: Color = Color("88c5cf").lerp(Color("e68629"), 1.0 if served else food.progress())
	surface.set_shader_parameter(&"colour", Color("ffd453") if food.golden() else tint)
	steam.visible = food.heating
	steam.transparency = 1.0 - food.progress()
	steam_light.light_energy = 0.32 if food.golden() else 0.15
	swirl += delta * (4.5 if turning else 0.39)
	for i: int in flakes.size():
		var bit: MeshInstance3D = flakes[i]
		bit.visible = food.heating and (i % 2 == 0 or food.seasoned)
		var a: float = i * 2.4 + swirl * (1.0 + 0.035 * (i % 3))
		bit.position = Vector3(cos(a), 0, sin(a)) * (0.06 + 0.032 * (i % 5))
		bit.position.y = 0.679 + 0.005 * sin(a * 3.0)
		bit.rotation.y = -a + i * 0.42
	spoonful.hide()
	spoon.visible = food.heating
	var rest := Vector3(0.115, 0.657, 0)
	var stir := Vector3(0.122 * cos(swirl), 0.655, 0.122 * sin(swirl))
	spoon.position = spoon.position.lerp(stir if turning else rest, 1.0 - exp(-delta * 14))
	for bowl: Node3D in bowls:
		bowl.visible = served


func serve_portion(portion: int, phase: float, delta: float) -> void:
	spoon.show()
	liquid.show()
	var reach: float = smoothstep(0.0, 0.5, phase) * (1.0 - smoothstep(0.76, 1.0, phase))
	var tip: float = smoothstep(0.45, 0.59, phase) * (1.0 - smoothstep(0.7, 0.85, phase))
	var target: Vector3 = bowls[portion].position
	spoon.position = Vector3(0.04, 0.668, 0).lerp(target - PIT, reach)
	spoon.position.y += 0.185 * sin(PI * phase)
	spoon.rotation.z = -tip * 1.24
	spoonful.position = spoon.position + Vector3.UP * 0.012
	spoonful.visible = phase > 0.03 and phase < 0.56
	spoonful.scale = Vector3.ONE * (1.0 - smoothstep(0.43, 0.56, phase))
	stream.be(Color("f7ac49"))
	stream.ends_at = target.y
	stream.cut_at = target.y
	var flow: float = smoothstep(0.51, 0.58, phase) * (1.0 - smoothstep(0.66, 0.72, phase))
	stream.advance(PIT + spoon.position + Vector3(0.034, -0.026, 0), flow, 0, delta)
	bowls[portion].visible = phase > 0.65
	if portion == 0:
		bowls[1].hide()
