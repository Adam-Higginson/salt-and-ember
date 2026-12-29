extends "res://scripts/great_mooring/cistern/chamber.gd"

const BENCH: Vector3 = Vector3(-2.5, 0, 6)
const LAUNCH: Vector3 = Vector3(0, 0, 4)
const LAND: Vector3 = Vector3(0, 1.3, -6)
const EXIT: Vector3 = Vector3(0, 1.3, -10)
const BACK_DOOR: Vector3 = Vector3(0, 0, 13.5)
var _tool: Node3D


func build() -> void:
	vault(8, 15)
	spawn = Vector3(0, 0.05, 9)
	deck(Vector3(0, 0, 9), 15, 11, true)
	deck(Vector3(0, 1.3, -7.5), 15, 6, true)
	block(Vector3.DOWN * 3.1, Vector3(15, 0.2, 9), DEEP)
	door(EXIT)
	door(BACK_DOOR, PI)
	if previous == 9:
		spawn = LAND + Vector3.UP * 0.05
		look = LAUNCH
	ring(LAUNCH + Vector3.UP * 2.4, 0.62, Vector3.BACK)
	block(LAUNCH + Vector3.UP * 4.16, Vector3(0.16, 2.38, 0.16), IRON)
	for side: float in [-1, 1]:
		_stores(side)
		prop(MODEL_FERN, Vector3(5.6 * side, 0.34, 8), Vector3.ONE * 0.87, -side)
		var column: Vector3 = Vector3(side * 6.5, 0, 4)
		_rib(column, column + Vector3.UP * 6, 0.58, 0.58, END)
		_rib(column + Vector3.UP * 3.6, column + Vector3(-2.4 * side, 6.3, 0),
				0.52, 0.54, OAK)
		block(column + Vector3.UP * 3.5, Vector3(0.65, 0.32, 0.65), IRON)
		moss(column + Vector3.BACK * 0.27, 0.75, 0.3)
	_rib(Vector3(-6.75, 5.45, 4), Vector3(6.75, 5.45, 4), 0.46, 0.64, END)
	fit(MODEL_PULLEY, LAUNCH + Vector3.UP * 3.61, Vector3(0.72, 1.3, 0.56))
	_lamp(BENCH + Vector3(-0.88, 1.47, 0), 6)
	lamp(BENCH + Vector3(0.28, 1.89, 0.68), Color("ffca83"), 2.38, 1.74)
	barrier(BENCH + Vector3.UP * 0.52, Vector3(2.3, 1.04, 1.2))
	if not fit(MODEL_BENCH, BENCH + Vector3.UP * 0.548, Vector3(2.45, 1.096, 1.28)):
		for side: float in [-1, 1]:
			for front: float in [-1, 1]:
				var leg: Vector3 = BENCH + Vector3(0.99 * side, 0.48, 0.48 * front)
				block(leg, Vector3(0.2, 0.96, 0.2), END)
				block(leg + Vector3.DOWN * 0.32, Vector3(0.23, 0.18, 0.23), IRON)
			block(BENCH + Vector3(0, 0.84, 0.44 * side), Vector3(2.1, 0.26, 0.17), END)
		for i: int in 4:
			block(BENCH + Vector3(0, 1, (i - 1.5) * 0.32), Vector3(2.45, 0.14, 0.31), BOARD)
		block(BENCH + Vector3(0.22, 1.08, 0.16), Vector3(1.64, 0.035, 0.9), Color("344456"))
	block(BENCH + Vector3(-0.31, 0.7, 0.64), Vector3(0.62, 0.76, 0.04), Color("959479"))
	_tool = Node3D.new()
	_tool.position = BENCH + Vector3(0.18, 1.26, 0.12)
	add_child(_tool)
	if prop(MODEL_CLAW, Vector3.ZERO, Vector3(1.43, 1.14, 1.53), PI / 2, _tool):
		# The lower talon and the end of the grip both rest on the leather mat.
		_tool.position = BENCH + Vector3(0.27, 1.297, 0.12)
		_tool.rotation.z = 0.192
	else:
		drum(Vector3.ZERO, 0.15, 1.02, IRON, Vector3.RIGHT, _tool)
		drum(Vector3.LEFT * 0.46, 0.1, 0.51, END, Vector3.RIGHT, _tool)
		for x: float in [-0.67, -0.34, -0.19, 0.31, 0.43]:
			drum(Vector3.RIGHT * x, 0.18, 0.065, GOLD, Vector3.RIGHT, _tool)
		for i: int in 3:
			var finger: Node3D = Node3D.new()
			_tool.add_child(finger)
			finger.rotation.x = TAU * i / 3
			piece(Vector3(0.4, 0.095, 0.095), GOLD, Vector3(0.49, 0.19, 0),
					finger).rotation.z = 0.51
			piece(Vector3(0.26, 0.074, 0.074), GOLD, Vector3(0.77, 0.23, 0),
					finger).rotation.z = -0.48
	_tool.visible = not done("clawshot")
	block(LAUNCH, Vector3(2.3, 0.05, 0.6), GOLD)
	_rib(LAND + Vector3(-7.5, 5.25, 0), LAND + Vector3(7.5, 5.25, 0), 0.28, 0.47, END)
	block(LAND + Vector3.UP * 4.05, Vector3(0.21, 2.42, 0.21), IRON)
	fit(MODEL_PULLEY, LAND + Vector3.UP * 3.75, Vector3(0.83, 1.55, 0.62))
	ring(LAND + Vector3.UP * 2.3, 0.73, Vector3.BACK)
	_lamp(LAND + Vector3(0, 3.4, 0.55), 7)


