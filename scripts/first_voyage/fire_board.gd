extends "res://scripts/first_voyage/bay_joinery.gd"
## PIT locates the stones relative to the bench. The same board and pot stay in
## place when leaning down to chop or looking into the broth.

const Serving = preload("res://scripts/visuals/stew_serving.gd")
## The bank rises half a metre from the fire to the uphill end of the tray.
const RISE := 0.5
const PIT := Vector3(0, 0.178, -0.125)
const Clay = preload("res://scripts/intro/kitchen_pottery.gd")
const Session = preload("res://scripts/cooking/cooking_session.gd")
const Broth = preload("res://scripts/first_voyage/camp_broth.gd")
const Stream = preload("res://scripts/cleaning/pour.gd")
const JUG := Vector3(0.485, 0.535, 0.26)
const FISH := Vector3(-0.13, 0.642, 0.61)
const KNIFE := Vector3(0.224, 0.624, 0.62)

const TRAY := Vector3(-0.79, 0.536, 0.639)
const SALT := Vector3(0.57, 0.536, 0.68)
const BOOK := Vector3(-0.761, 0.919, 0.211)
const CHOP := Vector3(-0.085, 0.606, 0.61)
var stand := Node3D.new()
var cutting_board: Node3D
var tray: Node3D
var salt := Clay.new()
var grains: Array[Node3D] = []
var jug_from: Vector3 = JUG
var pot: Node3D
var highlight := ShaderMaterial.new()
var marked: Node3D
var fish_home: Array[Vector3] = []
var pieces: Node3D
var jug := Node3D.new()
var lip := Vector3(-0.048, 0.184, 0)
var fish: Array[Node3D] = []
var knife: Node3D
var liquid: MeshInstance3D
var surface := ShaderMaterial.new()
var stream := Stream.new()
var sprig: Node3D
var herb_home: Vector3
var toss_from: Vector3
var pinch: float = 0.0
var spoon := Node3D.new()
var spoonful: MeshInstance3D
var bowls: Array[Node3D] = []
var flakes: Array[MeshInstance3D] = []
var swirl: float = 0.0
var tilt: float = 0.0
var flow_rate: float = 0.0
var pour_angle: float = 0.0
var stir_speed: float = 0.0
var ladle_angle: float = 0.0
var lift: float = 0.0
var boiling: float = 0.0
var kindling := Node3D.new()
var drops: Array[MeshInstance3D] = []
var bubbles: Array[MeshInstance3D] = []
var foam_time: float = 0.0
var steam := Serving.wisps(Vector2(0.4, 0.46))
var steam_light: OmniLight3D


var shown: Dictionary[Item, Node3D] = {}
var stages: Dictionary[Item, Item] = {}


func build(food: Session) -> void:
	light_at(Vector3(-0.14, 0.91, 0.75), 0.12, 0.61)
	var bench: ThirdPartyModel = art(
			"res://assets/third_party/tripo/fireside_driftwood_bench/fireside_driftwood_bench.glb",
			Vector3(-0.1, -0.425, 0.484), Vector3(0.991, 0.98, 2.5), PI / 2)
	if bench.model == null:
		var wood: Material = stain("e6b983")
		for i: int in 3:
			box(Vector3(-0.1, 0.509, 0.182 + i * 0.298), Vector3(2.36, 0.052, 0.294), wood)
		for x: float in [-0.62, 0.62]:
			box(Vector3(x, 0.04, 0.55), Vector3(0.108, 0.90, 0.42), bark)
	var board: ThirdPartyModel = art("res://assets/third_party/meshy/chopping_board/model/model.glb",
			Vector3(-0.07, 0.535, 0.59), Vector3(0.42, 0.072, 0.79), PI * 0.5)
	cutting_board = board
	if board.model == null:
		cutting_board = box(Vector3(-0.07, 0.571, 0.59), Vector3(0.79, 0.072, 0.42), oak)
	var blade: ThirdPartyModel = art("res://assets/third_party/meshy/kitchen_knife/model/model.glb",
			KNIFE, Vector3(0.326, 0.074, 0.021), 0)
	knife = blade if blade.model != null else box(KNIFE, Vector3(0.32, 0.054, 0.018), faded)
	if food is Broth:
		_fish_tray()
	else:
		for i: int in food.solids.size():
			var slot := Node3D.new()
			add_child(slot)
			slot.position = food.setup.tray_positions[i]
			shown[food.solids[i]] = slot
	highlight.shader = preload("res://shaders/outline.gdshader")
	highlight.set_shader_parameter(&"outline_color", Color("ffcf64"))
	highlight.set_shader_parameter(&"thickness", 5.0)
	highlight.set_shader_parameter(&"depth_push", 0.001)
	highlight.set_shader_parameter(&"max_width", 0.012)
	_worktop()
	_pottery()
	add_child(kindling)
	kindling.hide()
	var timber := rod(Vector3(-0.17, 0, 0), Vector3(0.17, 0, 0), 0.044, bark)
	timber.reparent(kindling, false)
	for side: float in [-1.0, 1.0]:
		var end := rod(Vector3(0.17 * side, 0, 0), Vector3(0.173 * side, 0, 0), 0.039, oak)
		end.reparent(kindling, false)
	# Support the raised fire on a stone footing that reaches into the bank.
	art("res://assets/placeholder/home_props/cove_stone.glb",
			PIT - Vector3.UP * (RISE + 0.16), Vector3(1.04, RISE + 0.23, 0.94), 0.12, Color("786055"))
	var hearth := Node3D.new()
	add_child(hearth)
	var first: int = get_child_count()
	_pot()
	for child: Node in get_children().slice(first):
		child.reparent(hearth, false)
	hearth.position = PIT


