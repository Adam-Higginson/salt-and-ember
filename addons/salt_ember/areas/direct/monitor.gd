@tool
class_name SeMonitor
extends VBoxContainer
## What a shot shows, at the game's shape, drawn in the editor from the open
## location (nothing is streamed from the game). It shows either the shot it is
## given ("Line's shot": the Script panel gives it the selected line's) or,
## "Live", whatever shot the running game says it is on. A shot that a move
## moves can be scrubbed.
##
## Make one, add it where it goes, and call [method show_line_shot].

const LINE: StringName = &"line"
const LIVE: StringName = &"live"
## The size it is drawn at, design pixels.
const DRAWN: Vector2i = Vector2i(480, 270)
## The least the picture shrinks to in a short host, design pixels tall.
const SMALLEST_PICTURE: int = 48

var _services: SeServices
var _switch: SeSegments
var _screen: AspectRatioContainer
var _picture: TextureRect
var _scrub: HSlider
# The height its host has for it, or 0 for no limit.
var _room: float = 0.0
var _caption: Label
var _notice: SeNotice
var _viewport: SubViewport
var _camera: Camera3D
## The location and shot given for "Line's shot", and what to say with it.
var _location: String = ""
var _shot: String = ""
var _said: String = ""
## What to say with no shot given.
var _hint: String = "Pick a line to see its shot."
## The move scrubbed, if the shot on screen has one.
var _move: ShotMotion.Moving = null
## The shot node on screen, or null.
var _on_screen: Node3D = null
## The live link to the running game, if the workspace has one.
var _link: Object = null
## Where the game's moves have got to, for "Live", and when the moment they
## are of began.
var _played: LiveMoves = LiveMoves.new()
var _moment_began: int = 0
## What the notice's "Open" button was made for, or "".
var _offered: String = ""


## [param first] names the switch's first side, where the host's words differ.
func _init(services: SeServices, first: String = "Line's shot") -> void:
	_services = services
	add_theme_constant_override(&"separation", SeStyle.px(SeStyle.SPACE_XS))
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_switch = SeSegments.new()
	_switch.add_part(LINE, first)
	_switch.add_part(LIVE, "Live", null, "Follow the camera of the running game.")
	_switch.select(LINE)
	_switch.chosen.connect(refresh.unbind(1))
	add_child(_switch)
	_screen = AspectRatioContainer.new()
	_screen.ratio = GameFrame.ASPECT
	_screen.resized.connect(_fit_screen)
	add_child(_screen)
	_picture = TextureRect.new()
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_SCALE
	_screen.add_child(_picture)
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(SeStyle.px(DRAWN.x), SeStyle.px(DRAWN.y))
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_viewport)
	_camera = Camera3D.new()
	_camera.cull_mask = ShotPicture.GAME_LAYERS
	_viewport.add_child(_camera)
	_picture.texture = _viewport.get_texture()
	_scrub = HSlider.new()
	_scrub.step = 0.01
	_scrub.tooltip_text = "Where along the shot's move to look from."
	_scrub.value_changed.connect(_on_scrubbed.unbind(1))
	add_child(_scrub)
	_caption = Label.new()
	_caption.theme_type_variation = &"SeSmall"
	_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# So that its hint shows: a Label ignores the mouse otherwise.
	_caption.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_caption)
	_notice = SeNotice.new()
	add_child(_notice)
	# Deferred: Godot says so in the middle of reloading a location, too.
	services.workspace.edited.connect(refresh, CONNECT_DEFERRED)
	services.workspace.location_changed.connect(refresh.unbind(1))
	services.workspace.running_changed.connect(refresh.unbind(1))


## Shows the shot a script calls [param shot] in [param location], with
## [param caption] under it. "" or "free" means the line has no shot.
func show_line_shot(location: String, shot: String, caption: String = "") -> void:
	_location = location
	_shot = "" if shot == "free" else shot
	_said = caption
	_hint = "The game's own camera: no shot is held here."
	refresh()


## Shows no shot, saying [param hint] instead.
func clear_line_shot(hint: String) -> void:
	_location = ""
	_shot = ""
	_said = ""
	_hint = hint
	refresh()


func mode() -> StringName:
	return _switch.current


func set_mode(wanted: StringName) -> void:
	_switch.select(wanted)
	refresh()