func _stores(side: float) -> void:
	var centre: Vector3 = Vector3(side * 5.35, 0, 6.3)
	var facing: Basis = Basis(Vector3.UP, -side * PI / 2)
	if fit(MODEL_SHELF, centre + Vector3.UP * 1.38, Vector3(3.3, 2.76, 1.19), facing):
		return
	for x: float in [-0.51, 0.51]:
		for z: float in [-1.51, 1.51]:
			block(centre + Vector3(x, 1.34, z), Vector3(0.13, 2.68, 0.13), END)
	for shelf: int in 4:
		var plank: Vector3 = centre + Vector3.UP * (shelf * 0.7 + 0.18)
		block(plank, Vector3(1.32, 0.14, 3.3), OAK)
		for i: int in 5:
			var at: Vector3 = plank + Vector3(side * -0.18, 0.08, (i - 2) * 0.55)
			match (shelf * 3 + i + int(side)) % 5:
				0, 1:
					for j: int in 3:
						var book: Vector3 = at + Vector3(0, 0.23, (j - 1) * 0.15)
						block(book, Vector3(0.53, 0.46, 0.14), END if j else DARK)
						block(book + Vector3.UP * 0.12, Vector3(0.54, 0.03, 0.14), OAK)
				2:
					drum(at + Vector3.UP * 0.16, 0.16, 0.32, IRON)
					drum(at + Vector3.UP * 0.34, 0.085, 0.1, GOLD)
				3:
					block(at + Vector3.UP * 0.16, Vector3(0.68, 0.32, 0.51), END)
					block(at + Vector3.UP * 0.31, Vector3(0.69, 0.06, 0.52), BOARD)


func arrived() -> void:
	if done("clawshot"):
		equip()


func tick(_delta: float) -> void:
	if rescue():
		return
	if use(BACK_DOOR, "Return to the floats"):
		go(7)
	if not done("clawshot"):
		if use(BENCH, "Take the keeper's clawshot", 2.65):
			mark("clawshot")
			_tool.hide()
			equip()
			say("Look at a ring to catch it. Brass strips line up the shot.", 5)
		return
	if use(EXIT, "Follow the rumbling"):
		go(9)
	var outward: bool = player.position.z > 0.0
	var goal: Vector3 = LAND if outward else LAUNCH
	var hook: Vector3 = goal + Vector3.UP * (2.3 if outward else 2.4)
	var label: String = "Hook the brass ring" if outward else "Hook back to the bench"
	if (outward and near(LAUNCH, 2.4)) or alignment(hook) >= 0.86:
		if sight(hook, label):
			fire(hook, goal)
