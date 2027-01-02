extends "res://scripts/first_voyage/days/chore.gd"
## The long pan on the inn's fire (#1239): goat's milk and honey, or an ember hen's egg. What
## cooks and how well is the shared [RecipeSession]'s business, as at any other fire. Here are
## only the hands, the pan and what they look like. What you make goes in the bag: have it here,
## or give it to somebody.

## Made for the first time, and worth writing down.
signal learned(recipe: Recipe)

const Notes = preload("res://scripts/first_voyage/field_notes.gd")
const Session = preload("res://scripts/cooking/recipe_session.gd")
const Setup = preload("res://scripts/cooking/station_setup.gd")
const Belongings = preload("res://scripts/first_voyage/home_shelf/belongings.gd")
const PaintedProp = preload("res://scripts/art/painted_prop.gd")
const Pour = preload("res://scripts/cleaning/pour.gd")
const WATER: Shader = preload("res://shaders/liquid_surface.gdshader")
const MILK_OPEN: PackedScene = preload("res://assets/placeholder/night/milk_open.glb")
const HONEY_OPEN: PackedScene = preload("res://assets/placeholder/wild/honey_open.glb")
const EGG_SHELL: PackedScene = preload("res://assets/placeholder/wild/ember_egg.glb")
const EGG_RAW: PackedScene = preload("res://assets/placeholder/wild/egg_raw.glb")
const EGG_DONE: PackedScene = preload("res://assets/placeholder/wild/egg_done.glb")
const MENUS: Array[Setup] = [preload("res://data/cooking/inn_milk.tres"),
		preload("res://data/cooking/inn_egg.tres")]
const CHIME: String = "res://assets/third_party/elevenlabs/kitchen/golden_chime.ogg"
const HONEY: Color = Color(0.95, 0.56, 0.1)
## How near the fire it is offered, and how near somebody a dish is, in metres.
const NEAR: float = 0.7
const IN_REACH: float = 2.0
## How long a pour runs, by item, and how thick, in seconds and metres.
const POURS: Dictionary[StringName, Vector2] = {&"milk": Vector2(1.7, 0.026),
		&"meadow_honey": Vector2(2.1, 0.011)}
## How thick what each hand closes on is, in metres.
const GRIP: float = 0.0145
const BOTTLE: float = 0.036
## How long it waits once done before somebody who has stopped looking is helped out, in seconds.
const LEFT_ON: float = 6.0
## Who will have it, and what they say. The second is for a dish taken off at the golden moment.
const THANKS: Dictionary[StringName, Dictionary] = {
	&"Nell": {&"honeyed_milk": ["That’s kind, love.", "Oh, that’s the way my gran did it."],
			&"ember_eggs": ["Supper, and I never lifted a hand.", "Look at that yolk. You’ve an eye for it, love."]},
	&"Bea": {&"honeyed_milk": ["For me? Sit down, you’re making me nervous.", "Mara’s goats, that. You can taste the cliff."],
			&"ember_eggs": ["Don’t let them see.", "Still glowing. Don’t let them see."]},
}

var session: Session

var _has_just_finished: bool = false
var _player: Player3D
var _notes: Notes
var _people: Callable
var _hens: Callable
var _menu: Setup
var _controls: int = -1
var _holds: Array[HandClasp] = []
var _is_ready_for_more: bool = false
var _is_ending: bool = false
var _done_for: float = 0.0
var _feel: PanFeel
var _stream: Pour = Pour.new()
var _milk: ShaderMaterial = ShaderMaterial.new()
var _egg: Node3D
var _rest: Transform3D
var _body: CharacterModel

@onready var _pan: Node3D = $Pan
@onready var _grip: Marker3D = $Pan/Grip
@onready var _surface: MeshInstance3D = $Pan/Surface
@onready var _out: Marker3D = $Out
@onready var _stand: Marker3D = $Stand
@onready var _back: Marker3D = $Back
@onready var _view: Camera3D = $View
@onready var _face_view: Camera3D = $FaceView
@onready var _pouring: OptionalSound3D = $Pan/Pouring
@onready var _pouring_db: float = _pouring.volume_db
@onready var _sizzle: OptionalSound3D = $Pan/Sizzle
@onready var _sizzle_db: float = _sizzle.volume_db
@onready var _simmer: OptionalSound3D = $Pan/Simmer
@onready var _simmer_db: float = _simmer.volume_db
@onready var _bite: OptionalSound3D = $Back/Bite
@onready var _swallow: OptionalSound3D = $Back/Swallow
@onready var _sigh: OptionalSound3D = $Back/Sigh
@onready var _crack: OptionalSound3D = $Pan/Crack