## Follows [param link], Play's link to the running game. Without this, the
## services' own is taken as soon as they have one.
func follow(link: Object) -> void:
	if _link != null or link == null:
		return
	_link = link
	if link.has_signal(&"now_changed"):
		link.connect(&"now_changed", _on_now_changed)
	if link.has_signal(&"running_changed"):
		link.connect(&"running_changed", _on_now_changed.unbind(1))


## Tells it the height its host has for it: the picture shrinks to leave the
## slider and caption in view, and the caption keeps to one line, with all of it
## on hover. 0 lets the picture be as big as its width allows.
func fit_into(height: float) -> void:
	var was_short: bool = _room > 0.0
	_room = height
	var short: bool = _room > 0.0
	if short != was_short:
		_caption.autowrap_mode = TextServer.AUTOWRAP_OFF if short \
				else TextServer.AUTOWRAP_WORD_SMART
		_caption.clip_text = short
		_caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS if short \
				else TextServer.OVERRUN_NO_TRIMMING
		refresh()
	_fit_screen()


## Draws what it should be showing now.
func refresh() -> void:
	# What is under the picture may come or go, which changes the room it has.
	_fit_screen.call_deferred()
	# Looked up here: the link may be given to the services after this is made.
	var found: Variant = _services.get(&"link")
	if found is Object:
		var link: Object = found
		follow(link)
	if not is_inside_tree() or not is_visible_in_tree():
		_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	if mode() == LIVE:
		_refresh_live()
		return
	if _shot.is_empty():
		_say_instead(_hint)
		return
	if _services.workspace.location != _location:
		_say_elsewhere(_location, "Open %s to see this shot.")
		return
	var shot: Node3D = _find(_shot)
	if shot == null:
		_say_instead("There's no shot called “%s” here." % WorkspaceNames.words(_shot))
		return
	_set_scrub(shot)
	_look_from(shot, _scrub.value if _move != null else 0.0)
	if _move == null:
		_say_caption(_said)
		return
	var named: String = "%s%s" % ["%s · " % _said if not _said.is_empty() else "",
			WorkspaceNames.words(String(_move.animation).get_file())]
	var at: String = "%.1f of %.1f s" % [_scrub.value, _move.length]
	# On one line the time leads: it's what a drag changes, and the end is cut.
	_say_caption("%s · %s" % [at, named] if _room > 0.0 else "%s %s" % [named, at])


func se_report() -> Dictionary:
	return {
		"kind": "monitor", "mode": _switch.se_report()["current"],
		"showing": is_instance_valid(_on_screen),
		"shot": String(_on_screen.name) if is_instance_valid(_on_screen) else "",
		"caption": _caption.text if _caption.visible else "",
		"scrub": _scrub.value if _scrub.visible else -1.0,
		"notice": _notice.se_report() if _notice.visible else {},
	}


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and _viewport != null:
		refresh.call_deferred()


# Live: the shot the game says, as far along its move as the game is.
func _refresh_live() -> void:
	var running: bool = _link != null and _link.get(&"running") == true
	if not running:
		_say_instead("Play a moment, and this follows its camera.")
		return
	var now: Dictionary = _link.get(&"now")
	var name: String = str(now.get("shot", ""))
	if name.is_empty() or name == "free":
		_say_instead("The game's own camera: no shot is held now.")
		return
	# A shot of the same name in another location is another shot.
	var inside: Array = now.get("shot_in", [])
	if now.has("shot_in") and inside.is_empty():
		_say_instead("The game has no shot called “%s” to look from." % WorkspaceNames.words(name))
		return
	if not inside.is_empty() and not inside.has(_services.workspace.location):
		_say_elsewhere(str(inside.back()), "The game is in %s. Open it to follow its camera.")
		return
	var shot: Node3D = _find(name)
	if shot == null:
		_say_instead("The game is on “%s”, which isn't in the location open here."
				% WorkspaceNames.words(name))
		return
	_move = null
	_scrub.visible = false
	_take_report()
	var moves: Array[ShotMotion.Moving] = ShotMotion.moves_of(
			_services.editor.edited_root(), shot)
	var names: PackedStringArray = PackedStringArray()
	for move: ShotMotion.Moving in moves:
		names.append(String(move.animation).get_file())
	var latest: String = _played.latest(names)
	for move: ShotMotion.Moving in moves:
		if String(move.animation).get_file() == latest:
			_move = move
	_look_from(shot, _played.reached(latest))
	_say_caption("Live · %s" % WorkspaceNames.words(name))