func _fish_tray() -> void:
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
	for part: Node3D in fish:
		fish_home.append(part.position)
	pieces = Node3D.new()
	add_child(pieces)
	var source := sprig as ThirdPartyModel
	for i: int in Broth.HERB_CUTS + 1:
		var piece_node: ThirdPartyModel = art(source.path, Vector3.ZERO, source.fit_size, 0)
		piece_node.reparent(pieces, false)
		piece_node.basis = Basis(Vector3.UP, 0.37 * i) * sprig.basis.scaled(Vector3.ONE * 0.46)
		piece_node.position = Vector3(0.07 * (i - 1), 0, 0.013 * (i % 2))


func model(food: Session, item: Item) -> Node3D:
	if food is Broth:
		var broth := food as Broth
		if item == NetFishing.HERRING:
			return fish[broth.cuts]
		return sprig if broth.herb_cuts == 0 else pieces
	return shown[item]


func centre(food: Session, item: Item) -> Vector3:
	var node: Node3D = model(food, item)
	if food is Broth:
		return node.position + (Vector3.BACK * 0.065 if item == NetFishing.HERRING else Vector3(-0.064, 0, 0.058))
	return node.position + Vector3.UP * 0.048


func _show_tray(food: Session, weight: float) -> void:
	for i: int in food.solids.size():
		var item: Item = food.solids[i]
		var slot: Node3D = shown[item]
		slot.visible = food.available(item)
		if not slot.visible:
			continue
		var stage: Item = food.stage(item)
		if stages.get(item) != stage:
			for child: Node in slot.get_children():
				child.queue_free()
			stages[item] = stage
			var size: Vector3 = food.setup.sizes[i]
			if item != stage:
				size = Vector3(0.19, 0.055, 0.123)
			var part: ThirdPartyModel = art(stage.model_path, Vector3.ZERO, size, 0)
			part.reparent(slot, false)
			if item != stage and not food.can_slice(item) and part.model != null:
				# A finished cut reads as a small pile, even with a single-piece model.
				part.scale = Vector3(0.24, 0.58, 0.29)
				for index: int in 8:
					var morsel := art(stage.model_path, Vector3.ZERO, size * part.scale, 0)
					morsel.reparent(slot, false)
					var angle: float = TAU * index / 8.0
					morsel.position = Vector3(0.064 * cos(angle), 0.002, 0.042 * sin(angle))
					morsel.rotation.y = angle * 2.6
			if part.model == null:
				box(Vector3.UP * size.y * 0.5, size, colour(stage.color.to_html(false))).reparent(slot, false)
		var home: Vector3 = CHOP if food.on_board == item else food.setup.tray_positions[i]
		slot.position = slot.position.lerp(home, weight)