func _ready() -> void:
	set_process(false)
	_rest = _pan.transform
	_milk.shader = WATER
	_surface.material_override = _milk
	_surface.hide()
	add_child(_stream)
	_stream.layers |= 1
	_stream.drips.layers |= 1
	_stream.flatness = 1.0
	_stream.throw = 0.0
	_stream.wander = 0.004
	_stream.bead = 0.0026


## [param people] gives whoever is about to be given something, by name, and [param hens] the
## hens asleep at the fire.
func setup(player: Player3D, notes: Notes, people: Callable, hens: Callable) -> void:
	_player = player
	_notes = notes
	_people = people
	_hens = hens


func prompt() -> String:
	var dish: Recipe = _carried_dish()
	if dish != null:
		var who: Crewmate = _somebody_near()
		if who != null:
			return "Give %s the %s" % [who.person.display_name, dish.title.to_lower()]
	if not _by_the_fire():
		return ""
	if dish != null:
		return "Have the %s" % dish.title.to_lower()
	var menu: Setup = _can_make()
	return "" if menu == null else "Make %s" % menu.recipes[0].title.to_lower()


func away() -> float:
	return _player.global_position.distance_to(_stand.global_position)


## Whether you are holding a dish out to somebody. Then it comes before talking to them.
func is_offering() -> bool:
	return not prompt().is_empty() and _carried_dish() != null and _somebody_near() != null


func use() -> void:
	var dish: Recipe = _carried_dish()
	if dish == null:
		_start_if_there_is_room(_can_make())
		return
	# One press too many at the pan shouldn’t give the dish away.
	if _has_just_finished:
		return
	var who: Crewmate = _somebody_near()
	if who != null:
		_give(who, dish)
	else:
		_have(dish)


func busy_prompt() -> String:
	if _is_ending or not _is_ready_for_more:
		return ""
	var button: String = InputGlyphs.name_of(&"interact")
	var next: Item = _next_in()
	if next != null:
		return "%s   %s" % [button, _how_to_add(next)]
	return "%s   Take it off the fire" % button if session.ready() else ""


func take(event: InputEvent) -> void:
	if _is_ending or not _is_ready_for_more:
		return
	# Nothing is spent until something goes in the pan, so until then you can leave.
	if (event.is_action_pressed("menu_back") or event.is_action_pressed("ui_cancel")) \
			and not session.has_pieces():
		get_viewport().set_input_as_handled()
		_finish()
	elif event.is_action_pressed("interact"):
		var next: Item = _next_in()
		if next != null:
			_add(next)
		elif session.ready():
			_lift_off()


# The first dish there is everything for.
func _can_make() -> Setup:
	for menu: Setup in MENUS:
		if menu.ingredients.all(func(food: Item) -> bool:
				return Belongings.carried(_player, food.id) > 0):
			return menu
	return null


func _carried_dish() -> Recipe:
	for menu: Setup in MENUS:
		if Belongings.carried(_player, menu.recipes[0].dish.id) > 0:
			return menu.recipes[0]
	return null


func _by_the_fire() -> bool:
	return _player.global_position.distance_to(_stand.global_position) < NEAR


func _somebody_near() -> Crewmate:
	var found: Array[Crewmate] = []
	var all: Array = _people.call()
	found.assign(all)
	for who: Crewmate in found:
		if who.global_position.distance_to(_player.global_position) < IN_REACH:
			return who
	return null


func _next_in() -> Item:
	for food: Item in _menu.ingredients:
		if food not in session.used:
			return food
	return null


func _how_to_add(food: Item) -> String:
	match food.id:
		&"milk":
			return "Pour in the milk"
		&"meadow_honey":
			return "Let the honey run in"
	return "Crack the egg"