# The open location's shot a script calls [param id], or null.
func _find(id: String) -> Node3D:
	var root: Node = _services.editor.edited_root()
	if root == null:
		return null
	for thing: WorkspaceThing in SeCatalogDirect.of(_services.catalog) \
			.shots(_services.workspace.location):
		if thing.id == id:
			var found: Node3D = root.get_node_or_null(NodePath(thing.node_path)) as Node3D
			# One that's on its way out can't be looked from.
			return found if found != null and found.is_inside_tree() else null
	return null


func _set_scrub(shot: Node3D) -> void:
	var moves: Array[ShotMotion.Moving] = ShotMotion.moves_of(
			_services.editor.edited_root(), shot)
	var same: bool = _move != null and not moves.is_empty() \
			and _move.animation == moves[0].animation and _on_screen == shot
	_move = moves[0] if not moves.is_empty() else null
	_scrub.visible = _move != null
	if _move != null:
		_scrub.max_value = _move.length
		if not same:
			_scrub.set_value_no_signal(0.0)


func _pose_of(shot: Node3D, at: float) -> ShotPose:
	if _move != null and is_instance_valid(_move.player):
		return ShotMotion.pose_at(shot, _move.player, _move.animation, at)
	return ShotPose.of(shot)


func _look_from(shot: Node3D, at: float) -> void:
	_on_screen = shot
	_offered = ""
	_notice.visible = false
	_screen.visible = true
	_caption.visible = true
	_viewport.world_3d = shot.get_world_3d()
	_pose_of(shot, at).apply_to(_camera)
	_camera.make_current()
	# The editor only draws what changed, so ask for one drawing of this.
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	_picture.queue_redraw()


func _say_caption(text: String) -> void:
	_caption.text = text
	_caption.tooltip_text = text


# Says the shot is somewhere else ([param text] takes the place's name), with a
# button that opens [param location].
func _say_elsewhere(location: String, text: String) -> void:
	# Live asks again as the game goes on: a button replaced under the pointer
	# would lose its click.
	var wanted: String = location + text
	if _notice.visible and _offered == wanted:
		return
	var place: String = SeCatalogPlaces.of(_services.catalog).name_of(location)
	var open: Button = Button.new()
	open.theme_type_variation = &"SeButton"
	open.text = "Open %s" % place
	open.pressed.connect(func() -> void: _services.open_location(location))
	_say_instead(text % place, open)
	_offered = wanted


func _say_instead(text: String, action: Button = null) -> void:
	_on_screen = null
	_offered = ""
	_move = null
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_screen.visible = false
	_scrub.visible = false
	_caption.visible = false
	_notice.visible = true
	_notice.set_content(text, _services.editor.icon(&"Camera3D"), action)


# As tall as the game's shape wants at this width.
func _fit_screen() -> void:
	var tall: float = floorf(_screen.size.x / GameFrame.ASPECT)
	if _room > 0.0:
		var left: float = maxf(_room - _beside_picture(), SeStyle.px(SMALLEST_PICTURE))
		tall = minf(tall, floorf(left))
	if not is_equal_approx(_screen.custom_minimum_size.y, tall):
		_screen.custom_minimum_size.y = tall


# The height of everything but the picture.
func _beside_picture() -> float:
	var taken: float = 0.0
	var gap: int = get_theme_constant(&"separation")
	for node: Node in get_children():
		var control: Control = node as Control
		if control != null and control != _screen and control.visible:
			taken += control.get_combined_minimum_size().y + gap
	return taken


func _on_scrubbed() -> void:
	refresh()


func _on_now_changed() -> void:
	# Whatever is on screen: a move seen now may have ended when Live is shown.
	_take_report()
	if mode() == LIVE:
		refresh()


func _take_report() -> void:
	if _link == null or _link.get(&"running") != true:
		_played.clear()
		return
	# A moment started again puts every shot back, with the game still running.
	var began: int = _link.get(&"moment_msec")
	if began != _moment_began:
		_moment_began = began
		_played.clear()
	var now: Dictionary = _link.get(&"now")
	var clips: Array = now.get("clips", [])
	_played.take(clips)
