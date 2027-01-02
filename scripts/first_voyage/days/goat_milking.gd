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
const KID_AT: float = 0.4
## After a warning, how long you have to slow down before more haste counts, in seconds.
const GRACE: float = 0.5
const SPILLS: int = 2
## How often it comes after the first time.
const COMES_AGAIN: float = 0.34
## How far a hand draws down, in metres, and how long it takes, in seconds.
const DRAW: float = 0.085
## How long each is, in metres.
const TEAT: float = 0.068
const DRAW_SECONDS: float = 0.34
## Where the milk stands in the pail, empty and full, in metres.
const LEVELS: Vector2 = Vector2(0.164, 0.212)
const THICK: float = 0.016
## How far to each side and ahead of the seat the boots are, in metres.
const BOOTS: Vector2 = Vector2(0.22, 0.32)

## Whether there is anything to be done about her yet.
var is_open: Callable = func() -> bool: return true

var _goats: HomeGoats
var _player: Player3D
var _notes: Notes
var _step: StickStep = StickStep.new()
var _controls: int = -1
var _holds: Array[HandClasp] = []
var _streams: Array[Pour] = []
var _drawing: PackedFloat32Array = [1.0, 1.0]
var _is_dry: Array[bool] = [false, false]
var _rests: PackedVector3Array = []
var _next: int = 0
var _wanted: int = AFTER
var _done: int = 0
var _hurry: float = 0.0
var _grace: float = 0.0
var _is_warned: bool = false
var _since: float = 1.0
var _is_off: bool = false
var _kid_came: bool = false
var _letting_go: bool = false
var _hinted_on: int = -1

@onready var _seat: Marker3D = $Seat
@onready var _view: Camera3D = $View
@onready var _teats: Array[Node] = $Teats.get_children()
@onready var _udder: Node3D = $Udder
@onready var _drawn: Array[Node] = [$Teats/Left/Teat, $Teats/Right/Teat]
## How far above the middle of the hand each begins.
@onready var _hangs: float = ($Teats/Left/Teat as Node3D).position.y
@onready var _pail: Node3D = $Pail
@onready var _milk: MeshInstance3D = $Pail/Milk
@onready var _rings: Array[Node] = [$Pail/Ring, $Pail/RingAgain]
@onready var _froths: Array[Node] = [$Pail/Froth, $Pail/FrothAgain]
@onready var _knock: OptionalSound3D = $Pail/Knock
@onready var _slosh: OptionalSound3D = $Pail/Slosh
@onready var _cork: OptionalSound3D = $Pail/Cork
@onready var _kid_path: Node3D = $KidPath
@onready var _kid_way_out: Node3D = $KidWayOut


func _ready() -> void:
	set_process(false)
	_milk.material_override = Props.chocolate(14.0)
	(_milk.material_override as ShaderMaterial).set_shader_parameter(&"colour", MILK.color)
	_milk.hide()
	for part: Node3D in [_udder, _drawn[0], _drawn[1]] as Array[Node3D]:
		for skin: Node in part.find_children("*", "MeshInstance3D", true, false):
			var drawn: MeshInstance3D = skin as MeshInstance3D
			var paint: StandardMaterial3D = drawn.mesh.surface_get_material(0) as StandardMaterial3D
			paint.vertex_color_use_as_albedo = true
			paint.vertex_color_is_srgb = true
	_show_udder(false)
	for teat: Node in _teats:
		_rests.append((teat as Node3D).position)
		var stream: Pour = Pour.new()
		add_child(stream)
		stream.position = (teat as Node3D).position
		stream.layers |= 1
		stream.drips.layers |= 1
		stream.be(MILK.color)
		stream.girth = 0.03
		stream.flatness = 1.0
		stream.throw = 0.0
		stream.wander = 0.004
		stream.bead = 0.004
		_streams.append(stream)


func setup(player: Player3D, notes: Notes, goats: HomeGoats) -> void:
	_player = player
	_notes = notes
	_goats = goats
	goats.nanny.longed.connect(_hint)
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
			and Belongings.carried(_player, KALE.id) > 0 and nanny.can_walk_to(_before_her()):
		return "Put down the kale"
	return ""


