extends Node3D
## What the twins have made of their hut. Bring something home and put it up, and the place
## changes; Clem does something about it by the next morning. It remembers where each thing is
## and since when, and works everything else out from that.

signal changed
## Something has just been put up. Clem comes to see it.
signal placed(piece: HutPiece, place: StringName)
signal roof_mended
## The first thing ever put up, and the button joining its twin, go in the journal.
signal worth_writing(what: StringName)

const Belongings = preload("res://scripts/first_voyage/home_shelf/belongings.gd")
const Days = preload("res://scripts/first_voyage/home_shelf/voyage_days.gd")
const Logbook = preload("res://scripts/first_voyage/logbook.gd")
const Notes = preload("res://scripts/first_voyage/field_notes.gd")
const ShadowArt = preload("res://scripts/first_voyage/home_shelf/shadow_art.gd")
const RoofLeak = preload("res://scripts/first_voyage/home_shelf/roof_leak.gd")
const WOOD: Material = preload("res://assets/placeholder/materials/weathered_wood.tres")
const REACH: float = 1.45
const TIN: StringName = &"Tin"


var points: HutPoints
var days: Days
var player: Player3D
var sun: DirectionalLight3D
## Set while the boat still leaks: what you gather is hers first.
var boat_leaks: Callable = func() -> bool: return true

var _notes: Notes
var _book: Logbook
var _pieces: Array[HutPiece] = []
## What is where: a piece's id by the name of its place.
var _where: Dictionary[StringName, StringName] = {}
## The morning_day each piece was first put up. It stays if the piece is taken away again.
var _since: Dictionary[StringName, int] = {}
var _effects: Dictionary[StringName, Node3D] = {}
var _drawings: Dictionary[StringName, MeshInstance3D] = {}
var _sealed_with: String = ""
var _sealed_day: int = 0
var _leak: RoofLeak
var _mug: Node3D
var _mug_home: Transform3D


func setup(world: ReefWaters, book: Logbook, notes: Notes, with_days: Days) -> void:
	_book = book
	_notes = notes
	days = with_days
	player = world.walk.player
	sun = (world.get_node(^"EveningLight") as EveningLight).sun
	var hideout: Node3D = world.get_node(^"ShrineWood/Hideout") as Node3D
	points = HutPoints.of(world, hideout)
	_pieces = HutPiece.load_all()
	_mug = points.get_parent().get_node_or_null(^"CupNeat") as Node3D
	if _mug == null:
		_mug = hideout.get_node_or_null(^"Shelter/CupNeat") as Node3D
	if _mug != null:
		_mug_home = _mug.global_transform
	_leak = RoofLeak.new()
	add_child(_leak)
	_leak.setup(self, _bucket_in(hideout))
	_build_shelf()
	for piece: HutPiece in _pieces:
		if not piece.drawing.is_empty():
			_drawings[piece.id] = _pin_up(piece.drawing)
	days.changed.connect(refresh)
	refresh()


func piece(id: StringName) -> HutPiece:
	for each: HutPiece in _pieces:
		if each.id == id:
			return each
	return null


func pieces() -> Array[HutPiece]:
	return _pieces


## The piece at [param place], or null.
func at(place: StringName) -> HutPiece:
	var id: StringName = _where.get(place, &"")
	return piece(id)


func has_piece(id: StringName) -> bool:
	return id in _where.values()


## Whether a night has passed since [param id] was first put up, and Clem has had time to do
## something about it.
func settled(id: StringName) -> bool:
	return _since.has(id) and days.morning_day() > _since[id]


func roof_is_sound() -> bool:
	return not _sealed_with.is_empty()


func roof_settled() -> bool:
	return roof_is_sound() and days.morning_day() > _sealed_day


## Whether the player is at the hut.
func is_home(within: float = 6.0) -> bool:
	return player.global_position.distance_to(points.point(&"ClemStands").global_position) < within


func prompt() -> String:
	var place: StringName = _near()
	match place:
		&"":
			return ""
		&"Bed":
			return days.rest_prompt()
		&"RoofDrip":
			return "Press the %s into the leak" % _spare()
	var here: HutPiece = at(place)
	var ready: HutPiece = _can_go(place)
	if ready != null:
		return ready.put_prompt
	if place == TIN:
		return "Look in the tin"
	return here.take_prompt if here != null else ""


func use() -> void:
	var place: StringName = _near()
	if place == &"":
		return
	if place == &"Bed":
		_rest()
		return
	if place == &"RoofDrip":
		seal_roof(_spare())
		return
	var ready: HutPiece = _can_go(place)
	if ready != null:
		put(ready, place)
	elif place == TIN:
		_notes.tell("A feather, a green bead, a tooth, a button. Two of everything." if at(TIN) != null
				else "A feather, a green bead, a tooth. Two of everything, except the button.", 6.0)
	elif at(place) != null:
		take_down(place)


