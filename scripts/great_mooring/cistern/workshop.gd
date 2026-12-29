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
	block(LAUNCH + Vector3.UP * 3.9, Vector3(0.21, 2.8, 0.21), IRON)
	for x: float in [-5.5, -4.7, 4.7, 5.5]:
		block(Vector3(x, 1.6, 6), Vector3(0.22, 3.2, 0.3), END)
		for i: int in 4:
			block(Vector3(x, i * 0.7, 6), Vector3(0.79, 0.2, 1.7), BOARD)
			drum(Vector3(x, i * 0.7 + 0.3, 6), 0.28, 0.35, IRON)
	_lamp(BENCH + Vector3.UP * 3.2, 8)
	block(BENCH + Vector3.UP * 0.52, Vector3(2.3, 1.04, 1.2), OAK, Basis.IDENTITY, true)
	_tool = Node3D.new()
	_tool.position = BENCH + Vector3.UP * 1.32
	add_child(_tool)
	piece(Vector3(1.25, 0.26, 0.35), GOLD, Vector3.ZERO, _tool)
	for side: float in [-1, 1]:
		piece(Vector3(0.56, 0.14, 0.21), GLOW, Vector3(0.51, 0.19 * side, 0),
				_tool).rotation.z = side * 0.7
	_tool.visible = not done("clawshot")
	block(LAUNCH, Vector3(2.3, 0.05, 0.6), GOLD)
	block(LAND + Vector3.UP * 3.7, Vector3(0.3, 3, 0.3), IRON)
	ring(LAND + Vector3.UP * 2.3, 0.73, Vector3.BACK)
	_lamp(LAND + Vector3(0, 3.4, 0.55), 7)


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