func use() -> void:
	if _goats.nanny.mood == Goat.Mood.WAITING:
		if not _player.toolbar.has_room_for(ItemInstance.new(MILK)):
			_notes.tell("No room in the bag for a bottle.")
			return
		_sit_down()
	elif Belongings.take(_player, KALE.id):
		var at: Vector3 = _before_her()
		_player.face_towards(at)
		var supper: Smell = Smell.lay(get_parent(), at, ItemInstance.new(KALE))
		supper.shows = false
		# It counts as eaten from here, so it isn’t kept as something lying about.
		supper.get_parent().remove_from_group(Pickup3D.GROUP)
		_goats.promise_her_supper(supper)
		worth_keeping.emit()


func busy_prompt() -> String:
	if _letting_go:
		return ""
	if _is_off:
		return "Gently. Give her a moment.       %s   Leave" % InputGlyphs.name_of(&"back")
	# A stick looks the same both ways, so the words say which.
	var side: StringName = &"move_left" if _next == 0 else &"move_right"
	return "%s   Squeeze %s       %s   Leave" % [InputGlyphs.name_of(side),
			"left" if _next == 0 else "right", InputGlyphs.name_of(&"back")]


func take(event: InputEvent) -> void:
	if _letting_go:
		return
	if event.is_action_pressed("menu_back") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_get_up()
		return
	var way: int = _step.read(event)
	if way != 0 and not _is_off:
		_squeeze(0 if way < 0 else 1)


# What she would rather have, once a day, to somebody who hasn't brought any.
func _hint() -> void:
	if not is_open.call() or _hinted_on == _goats.today() or Belongings.carried(_player, KALE.id) > 0:
		return
	_hinted_on = _goats.today()
	_notes.tell("She won’t budge. She keeps sniffing toward the hives.", 5.0)


# Where you would put something down for her.
func _before_her() -> Vector3:
	var to_her: Vector3 = (_goats.nanny.global_position - _player.global_position) \
			.slide(Vector3.UP).normalized()
	var at: Vector3 = _player.global_position + to_her * 0.7
	at.y = Footing.under(self, at)
	return at


func _would_eat() -> bool:
	return _goats.nanny.mood in [Goat.Mood.GRAZING, Goat.Mood.LYING] and not _goats.is_fed() \
			and not _goats.is_promised