func _worktop() -> void:
	tray = art("res://assets/placeholder/home_props/fish_tray.glb", TRAY, Vector3(0.625, 0.084, 0.403), 0, Color("ab6842"))
	add_child(stand)
	stand.position = BOOK
	stand.rotation = Vector3(-0.27, 0.19, 0)
	for side: float in [-1.0, 1.0]:
		var x: float = side * 0.233
		var leg := box(Vector3(x, -0.067, -0.047), Vector3(0.038, 0.674, 0.036), bark)
		leg.reparent(stand, false)
		rod(BOOK + Vector3(x, 0.1, -0.09), Vector3(BOOK.x + x, 0.535, 0.06), 0.016, bark)
		var stud: Node3D = rod(Vector3(x, -0.309, 0.042), Vector3(x, -0.309, 0.052), 0.012, brass)
		stud.reparent(stand, false)
	box(Vector3(0, -0.31, 0), Vector3(0.903, 0.043, 0.095), bark).reparent(stand, false)
	box(Vector3(0, -0.286, 0.027), Vector3(0.892, 0.016, 0.023), oak).reparent(stand, false)
	salt.form = Clay.Form.BOWL
	salt.glaze = Color("29416a")
	salt.slip = Color("89b4c3")
	salt.position = SALT
	salt.scale = Vector3.ONE * 0.85
	add_child(salt)
	var white: Material = colour("fff5da")
	var heap := SphereMesh.new()
	heap.radius = 0.081
	heap.height = 0.082
	piece(SALT + Vector3.UP * 0.05, heap, white)
	for i: int in 72:
		var axis := Vector3(cos(i * 2.4), 0, sin(i * 2.4))
		var at: Vector3 = SALT + axis * 0.009 * sqrt(i) + Vector3.UP * (0.093 - i * 0.00033)
		var grain := box(at, Vector3.ONE * (0.011 + 0.002 * (i % 3)), white)
		grain.rotation = Vector3(i * 0.4, i * 1.5, i * 0.7)
		if i < 14:
			var fleck := box(at, Vector3.ONE * 0.009, white)
			fleck.hide()
			grains.append(fleck)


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
		var seat := Vector3(0.704 + 0.211 * i, 0.535, 0.46 - 0.073 * i)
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
	pot = kettle
	if kettle.model == null:
		var iron := Clay.new()
		iron.form = Clay.Form.BOWL
		iron.glaze = Color("473737")
		iron.slip = Color("24202a")
		iron.scale = Vector3(1.97, 2.81, 1.97)
		iron.position.y = 0.439
		add_child(iron)
		pot = iron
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
	var glint: Material = colour("fff1be")
	var amber: Material = colour("edab50")
	var bead := SphereMesh.new()
	bead.radius = 0.009
	bead.height = 0.018
	bead.radial_segments = 8
	bead.rings = 4
	for i: int in 14:
		bubbles.append(piece(Vector3.ZERO, bead, glint))
		if i < 6:
			drops.append(piece(Vector3.ZERO, bead, amber))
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


func outline(node: Node3D) -> void:
	if marked == node:
		return
	if marked != null:
		_paint_edge(marked, null)
	marked = node
	if marked != null:
		_paint_edge(marked, highlight)


func _paint_edge(root: Node3D, edge: Material) -> void:
	if root is MeshInstance3D:
		(root as MeshInstance3D).material_overlay = edge
	for child: Node in root.find_children("*", "MeshInstance3D", true, false):
		(child as MeshInstance3D).material_overlay = edge


func set_board(food: Session, delta: float) -> void:
	for grain: Node3D in grains:
		grain.hide()
	var weight: float = 1.0 - exp(-delta * 16.0)
	if not food is Broth:
		_show_tray(food, weight)
		return
	_set_fish(food as Broth, weight, delta)


func _set_fish(food: Broth, weight: float, delta: float) -> void:
	for i: int in fish.size():
		var part: Node3D = fish[i]
		part.visible = not food.fish_added and i == food.strokes(food.solids[0])
		var offset := Vector3.ZERO if food.on_board == NetFishing.HERRING else Vector3(-0.664, -0.048, 0.103)
		part.position = part.position.lerp(fish_home[i] + offset, weight)
	var place := Vector3(0.046, 0.636, 0.611) if food.on_board == Broth.THYME else herb_home + Vector3(-0.517, -0.024, -0.034)
	if pinch <= 0.0:
		sprig.position = sprig.position.lerp(place, weight)
	pinch = maxf(0.0, pinch - delta)
	if pinch > 0.0:
		var toss: float = 1.0 - pinch / 0.56
		sprig.position = toss_from.lerp(PIT + Vector3.UP * 0.598, toss)
		sprig.position.y += 0.29 * sin(PI * toss)
		sprig.rotation.y += delta * 4.0
	var show_herb: bool = not food.has_herbs() or pinch > 0.0
	sprig.visible = show_herb and food.herb_cuts == 0
	pieces.position = sprig.position
	pieces.visible = show_herb and food.herb_cuts > 0
	for i: int in pieces.get_child_count():
		(pieces.get_child(i) as Node3D).visible = i <= food.herb_cuts


func toss_thyme() -> void:
	toss_from = sprig.position
	pinch = 0.56


func fill_bowls(food: Session) -> void:
	for bowl: Node3D in bowls:
		if food.setup != null:
			for part: Node in bowl.get_children():
				if part is MeshInstance3D and (part as MeshInstance3D).mesh is CylinderMesh:
					(part as MeshInstance3D).material_override = surface
			spoonful.material_override = surface
			for drop: MeshInstance3D in drops:
				drop.material_override = surface
		var garnish := bowl.get_node(^"Garnish") as Node3D
		garnish.visible = food.has_pieces() and food.has_herbs()
		if garnish.visible:
			continue
		# Keep a strained stock clear and leave absent herbs out of plain soup.
		for i: int in 6:
			var herb: bool = i % 2 == 1
			if (herb and not food.has_herbs()) or (not herb and not food.has_pieces()):
				continue
			var bit := flakes[i].duplicate() as MeshInstance3D
			bowl.add_child(bit)
			bit.show()
			bit.scale *= 0.48
			bit.position = Vector3(0.037, 0.002, 0).rotated(Vector3.UP, i * 2.4)