# What is made needs a place in the bag, and the last of something leaves one.
func _start_if_there_is_room(menu: Setup) -> void:
	var leaves_one: bool = menu.ingredients.any(func(food: Item) -> bool:
			return Belongings.carried(_player, food.id) == 1)
	if _player.toolbar.is_full() and not leaves_one:
		_notes.tell("There’s no room in my bag for it.", 3.0)
		return
	_start(menu)


func _start(menu: Setup) -> void:
	is_busy = true
	_is_ending = false
	_menu = menu
	session = Session.new(menu, _player.toolbar)
	_done_for = 0.0
	_controls = _player.take_controls()
	# The fire says where they are. Their own feet would argue with it on every step.
	_put(_stand)
	_show_carried(false)
	if _body != null:
		_body.direct(&"Idle", &"loop")
		_take_hold(false, _grip, GRIP)
	_view.make_current()
	_feel = PanFeel.new()
	_feel.position = Vector3.UP * 0.05
	if ResourceLoader.exists(CHIME):
		_feel.chime_sound = load(CHIME) as AudioStream
	_feel.chime_db = -3.0
	# The kettle hangs over it.
	_feel.bubble_height = 0.13
	_pan.add_child(_feel)
	set_process(true)
	await _wait(0.35)
	await _slide(_out.transform)
	_is_ready_for_more = true


# Off the fire to be filled, and back over it to cook.
func _slide(to: Transform3D) -> void:
	var along: Tween = create_tween().set_trans(Tween.TRANS_SINE)
	along.tween_property(_pan, "transform", to, 0.55)
	await along.finished


# What they were carrying is put by while both hands are wanted.
func _show_carried(shown: bool) -> void:
	var stack: CarriedStack3D = _player.get_node_or_null(^"CarriedStack") as CarriedStack3D
	if stack != null:
		stack.put_aside = not shown


# Stood where the fire wants them.
func _put(where: Marker3D) -> void:
	_player.set_physics_process(false)
	_player.velocity = Vector3.ZERO
	_player.global_position = where.global_position
	_player.face_towards(where.global_position - where.global_basis.z)
	_player.reset_physics_interpolation()
	_body = _player.get_node_or_null(^"Model/Character") as CharacterModel


func _take_hold(left: bool, handle: Node3D, thick: float) -> HandClasp:
	var hold: HandClasp = HandClasp.close_on(_body, left, handle, thick)
	if hold == null:
		return null
	hold.body = _stand
	hold.elbow_pole = Vector3(-0.8 if left else 0.8, -0.7, 0.4)
	hold.amount = 0.0
	create_tween().set_trans(Tween.TRANS_SINE).tween_property(hold, "amount", 1.0, 0.35)
	_holds.append(hold)
	return hold


func _let_go(hold: HandClasp) -> void:
	if hold == null:
		return
	_holds.erase(hold)
	var down: Tween = create_tween().set_trans(Tween.TRANS_SINE)
	down.tween_property(hold, "amount", 0.0, 0.3)
	down.tween_callback(hold.queue_free)


func _process(delta: float) -> void:
	session.pan.tick(delta)
	if session.ready() and not session.off_heat:
		_done_for += delta
		if _done_for > LEFT_ON and not _is_ending:
			_lift_off()
	_look()


# The pan as it is: the milk's colour, or the egg as it whitens.
func _look() -> void:
	if _egg != null:
		if session.ready() and _egg.name != &"Done":
			var was: Vector3 = _egg.position
			_egg.queue_free()
			_egg = PaintedProp.make(EGG_DONE)
			_egg.name = &"Done"
			_pan.add_child(_egg)
			_egg.position = was
	elif _surface.visible:
		_milk.set_shader_parameter(&"colour", session.colour().lerp(MENUS[0].ingredients[0].color, 0.4))
		_milk.set_shader_parameter(&"ripple_strength", 0.5 + session.progress())