## Puts [param what] up at [param place], out of the player's hands. Returns whether it went.
func put(what: HutPiece, place: StringName) -> bool:
	if not _fits(what, place):
		return false
	if what.keepsake == &"" and not Belongings.take(player, what.item):
		return false
	var first: bool = _since.is_empty()
	_where[place] = what.id
	if not _since.has(what.id):
		_since[what.id] = days.morning_day()
	refresh()
	placed.emit(what, place)
	if what.keepsake != &"":
		worth_writing.emit(what.id)
	elif first:
		worth_writing.emit(&"shelf")
	changed.emit()
	return true


## Takes down what is at [param place], back into the player's hands.
func take_down(place: StringName) -> bool:
	var here: HutPiece = at(place)
	if here == null or here.take_prompt.is_empty():
		return false
	if not Belongings.give(player, here.item):
		_notes.tell("Your arms are full.")
		return false
	_where.erase(place)
	refresh()
	changed.emit()
	return true


## Stops the leak for good with some [param material] left over from the boat.
func seal_roof(material: String) -> bool:
	if roof_is_sound() or boat_leaks.call() or material not in _book.stores:
		return false
	_book.stores.erase(material)
	_sealed_with = material
	_sealed_day = days.morning_day()
	refresh()
	roof_mended.emit()
	changed.emit()
	return true


func to_dict() -> Dictionary:
	var where: Dictionary = {}
	for place: StringName in _where:
		where[String(place)] = String(_where[place])
	var since: Dictionary = {}
	for id: StringName in _since:
		since[String(id)] = _since[id]
	return {"where": where, "since": since, "sealed": _sealed_with, "sealed_day": _sealed_day}


func restore(data: Dictionary) -> void:
	_where.clear()
	_since.clear()
	var where: Dictionary = HomeKeeper.part_of(data, "where")
	for place: Variant in where:
		_where[StringName(str(place))] = StringName(str(where[place]))
	var since: Dictionary = HomeKeeper.part_of(data, "since")
	for id: Variant in since:
		_since[StringName(str(id))] = int(str(since[id]).to_float())
	_sealed_with = str(data.get("sealed", ""))
	_sealed_day = int(str(data.get("sealed_day", 0)).to_float())
	refresh()


## Makes the hut look as it should for what's here and how long it has been.
func refresh() -> void:
	for place: StringName in _effects.keys():
		var showing: Node3D = _effects[place]
		if _where.get(place, &"") != showing.get_meta(&"piece"):
			showing.queue_free()
			_effects.erase(place)
	for place: StringName in _where:
		var here: HutPiece = at(place)
		if here == null or _effects.has(place) or here.effect == null:
			continue
		var effect: Node3D = Node3D.new()
		effect.set_script(here.effect)
		effect.set_meta(&"piece", here.id)
		add_child(effect)
		effect.global_transform = points.point(place).global_transform
		effect.call(&"setup", self, place)
		_effects[place] = effect
	for id: StringName in _drawings:
		_drawings[id].visible = settled(id)
	_leak.refresh()
	_place_mug()


## Whether what's at [param place] has anything to show just now: the amber needs the sun.
func is_showing(place: StringName) -> bool:
	var effect: Node3D = _effects.get(place)
	if effect == null or not effect.has_method(&"sunlight"):
		return effect != null
	var bright: float = effect.call(&"sunlight")
	return bright > 0.3


# The hideout's bucket, or one like it when the hut is somewhere new.
func _bucket_in(hideout: Node3D) -> Node3D:
	var pail := points.get_parent().get_node_or_null(^"RainPail") as Node3D
	if pail != null:
		pail.global_position = points.point(&"Bucket").global_position
		return pail
	var bucket: Node3D = hideout.get_node_or_null(^"Shelter/Bucket") as Node3D
	if bucket == null or hideout.is_ancestor_of(points):
		return bucket
	var another: Node3D = bucket.duplicate() as Node3D
	points.get_parent().add_child(another)
	another.global_position = points.point(&"Bucket").global_position
	return another


## Where light coming in at [param from] lands on the floor, kept inside the hut.
func sunlit_floor(from: Vector3) -> Vector3:
	var room: AABB = points.floor_area
	var frame: Transform3D = points.global_transform
	var start: Vector3 = frame.affine_inverse() * from
	var way: Vector3 = frame.basis.inverse() * -sun.global_basis.z
	var reach: float = (start.y - room.position.y) / maxf(-way.y, 0.12)
	var lands: Vector3 = start + way * reach
	lands = lands.clamp(room.position, room.end)
	return frame * lands


