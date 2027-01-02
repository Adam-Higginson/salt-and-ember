extends "res://scripts/first_voyage/days/chore.gd"
## Sea kale for the big goat, and then her milk (#1239). She comes and stands by the stool once
## she has been fed. Left and right, by turns and not too fast: she tells you with her ears,
## then she steps off, and then she comes back.
##
## Put the scene where she is to stand, facing along its +Z. The stool is at her left.

const Belongings = preload("res://scripts/first_voyage/home_shelf/belongings.gd")
const HomeGoats = preload("res://scripts/first_voyage/days/home_goats.gd")
const Notes = preload("res://scripts/first_voyage/field_notes.gd")
const Pour = preload("res://scripts/cleaning/pour.gd")
const Props = preload("res://scripts/night/night_props.gd")
const KALE: Item = preload("res://data/items/sea_kale.tres")
const MILK: Item = preload("res://data/items/milk.tres")
## How near her you can put it down, and how near the stool you sit, in metres.
const NEAR: float = 3.6
const BY_THE_STOOL: float = 1.9
## How many squeezes fill the pail: the first time ever, and after that.
const FIRST: int = 20
const AFTER: int = 12
## Quicker than this between two and she minds, in seconds.
const TOO_QUICK: float = 0.26
const WARNS: float = 0.55
## How far into it the kid comes to see, from 0 to 1, and how much it spills.
const KID_AT: float = 0.55
const SPILLS: int = 2
## How far a hand draws down, in metres, and how long it takes, in seconds.
const DRAW: float = 0.05
const DRAW_SECONDS: float = 0.34
## Where the milk stands in the pail, empty and full, in metres.
const LEVELS: Vector2 = Vector2(0.164, 0.212)
const THICK: float = 0.016
## How far to each side and ahead of the seat the boots are, in metres.
const BOOTS: Vector2 = Vector2(0.22, 0.32)

var _goats: HomeGoats
var _player: Player3D
var _notes: Notes
var _step: StickStep = StickStep.new()
var _controls: int = -1
var _holds: Array[HandClasp] = []
var _streams: Array[Pour] = []
var _drawing: PackedFloat32Array = [1.0, 1.0]
var _rests: PackedVector3Array = []
var _next: int = 0
var _wanted: int = AFTER
var _done: int = 0
var _hurry: float = 0.0
var _since: float = 1.0
var _is_off: bool = false
var _kid_came: bool = false
var _letting_go: bool = false

@onready var _seat: Marker3D = $Seat
@onready var _view: Camera3D = $View
@onready var _teats: Array[Node] = $Teats.get_children()
@onready var _pail: Node3D = $Pail
@onready var _milk: MeshInstance3D = $Pail/Milk
@onready var _ring: OptionalSound3D = $Pail/Ring
@onready var _froth: OptionalSound3D = $Pail/Froth


func _ready() -> void:
	set_process(false)
	_milk.material_override = Props.chocolate(14.0)
	(_milk.material_override as ShaderMaterial).set_shader_parameter(&"colour", MILK.color)
	_milk.hide()
	for teat: Node in _teats:
		_rests.append((teat as Node3D).position)
		var stream: Pour = Pour.new()
		add_child(stream)
		stream.position = (teat as Node3D).position
		stream.layers |= 1
		stream.drips.layers |= 1
		stream.be(MILK.color)
		stream.girth = 0.012
		stream.flatness = 1.0
		stream.throw = 0.0
		stream.wander = 0.004
		stream.bead = 0.0024
		_streams.append(stream)


func setup(player: Player3D, notes: Notes, goats: HomeGoats) -> void:
	_player = player
	_notes = notes
	_goats = goats
	# It's on a slope. The seat is as high as the ground their boots are on, not the stool's.
	global_position.y = Footing.under(self, global_position)
	_pail.global_position.y = Footing.under(self, _pail.global_position)
	var boots: Vector3 = _seat.global_position - _seat.global_basis.z * BOOTS.y
	var left: float = Footing.under(self, boots - _seat.global_basis.x * BOOTS.x)
	var right: float = Footing.under(self, boots + _seat.global_basis.x * BOOTS.x)
	_seat.global_position.y = minf(left, right)
	($Stool as Node3D).global_position.y = _seat.global_position.y