func _add(food: Item) -> void:
	_is_ready_for_more = false
	if POURS.has(food.id):
		await _pour(food)
	else:
		await _break_in()
	# Spent here, as it lands, and not when the hand went up.
	session.place(food, &"pot")
	if session.heating:
		await _slide(_rest)
		_follow_the_pan()
		# An egg fries. Milk only murmurs.
		_sizzle.volume_db = _sizzle_db
		_simmer.volume_db = _simmer_db
		_play(_sizzle if _egg != null else _simmer)
		_wake_a_hen()
	_is_ready_for_more = true


func _follow_the_pan() -> void:
	var held: ItemInstance = ItemInstance.new(_menu.pan)
	held.contents = session.pan
	_feel.follow_pot(held, _menu.heat)


# Where their left hand hangs, so that what it brings is in it from the start.
func _by_their_side() -> Vector3:
	return _stand.position + _stand.basis * Vector3(-0.24, 0.62, -0.03)


# Out of sight till the hand has closed on it, so nothing rises by itself.
func _bring_out(thing: Node3D, hold: HandClasp) -> void:
	if hold == null:
		return
	thing.hide()
	await _wait(0.36)
	thing.show()


# Tipped about its lip, which stays over the pan, in the left hand.
func _pour(food: Item) -> void:
	var jar: Node3D = PaintedProp.make(MILK_OPEN if food.id == &"milk" else HONEY_OPEN)
	add_child(jar)
	var tall: float = 0.24 if food.id == &"milk" else 0.13
	var grip: Marker3D = Marker3D.new()
	jar.add_child(grip)
	grip.position = Vector3(0, tall * 0.3, 0)
	# Upright in the fist, the palm to the right, where the pan is.
	grip.rotation.y = PI
	var over: Vector3 = _pan.position + Vector3(0.0, 0.2, 0.03)
	var tip: Callable = func(t: float) -> void:
		var lean: Basis = Basis(Vector3.RIGHT, -t * 1.8)
		var lip: Vector3 = over + Vector3(0.10, 0.08, 0.22) * (1.0 - smoothstep(0.0, 0.45, t))
		jar.transform = Transform3D(lean, lip - lean * Vector3(0, tall, -0.03))
	var held: Vector3 = Vector3(0, tall * 0.3, 0)
	var ready: Callable = func(t: float) -> void:
		tip.call(0.0)
		jar.position = (_by_their_side() - held).lerp(jar.position, t)
	ready.call(0.0)
	var hold: HandClasp = _take_hold(true, grip, BOTTLE) if _body != null else null
	await _bring_out(jar, hold)
	var up: Tween = create_tween().set_trans(Tween.TRANS_SINE)
	up.tween_method(ready, 0.0, 1.0, 0.55)
	await up.finished
	var lift: Tween = create_tween().set_trans(Tween.TRANS_SINE)
	lift.tween_method(tip, 0.0, 1.0, 0.75)
	await lift.finished
	_stream.be(food.color if food.id == &"milk" else HONEY)
	_stream.girth = POURS[food.id].y
	# Honey is slow and nearly silent.
	_pouring.pitch_scale = 1.0 if food.id == &"milk" else 0.6
	_pouring.volume_db = _pouring_db if food.id == &"milk" else _pouring_db - 10.0
	_play(_pouring)
	var lasts: float = POURS[food.id].x
	var gone: float = 0.0
	while gone < lasts:
		await get_tree().process_frame
		var delta: float = get_process_delta_time()
		gone += delta
		var rate: float = 0.6 * smoothstep(0.0, 0.2, gone) * (1.0 - smoothstep(lasts - 0.25, lasts, gone))
		_stream.cut_at = _pan.position.y + _surface.position.y
		_stream.ends_at = _stream.cut_at
		_stream.advance(over, rate, 0.0, delta)
		if food.id == &"milk":
			_surface.scale = Vector3.ONE * lerpf(0.3, 1.0, smoothstep(0.05, 0.9, gone / lasts))
			_surface.show()
			_surface.reset_physics_interpolation()
			_milk.set_shader_parameter(&"colour", food.color)
		_milk.set_shader_parameter(&"ripple_strength", 1.6)
	create_tween().tween_property(_pouring, "volume_db", -60.0, 0.25)
	for i: int in 20:
		await get_tree().process_frame
		_stream.advance(over, 0.0, 0.0, get_process_delta_time())
	_stream.clear()
	var away: Tween = create_tween().set_trans(Tween.TRANS_SINE)
	away.tween_method(tip, 1.0, 0.0, 0.5)
	away.tween_method(ready, 1.0, 0.0, 0.5)
	await away.finished
	_let_go(hold)
	jar.queue_free()