func _process(delta: float) -> void:
	_since += delta
	_hurry = maxf(_hurry - delta * 0.35, 0.0)
	_grace = maxf(_grace - delta, 0.0)
	if _hurry <= 0.0:
		_is_warned = false
	for i: int in _teats.size():
		_drawing[i] = minf(_drawing[i] + delta / DRAW_SECONDS, 1.0)
		# The hand whose turn it isn't pulls half as far, and nothing comes.
		var down: float = sin(_drawing[i] * PI) * (0.4 if _is_dry[i] else 1.0)
		var teat: Node3D = _teats[i]
		teat.position = _rests[i] - teat.basis.y * DRAW * down
		var drawn: Node3D = _drawn[i]
		drawn.scale.y = 1.0 + DRAW * down / TEAT
		drawn.position.y = _hangs + DRAW * down
		var runs: float = 0.55 * smoothstep(0.08, 0.3, _drawing[i]) \
				* (1.0 - smoothstep(0.55, 0.85, _drawing[i])) \
				if _drawing[i] < 1.0 and not _is_dry[i] else 0.0
		_streams[i].cut_at = _pail.position.y + _milk.position.y - _streams[i].position.y
		_streams[i].ends_at = _streams[i].cut_at
		_streams[i].advance(teat.position - _streams[i].position - teat.basis.y * 0.04, runs, 0.0,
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
	_show_udder(true)
	_view.make_current()
	set_process(true)


func _squeeze(side: int) -> void:
	if _drawing[side] < 0.5:
		return
	_drawing[side] = 0.0
	_is_dry[side] = side != _next
	if _is_dry[side]:
		return
	if _since < TOO_QUICK and _grace <= 0.0:
		_hurry += 0.3
	_since = 0.0
	_next = 1 - side
	_done += 1
	var full: float = float(_done) / _wanted
	# It rings on the bare pail, and softens as it fills.
	_sound(_rings[_done % 2] as OptionalSound3D, linear_to_db(clampf(1.0 - full * 1.6, 0.0001, 1.0)), 0.94 + full * 0.2)
	_sound(_froths[_done % 2] as OptionalSound3D, linear_to_db(clampf(full * 1.5, 0.0001, 1.0)), 1.06 - full * 0.2)
	if _hurry >= 1.0:
		_step_off()
	elif _hurry >= WARNS and _grace <= 0.0:
		# The moment to slow down comes once, not with every grumble.
		if not _is_warned:
			_is_warned = true
			_grace = GRACE
		_goats.nanny.grumble()
		_goats.nanny.show_held(&"warn", _goats.nanny.be_held.bind(&"milked"))
	elif full >= KID_AT and not _kid_came:
		_kid_came = true
		if _wanted == FIRST or randf() < COMES_AGAIN:
			_let_the_kid_see()
	if _done >= _wanted:
		_fill_the_bottle()


func _sound(sound: OptionalSound3D, db: float, pitch: float) -> void:
	if sound.stream != null and db > -40.0:
		sound.volume_db = db - 2.0
		sound.pitch_scale = pitch * randf_range(0.97, 1.03)
		sound.play()


# Hers, but nobody needs to see it the rest of the day.
func _show_udder(shown: bool) -> void:
	_udder.visible = shown
	for teat: Node in _drawn:
		(teat as Node3D).visible = shown


func _play(sound: OptionalSound3D) -> void:
	if sound.stream != null:
		sound.play()


func _step_off() -> void:
	_is_off = true
	_hurry = 0.0
	# It goes with her.
	_show_udder(false)
	_goats.nanny.step_off(_seat.global_position, func() -> void:
		if is_busy:
			_goats.nanny.be_held(&"milked")
			_show_udder(true)
		_is_off = false)


# It wants to know what is in the pail.
func _let_the_kid_see() -> void:
	var kid: GoatKid = _goats.kid
	if kid == null or kid.is_on_top:
		return
	var way: PackedVector3Array = []
	var from: Vector3 = to_local(kid.global_position)
	if from.x < 1.2 and from.z > -1.0:
		# Not through its mother, and not under the camera.
		var out: Array[Node] = _kid_way_out.get_children()
		if from.x > 0.85 or from.z > 1.2:
			out.pop_front()
		way = _add_marks(way, out)
	way = _add_marks(way, _kid_path.get_children())
	kid.visit(way, _pail.global_position, func() -> void:
		if not is_busy or _letting_go:
			return
		_done = maxi(_done - SPILLS, 1)
		_play(_knock)
		_play(_slosh)
		_notes.tell("The kid wants to know what’s in the pail.", 3.0)
		var rock: Tween = create_tween().set_trans(Tween.TRANS_SINE)
		for lean: float in [-0.20, 0.12, -0.06, 0.0]:
			rock.tween_property(_pail, "rotation:x", lean, 0.13))


func _add_marks(way: PackedVector3Array, marks: Array[Node]) -> PackedVector3Array:
	for mark: Node in marks:
		var at: Vector3 = (mark as Node3D).global_position
		at.y = Footing.under(self, at)
		way.append(at)
	return way


func _fill_the_bottle() -> void:
	_letting_go = true
	Game.dialogue.set_flag(HomeGoats.MILKED, _goats.today())
	Belongings.give(_player, MILK.id)
	# The last squeeze rings out before the cork goes in.
	await get_tree().create_timer(0.45, false).timeout
	_play(_cork)
	await get_tree().create_timer(0.45, false).timeout
	_up_at_last()
	_notes.tell("A bottle of goat’s milk, still warm. Nell would put honey in it.", 6.0)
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
	_show_udder(false)
	_pail.rotation.x = 0.0
	var body: CharacterModel = _player.get_node_or_null(^"Model/Character") as CharacterModel
	if body != null:
		body.release_pose(0.35)
	_player.set_physics_process(true)
	_player.camera_rig.camera.make_current()
	_player.give_back_controls(_controls)
	is_busy = false
	_goats.let_her_go()