func prompt() -> String:
	var nanny: Goat = _goats.nanny
	var here: Vector3 = _player.global_position
	if nanny.mood == Goat.Mood.WAITING and not nanny.is_walking() \
			and here.distance_to(_seat.global_position) < BY_THE_STOOL:
		return "Milk the goat"
	if _would_eat() and here.distance_to(nanny.global_position) < NEAR \
			and Belongings.carried(_player, KALE.id) > 0:
		return "Put down the kale"
	return ""


func use() -> void:
	if _goats.nanny.mood == Goat.Mood.WAITING:
		if not _player.toolbar.has_room_for(ItemInstance.new(MILK)):
			_notes.tell("No room in the bag for a bottle.")
			return
		_sit_down()
	elif Belongings.take(_player, KALE.id):
		var to_her: Vector3 = (_goats.nanny.global_position - _player.global_position) \
				.slide(Vector3.UP).normalized()
		var at: Vector3 = _player.global_position + to_her * 0.7
		at.y = Footing.under(self, at)
		_player.face_towards(at)
		Smell.lay(get_parent(), at, ItemInstance.new(KALE)).shows = false
		worth_keeping.emit()


func busy_prompt() -> String:
	if _letting_go:
		return ""
	if _is_off:
		return "Give her a moment"
	var side: StringName = &"move_left" if _next == 0 else &"move_right"
	return "%s   Squeeze       %s   Leave" % [InputGlyphs.name_of(side),
			InputGlyphs.name_of(&"interact")]


func take(event: InputEvent) -> void:
	if _letting_go:
		return
	if event.is_action_pressed("interact") or event.is_action_pressed("menu_back"):
		_get_up()
		return
	var way: int = _step.read(event)
	if way != 0 and not _is_off:
		_squeeze(0 if way < 0 else 1)


func _would_eat() -> bool:
	return _goats.nanny.mood in [Goat.Mood.GRAZING, Goat.Mood.LYING] and not _goats.is_fed()


func _process(delta: float) -> void:
	_since += delta
	_hurry = maxf(_hurry - delta * 0.35, 0.0)
	for i: int in _teats.size():
		_drawing[i] = minf(_drawing[i] + delta / DRAW_SECONDS, 1.0)
		var down: float = sin(_drawing[i] * PI)
		var teat: Node3D = _teats[i]
		teat.position = _rests[i] + Vector3.DOWN * DRAW * down
		var runs: float = 0.55 * smoothstep(0.08, 0.3, _drawing[i]) \
				* (1.0 - smoothstep(0.55, 0.85, _drawing[i])) if _drawing[i] < 1.0 else 0.0
		_streams[i].cut_at = _pail.position.y + _milk.position.y - _streams[i].position.y
		_streams[i].ends_at = _streams[i].cut_at
		_streams[i].advance(teat.position - _streams[i].position + Vector3.DOWN * 0.045, runs, 0.0,
				delta)
	for hold: HandClasp in _holds:
		hold.amount = move_toward(hold.amount, 0.0 if _is_off or _letting_go else 1.0, delta * 3.5)
	var full: float = clampf(float(_done) / _wanted, 0.0, 1.0)
	_milk.visible = _done > 0
	_milk.position.y = lerpf(_milk.position.y, lerpf(LEVELS.x, LEVELS.y, full),
			1.0 - exp(-5.0 * delta))
	(_milk.material_override as ShaderMaterial).set_shader_parameter(&"ripple_strength",
			1.0 - 0.6 * minf(_since, 1.0))


