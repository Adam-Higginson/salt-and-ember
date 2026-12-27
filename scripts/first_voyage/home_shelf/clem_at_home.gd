extends Node
## Clem at the hut. Once the boat is sound they're up there whenever you are, and they notice:
## what you bring home, and later what they did about it. They say each thing once.

const HutShelf = preload("res://scripts/first_voyage/home_shelf/hut_shelf.gd")
const ROOF: StringName = &"roof"
## Further than this from both places, nobody sees Clem change over.
const OUT_OF_SIGHT: float = 26.0
const HOME_REACH: float = 5.0

## Asked before Clem goes up: whether they've somewhere else to be.
var wanted_elsewhere: Callable = func() -> bool: return true

var at_home: bool = false

var _clem: Crewmate
var _walker: GroundWalker
var _hut: HutShelf
var _seen: Array[StringName] = []
var _remarked: Array[StringName] = []
var _looking_at: Vector3 = Vector3.INF
var _about: StringName = &""
var _quiet: float = 0.0


func setup(clem: Crewmate, hut: HutShelf) -> void:
	_clem = clem
	_hut = hut
	_walker = clem.get_node(^"Walker") as GroundWalker
	hut.placed.connect(_on_placed)
	hut.changed.connect(_drop_it)
	hut.roof_mended.connect(_on_roof_mended)
	hut.days.changed.connect(func() -> void: _quiet = 1.5)


## Whether Clem should be up here rather than by the boat, with the player where they are now.
func should_be_home() -> bool:
	if wanted_elsewhere.call():
		return false
	var gap: float = _hut.player.global_position.distance_to(_spot())
	return gap < (OUT_OF_SIGHT * 1.6 if not at_home else OUT_OF_SIGHT * 2.0)


func stand_at_home() -> void:
	at_home = true
	_walker.stop()
	_clem.set_present(true)
	_clem.global_position = _spot()
	_clem.face_towards(_hut.points.to_global(Vector3(0.0, 0.0, 3.0)))
	_clem.snap_turn()
	_quiet = 1.2


func leave() -> void:
	at_home = false
	_looking_at = Vector3.INF
	_walker.stop()


func _physics_process(delta: float) -> void:
	if _hut == null or not at_home or not _clem.is_present():
		return
	if _walker.is_walking:
		return
	var here: bool = _hut.is_home(HOME_REACH)
	_clem.face_towards(_looking_at if _looking_at != Vector3.INF else _hut.player.global_position)
	_quiet -= delta
	if _quiet > 0.0 or not here:
		return
	_looking_at = Vector3.INF
	_notice()


# One thing at a time, with a gap after it: something new first, then something they did.
func _notice() -> void:
	for piece: HutPiece in _hut.pieces():
		if _hut.has_piece(piece.id):
			for place: StringName in piece.places:
				if _hut.at(place) == piece and _is_up_here(place) and _hut.is_showing(place) \
						and _key(piece, place) not in _seen:
					_look(piece, place)
					return
	if _hut.roof_is_sound() and ROOF not in _seen:
		_on_roof_mended()
		return
	for piece: HutPiece in _hut.pieces():
		if _hut.settled(piece.id) and _has_seen(piece) and piece.id not in _remarked \
				and not piece.clem_later.is_empty():
			_remarked.append(piece.id)
			_clem.head.say(piece.clem_later)
			_quiet = 8.0
			return
	if _hut.roof_settled() and ROOF not in _remarked:
		_remarked.append(ROOF)
		_clem.head.say("I turned the bucket over. It’s a seat now.")
		_quiet = 8.0


func _on_placed(piece: HutPiece, place: StringName) -> void:
	if _key(piece, place) in _seen:
		return
	if at_home and _is_up_here(place):
		# With no sun on it there's nothing to see yet. They'll say so when there is.
		if _hut.is_showing(place):
			_look(piece, place)
	elif not _is_up_here(place) and not at_home and _clem.is_present() \
			and _clem.global_position.distance_to(_hut.player.global_position) < 14.0:
		_look(piece, place, false)


# Goes over to it, and says what they see.
func _look(piece: HutPiece, place: StringName, walks: bool = true) -> void:
	_seen.append(_key(piece, place))
	_about = place
	var thing: Vector3 = _hut.points.point(place).global_position
	_looking_at = _hut.sunlit_floor(thing) if place == &"Window" else thing
	if walks:
		var room: Transform3D = _hut.points.global_transform
		var near: Vector3 = _looking_at.lerp(_spot(), 0.55)
		near.y = _spot().y
		if near.distance_to(_clem.global_position) > 0.5:
			_walker.walk_to_point(near, (_looking_at - near).slide(room.basis.y.normalized()))
	else:
		_clem.face_towards(_looking_at)
	var lines: PackedStringArray = piece.said_at.get(place, piece.clem_says)
	_clem.head.hush()
	for line: String in lines:
		_clem.head.say(line)
	_quiet = 4.5 * lines.size() + 3.0


# Somewhere with words of its own is worth seeing for itself.
func _key(piece: HutPiece, place: StringName) -> StringName:
	return StringName("%s@%s" % [piece.id, place]) if piece.said_at.has(place) else piece.id


func _has_seen(piece: HutPiece) -> bool:
	return piece.places.any(func(place: StringName) -> bool: return _key(piece, place) in _seen)


# Don't go on about something that's been taken away.
func _drop_it() -> void:
	if _about != &"" and _hut.at(_about) == null:
		_clem.head.hush()
		_about = &""
		_looking_at = Vector3.INF
		_quiet = 2.0


func _on_roof_mended() -> void:
	if not at_home or ROOF in _seen:
		return
	_seen.append(ROOF)
	_looking_at = _hut.points.point(&"RoofDrip").global_position
	_clem.head.hush()
	_clem.head.say("Listen. It’s stopped." if _hut.days.is_raining()
			else "That’s where it drips. It won’t now.")
	_quiet = 6.0


func to_dict() -> Dictionary:
	return {"seen": _names(_seen), "remarked": _names(_remarked)}


func restore(data: Dictionary) -> void:
	_seen = _ids(data.get("seen"))
	_remarked = _ids(data.get("remarked"))
	_looking_at = Vector3.INF


func _spot() -> Vector3:
	return _hut.points.point(&"ClemStands").global_position


func _is_up_here(place: StringName) -> bool:
	return _hut.points.point(place).global_position.distance_to(_spot()) < 12.0


static func _names(ids: Array[StringName]) -> Array[String]:
	var names: Array[String] = []
	for id: StringName in ids:
		names.append(String(id))
	return names


static func _ids(names: Variant) -> Array[StringName]:
	var ids: Array[StringName] = []
	if names is Array:
		var listed: Array = names
		for name_in: Variant in listed:
			ids.append(StringName(str(name_in)))
	return ids