# Knocked on the rim, and opened low over the pan.
func _break_in() -> void:
	var egg: Node3D = PaintedProp.make(EGG_SHELL)
	add_child(egg)
	var grip: Marker3D = Marker3D.new()
	egg.add_child(grip)
	grip.position = Vector3(0, 0.03, 0)
	grip.rotation.y = PI
	var rim: Vector3 = _pan.position + Vector3(0.10, 0.085, 0.07)
	egg.position = _by_their_side()
	var hold: HandClasp = _take_hold(true, grip, 0.024) if _body != null else null
	await _bring_out(egg, hold)
	var knock: Tween = create_tween().set_trans(Tween.TRANS_SINE)
	knock.tween_property(egg, "position", rim + Vector3(0.14, 0.12, 0.05), 0.55)
	knock.tween_property(egg, "position", rim + Vector3(0.02, 0.07, 0.02), 0.3)
	knock.tween_property(egg, "position", rim, 0.09)
	knock.tween_callback(_play.bind(_crack))
	knock.tween_property(egg, "position", _pan.position + Vector3(0.02, 0.13, 0.03), 0.35)
	await knock.finished
	egg.hide()
	_egg = PaintedProp.make(EGG_RAW)
	_egg.name = &"Raw"
	_pan.add_child(_egg)
	_egg.position = Vector3(0, 0.10, 0)
	_egg.scale = Vector3(0.3, 1.2, 0.3)
	var drop: Tween = create_tween()
	drop.tween_property(_egg, "position:y", 0.011, 0.11).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	drop.tween_property(_egg, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_ELASTIC) \
			.set_ease(Tween.EASE_OUT)
	await _wait(0.45)
	_let_go(hold)
	await _wait(0.3)
	egg.queue_free()


# Something is cooking, and one of them has noticed.
func _wake_a_hen() -> void:
	var asleep: Array[Hen] = []
	var all: Array = _hens.call()
	asleep.assign(all)
	for hen: Hen in asleep:
		if hen.mood == Hen.Mood.ROOSTING:
			hen.look_up(_pan.global_position)
			return


func _lift_off() -> void:
	_is_ending = true
	session.serve()
	# Nothing is chopped or salted here. The one thing to get right is when it comes off.
	var stars: int = ItemInstance.MAX_QUALITY if session.caught_gold else ItemInstance.MAX_QUALITY - 1
	session.portion.quality = stars
	session.stars = stars
	_feel.show_done(session.portion, PanFeel.GOLD if session.caught_gold else PanFeel.DONE_COLOUR)
	var quiet: Tween = create_tween().set_parallel()
	quiet.tween_property(_sizzle, "volume_db", -60.0, 0.35)
	quiet.tween_property(_simmer, "volume_db", -60.0, 0.35)
	var lift: Tween = create_tween().set_trans(Tween.TRANS_SINE)
	lift.tween_property(_pan, "transform", _out.transform, 0.6)
	await lift.finished
	await _wait(1.0)
	var recipe: Recipe = _menu.recipes[0]
	var bag: Toolbar = _player.toolbar
	# What went in the pan left at least one place empty.
	bag.add(session.portion)
	Game.crafts.grant(Crafts.COOKING, _menu.xp_source, Crafts.share_of_stars(stars),
			_pan.global_position + Vector3.UP * 0.5)
	var is_first: bool = not Game.dialogue.is_set(recipe.learned_by)
	_finish()
	if is_first:
		learned.emit(recipe)
	picked_up.emit(recipe.dish.id)
	worth_keeping.emit()