# Clem's mug lives by the bucket until there's a warm patch of floor to put it in.
func _place_mug() -> void:
	if _mug == null:
		return
	_mug.global_transform = _mug_home
	var window: HutPiece = at(&"Window")
	if window != null and settled(window.id):
		var spot: Vector3 = sunlit_floor(points.point(&"Window").global_position)
		_mug.global_position = spot + points.global_basis * Vector3(0.12, 0.06, 0.24)


func _rest() -> void:
	var dark: ColorRect = ColorRect.new()
	dark.color = Color(0.05, 0.04, 0.08, 0.0)
	dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_notes.add_child(dark)
	player.controls_enabled = false
	player.reset_motion()
	var fade: Tween = create_tween()
	fade.tween_property(dark, "color:a", 1.0, 0.8)
	fade.tween_callback(days.rest)
	fade.tween_interval(0.5)
	fade.tween_property(dark, "color:a", 0.0, 1.0)
	fade.tween_callback(func() -> void:
		dark.queue_free()
		player.controls_enabled = true
		changed.emit())


func _fits(what: HutPiece, place: StringName) -> bool:
	if what == null or place not in what.places or _where.has(place) or has_piece(what.id):
		return false
	for needed: StringName in what.needs:
		if not has_piece(needed):
			return false
	if what.keepsake != &"":
		return Game.pockets.has(what.keepsake)
	return Belongings.carried(player, what.item) > 0


# What the player has that could go at [param place] now.
func _can_go(place: StringName) -> HutPiece:
	for each: HutPiece in _pieces:
		if _fits(each, place):
			return each
	return null


# Something left over that would stop the leak, once the boat has had what she needs.
func _spare() -> String:
	if roof_is_sound() or boat_leaks.call() or _book.stores.is_empty():
		return ""
	return _book.stores[0]


# The nearest place with something to do at it. Measured along the floor, or a beam overhead
# would always be out of reach. Somewhere for what's in your hands comes before the rest.
func _near() -> StringName:
	var closest: StringName = &""
	var best: float = INF
	for marker: Node in points.get_children():
		var place: StringName = marker.name
		if not marker is Marker3D or not _has_use(place):
			continue
		var gap: Vector3 = (marker as Marker3D).global_position - player.global_position
		if absf(gap.y) > 2.6:
			continue
		var flat: float = gap.slide(Vector3.UP).length()
		if flat >= REACH:
			continue
		if _can_go(place) == null:
			flat += REACH
		if flat < best:
			best = flat
			closest = place
	return closest


func _has_use(place: StringName) -> bool:
	if place == &"Bed" or place == TIN:
		return true
	if place == &"RoofDrip":
		return not _spare().is_empty()
	var here: HutPiece = at(place)
	return _can_go(place) != null or (here != null and not here.take_prompt.is_empty())


func _pin_up(what: String) -> MeshInstance3D:
	var paper: MeshInstance3D = MeshInstance3D.new()
	var sheet: QuadMesh = QuadMesh.new()
	sheet.size = Vector2(0.44, 0.44)
	var paint: StandardMaterial3D = StandardMaterial3D.new()
	paint.albedo_texture = ShadowArt.drawing(what)
	paint.roughness = 1.0
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	sheet.material = paint
	paper.mesh = sheet
	add_child(paper)
	paper.global_transform = points.point(&"Drawings").global_transform
	paper.translate_object_local(Vector3(0.03, -0.42, 0.0) * _drawings.size() + Vector3(0, 0, 0.02))
	paper.rotate_object_local(Vector3.BACK, -0.06 + 0.13 * _drawings.size())
	return paper


# Two pegs and a plank, until the new hut brings its own.
func _build_shelf() -> void:
	if points.has_meta(&"has_shelf"):
		return
	var shelf: Node3D = Node3D.new()
	add_child(shelf)
	shelf.global_transform = points.point(&"Shelf").global_transform
	var boards: Dictionary[Vector3, Vector3] = {
		Vector3(0, -0.03, 0): Vector3(1.6, 0.05, 0.3),
		Vector3(-0.6, -0.13, -0.08): Vector3(0.06, 0.16, 0.12),
		Vector3(0.6, -0.13, -0.08): Vector3(0.06, 0.16, 0.12),
	}
	for at_point: Vector3 in boards:
		var board: BoxMesh = BoxMesh.new()
		board.size = boards[at_point]
		board.material = WOOD
		var mesh: MeshInstance3D = MeshInstance3D.new()
		mesh.mesh = board
		mesh.position = at_point
		shelf.add_child(mesh)