func arrange(food: Session, delta: float, pouring: bool, turning: bool, served: bool, held: bool) -> void:
	if not pouring and tilt <= 0.0:
		jug_from = JUG
	tilt = move_toward(tilt, 1.0 if pouring else 0.0, delta * 2.6)
	jug.position = jug_from.lerp(PIT + Vector3(0.286, 0.968, 0.012), smoothstep(0.0, 0.8, tilt))
	jug.rotation.z = (0.39 + 1.09 * pour_angle) * smoothstep(0.32, 1.0, tilt)
	flow_rate = smoothstep(0.18, 1.0, pour_angle) if held and pouring and tilt > 0.86 else 0.0
	liquid.visible = food.water > 0 and not served
	liquid.position.y = lerpf(0.544, 0.674, food.water)
	liquid.scale = Vector3(1, 0, 1) * lerpf(0.99, 1.0, food.water) + Vector3.UP
	if not served:
		stream.ends_at = PIT.y + liquid.position.y
		stream.cut_at = stream.ends_at
		stream.advance(jug.transform * lip, flow_rate, 0, delta)
	var tint: Color = Color("88c5cf").lerp(food.colour(), 1.0 if served else food.progress())
	surface.set_shader_parameter(&"colour", tint.lerp(Color("ffcb4a"), 0.52) if food.golden() else tint)
	steam.visible = food.heating
	steam.transparency = 1.0 - food.progress()
	steam_light.light_energy = 0.32 if food.golden() else 0.15
	swirl += delta * (stir_speed * 0.78 if turning else 0.39)
	_boil(food, delta, served)
	for i: int in flakes.size():
		var bit: MeshInstance3D = flakes[i]
		var herb: bool = i % 2 != 0
		bit.visible = food.heating and (food.has_herbs() if herb else food.has_pieces())
		bit.scale.x = (1.9 - food.strokes(food.solids[food.solids.size() - 1]) * 0.45) if herb else 2.8 - 0.38 * food.strokes(food.solids[0])
		var a: float = i * 2.4 + swirl * (1.0 + 0.035 * (i % 3))
		bit.position = Vector3(cos(a), 0, sin(a)) * (0.06 + 0.032 * (i % 5))
		bit.position.y = 0.679 + 0.005 * sin(a * 3.0)
		bit.rotation.y = -a + i * 0.42
	spoonful.hide()
	spoon.visible = food.heating
	var rest := Vector3(0.115, 0.657, 0)
	var stir := Vector3(0.093 * cos(ladle_angle), 0.655 + lift * 0.12, 0.093 * sin(ladle_angle))
	spoon.position = spoon.position.lerp(stir if turning else rest, 1.0 - exp(-delta * 14))
	if turning and lift > 0.12:
		spoonful.show()
		spoonful.position = spoon.position + Vector3.UP * 0.012
	for bowl: Node3D in bowls:
		bowl.visible = served


func _boil(food: Session, delta: float, served: bool) -> void:
	foam_time += delta * (1.15 + boiling * 2.7)
	var splashing: bool = absf(stir_speed) > 6.0 or flow_rate > 0.55
	for i: int in bubbles.size():
		var bead: MeshInstance3D = bubbles[i]
		var phase: float = fposmod(foam_time + i * 0.39, 1.0)
		var direction := Vector3.RIGHT.rotated(Vector3.UP, i * 2.4 + swirl * 0.4)
		bead.visible = food.heating and i < 3 + int(boiling * 10.0 + food.progress())
		bead.position = direction * (0.07 + 0.027 * (i % 5)) + Vector3.UP * 0.674
		bead.scale = Vector3.ONE * (0.1 + sin(PI * phase) * (0.6 + boiling))
		if i < drops.size():
			var drop: MeshInstance3D = drops[i]
			drop.visible = not served and splashing and food.water > 0.2
			drop.position = direction * (0.07 + phase * 0.245)
			drop.position.y = liquid.position.y + 0.125 * sin(PI * phase) - 0.11 * phase * phase
			drop.scale = Vector3.ONE * (1.0 - phase * 0.68)


func rub(at: Vector3, fraction: float, offset: float) -> void:
	for i: int in grains.size():
		var t: float = clampf(fraction * 1.6 - 0.6 * i / grains.size(), 0.0, 1.0)
		grains[i].show()
		grains[i].position = at + Vector3(offset * (1.0 - t) + cos(i * 2.4) * (0.015 + t * 0.045),
				0.245 * (1.0 - t * t), sin(i * 2.4) * (0.012 + t * 0.033))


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