# Puts everything back and gives them their hands.
func _finish() -> void:
	_has_just_finished = true
	get_tree().create_timer(0.6, false).timeout.connect(func() -> void: _has_just_finished = false)
	_is_ending = true
	_is_ready_for_more = false
	set_process(false)
	for hold: HandClasp in _holds:
		hold.queue_free()
	_holds.clear()
	if _feel != null:
		_feel.queue_free()
		_feel = null
	if _egg != null:
		_egg.queue_free()
		_egg = null
	_surface.hide()
	_sizzle.stop()
	_simmer.stop()
	_pan.transform = _rest
	if _body != null:
		_body.release_pose(0.35)
	_show_carried(true)
	_player.set_physics_process(true)
	_player.camera_rig.camera.make_current()
	_player.give_back_controls(_controls)
	is_busy = false


func _give(who: Crewmate, dish: Recipe) -> void:
	var portion: ItemInstance = _take_out(dish.dish)
	var says: Array = THANKS[StringName(who.person.display_name)][dish.id]
	var line: String = says[1 if portion.quality >= ItemInstance.MAX_QUALITY else 0]
	_player.face_towards(who.global_position)
	who.head.say_now(line)
	worth_keeping.emit()


# In both hands, by the fire, with their eyes shut.
func _have(dish: Recipe) -> void:
	is_busy = true
	_is_ending = true
	_controls = _player.take_controls()
	var portion: ItemInstance = _take_out(dish.dish)
	_put(_back)
	var bowl: Node3D = ItemModel.food(dish.dish, 0.12 if dish.dish.liquid else 0.18)
	add_child(bowl)
	var wide: float = 0.041 if dish.dish.liquid else 0.088
	_show_carried(false)
	if _body != null:
		_body.direct(&"Idle", &"loop")
		for left: bool in [true, false]:
			var side: Marker3D = Marker3D.new()
			bowl.add_child(side)
			side.position = Vector3(0, 0.035 if dish.dish.liquid else 0.012, 0)
			side.rotation.y = PI if left else 0.0
			var hold: HandClasp = _take_hold(left, side, wide)
			if hold != null:
				hold.elbow_pole.y = -1.0
	_face_view.make_current()
	var low: Vector3 = _back.position + _back.basis * Vector3(0, 0.78, -0.26)
	var high: Vector3 = _back.position + _back.basis \
			* (Vector3(0, 1.055, -0.165) if dish.dish.liquid else Vector3(0, 0.95, -0.22))
	bowl.position = low
	await _wait(0.7)
	var face: ShapeFace = _body.get_node_or_null(^"Face") as ShapeFace if _body != null else null
	var lift: Tween = create_tween().set_trans(Tween.TRANS_SINE)
	lift.tween_property(bowl, "position", high, 0.7)
	if dish.dish.liquid:
		lift.parallel().tween_property(bowl, "rotation:z", 0.5, 0.35).set_delay(0.55)
	if face != null:
		lift.parallel().tween_property(face, "closed_amount", 1.0, 0.25).set_delay(0.5)
	await lift.finished
	_play(_swallow if dish.dish.liquid else _bite)
	await _wait(1.3)
	var hearts: Hearts = (_player.get_node(^"Duellist") as Duellist).hearts
	hearts.heal(Eater.halves_from(portion, hearts.max_halves))
	var lower: Tween = create_tween().set_trans(Tween.TRANS_SINE)
	lower.tween_property(bowl, "rotation:z", 0.0, 0.3)
	lower.parallel().tween_callback(_play.bind(_sigh)).set_delay(0.35)
	lower.parallel().tween_property(bowl, "position", low, 0.6)
	if face != null:
		lower.parallel().tween_property(face, "closed_amount", 0.0, 0.3).set_delay(0.35)
	await lower.finished
	await _wait(0.9)
	bowl.queue_free()
	_finish()
	worth_keeping.emit()


func _take_out(dish: Item) -> ItemInstance:
	for i: int in Toolbar.SLOT_COUNT:
		var kept: ItemInstance = _player.toolbar.get_item(i)
		if kept != null and kept.item == dish:
			return _player.toolbar.take_item(i)
	return ItemInstance.new(dish)


func _play(sound: OptionalSound3D) -> void:
	if sound.stream != null:
		sound.play()


func _wait(seconds: float) -> Signal:
	return get_tree().create_timer(seconds, false).timeout