func _sit_down() -> void:
	is_busy = true
	_letting_go = false
	_is_off = false
	_kid_came = false
	_done = 0
	_next = 0
	_hurry = 0.0
	_since = 1.0
	_wanted = FIRST if Game.dialogue.value(HomeGoats.MILKED) == 0 else AFTER
	_milk.position.y = LEVELS.x
	_controls = _player.take_controls()
	# The seat says where they are. Their own feet would argue with it on every step.
	_player.set_physics_process(false)
	_player.velocity = Vector3.ZERO
	_player.global_position = _seat.global_position
	_player.face_towards(_seat.global_position - _seat.global_basis.z)
	_player.reset_physics_interpolation()
	_goats.nanny.be_held(&"milked")
	var body: CharacterModel = _player.get_node_or_null(^"Model/Character") as CharacterModel
	if body != null:
		body.direct(&"Milk_Sit", &"loop", 0.0, 0.0)
		for i: int in _teats.size():
			var hold: HandClasp = HandClasp.close_on(body, i == 0, _teats[i] as Node3D, THICK)
			if hold != null:
				hold.body = _seat
				hold.elbow_pole = Vector3(-0.7 if i == 0 else 0.7, -0.6, 0.5)
				_holds.append(hold)
	_view.make_current()
	set_process(true)


func _squeeze(side: int) -> void:
	if _drawing[side] < 0.5:
		return
	_drawing[side] = 0.0
	if side != _next:
		return
	if _since < TOO_QUICK:
		_hurry += 0.3
	_since = 0.0
	_next = 1 - side
	_done += 1
	var full: float = float(_done) / _wanted
	# It rings on the bare pail, and softens as it fills.
	_sound(_ring, linear_to_db(clampf(1.0 - full * 1.6, 0.0001, 1.0)), 0.94 + full * 0.2)
	_sound(_froth, linear_to_db(clampf(full * 1.5, 0.0001, 1.0)), 1.06 - full * 0.2)
	if _hurry >= 1.0:
		_step_off()
	elif _hurry >= WARNS:
		_goats.nanny.show_held(&"warn", _goats.nanny.be_held.bind(&"milked"))
	elif full >= KID_AT and not _kid_came:
		_kid_came = true
		_let_the_kid_see()
	if _done >= _wanted:
		_fill_the_bottle()


func _sound(sound: OptionalSound3D, db: float, pitch: float) -> void:
	if sound.stream != null and db > -40.0:
		sound.volume_db = db - 8.0
		sound.pitch_scale = pitch * randf_range(0.97, 1.03)
		sound.play()


func _step_off() -> void:
	_is_off = true
	_hurry = 0.0
	_goats.nanny.step_off(_seat.global_position, func() -> void:
		if is_busy:
			_goats.nanny.be_held(&"milked")
		_is_off = false)


# It wants to know what is in the pail.
func _let_the_kid_see() -> void:
	var kid: GoatKid = _goats.kid
	if kid == null or kid.is_on_top:
		return
	var by: Vector3 = to_global(_pail.position + Vector3(0.16, 0.0, 0.42))
	by.y = Footing.under(self, by)
	kid.visit(by, _pail.global_position, func() -> void:
		if not is_busy or _letting_go:
			return
		_done = maxi(_done - SPILLS, 1)
		_notes.tell("The kid wants to know what’s in the pail.", 3.0)
		var rock: Tween = create_tween().set_trans(Tween.TRANS_SINE)
		for lean: float in [-0.20, 0.12, -0.06, 0.0]:
			rock.tween_property(_pail, "rotation:x", lean, 0.13))


func _fill_the_bottle() -> void:
	_letting_go = true
	Game.dialogue.set_flag(HomeGoats.MILKED, _goats.today())
	Belongings.give(_player, MILK.id)
	await get_tree().create_timer(0.9, false).timeout
	_notes.tell("A bottle of goat’s milk, still warm.", 5.0)
	_up_at_last()
	picked_up.emit(MILK.id)
	worth_keeping.emit()


func _get_up() -> void:
	_letting_go = true
	await get_tree().create_timer(0.25, false).timeout
	_up_at_last()


func _up_at_last() -> void:
	set_process(false)
	for hold: HandClasp in _holds:
		hold.queue_free()
	_holds.clear()
	for i: int in _teats.size():
		(_teats[i] as Node3D).position = _rests[i]
		_drawing[i] = 1.0
		_streams[i].clear()
	_milk.hide()
	_pail.rotation.x = 0.0
	var body: CharacterModel = _player.get_node_or_null(^"Model/Character") as CharacterModel
	if body != null:
		body.release_pose(0.35)
	_player.set_physics_process(true)
	_player.camera_rig.camera.make_current()
	_player.give_back_controls(_controls)
	is_busy = false
	_goats.let_her_go()
