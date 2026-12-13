class_name InventoryDoll
extends Control
## The player's character standing in the inventory screen (#546): a live
## [CharacterModel] in a little studio of its own (a [SubViewport] with its own
## world, camera and lamps), drawn small on the canvas. Drag it with the mouse,
## or push the right stick or hold a bumper, to turn them round. It stays where
## you leave it.

## How many pixels the studio is drawn at, for each canvas pixel it covers.
const PIXELS_PER_UNIT: int = 5
## How far a pixel of mouse drag turns them, in radians.
const DRAG_TURN: float = 0.03
## How fast the stick or a bumper turns them, in radians a second.
const STICK_TURN: float = 3.5
## The camera's lens, and how much height it frames, in metres: the kid with
## a little air above their head and below their feet.
const FOV: float = 18.0
const FRAMED_HEIGHT: float = 1.62
const LOOK_HEIGHT: float = 0.72

var _studio: SubViewport
var _pivot: Node3D
var _figure: CharacterModel = null
var _sling: PanSling = null
var _dragging: bool = false


func _ready() -> void:
	mouse_default_cursor_shape = Control.CURSOR_DRAG
	_studio = SubViewport.new()
	_studio.name = "Studio"
	_studio.own_world_3d = true
	_studio.transparent_bg = true
	_studio.msaa_3d = Viewport.MSAA_4X
	_studio.size = Vector2i(size) * PIXELS_PER_UNIT
	_studio.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_studio)
	_build_studio()
	var picture: TextureRect = TextureRect.new()
	picture.name = "Picture"
	picture.texture = _studio.get_texture()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(picture)


func _process(delta: float) -> void:
	var turn: float = Input.get_axis("camera_left", "camera_right")
	if Input.is_joy_button_pressed(0, JOY_BUTTON_LEFT_SHOULDER):
		turn -= 1.0
	if Input.is_joy_button_pressed(0, JOY_BUTTON_RIGHT_SHOULDER):
		turn += 1.0
	if not is_zero_approx(turn):
		turn_by(clampf(turn, -1.0, 1.0) * STICK_TURN * delta)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var button: InputEventMouseButton = event as InputEventMouseButton
		if button.button_index == MOUSE_BUTTON_LEFT:
			_dragging = button.pressed
			accept_event()
	elif event is InputEventMouseMotion and _dragging:
		turn_by((event as InputEventMouseMotion).relative.x * DRAG_TURN)
		accept_event()


## How far they've been turned from facing you, in radians.
func turned() -> float:
	return _pivot.rotation.y


## Turns them by [param radians]: positive brings their front to your right.
func turn_by(radians: float) -> void:
	_pivot.rotation.y = wrapf(_pivot.rotation.y + radians, -PI, PI)


## Shows the kid built from [param parts], in [param outfit_name], or in only
## what their model was made in when [param undressed]. Built once: asking for
## the same again keeps the figure (and how far it's turned).
func show_kid(parts: CharacterParts, outfit_name: StringName, undressed: bool) -> void:
	if _figure != null:
		if _figure.parts_override == parts and _figure.undressed == undressed:
			# Assigning dresses the model again, even in the same clothes.
			if _figure.outfit_name != outfit_name:
				_figure.outfit_name = outfit_name
			return
		_pivot.remove_child(_figure)
		_figure.queue_free()
	_figure = CharacterModel.new()
	_figure.name = "Figure"
	_figure.parts_override = parts
	_figure.outfit_name = outfit_name
	_figure.undressed = undressed
	_pivot.add_child(_figure)


## The figure standing there, or null before [method show_kid].
func figure() -> CharacterModel:
	return _figure


## Hangs a copy of the player's slung pan, [param pan] on [param sling], on the
## figure's back, or takes it off (null). Nothing to hang it on without the art.
func wear_pan(pan: Node3D, sling: PanSling) -> void:
	# The screen redraws often: leave the one that's already hanging there.
	if pan != null and is_instance_valid(_sling) and _figure != null \
			and _sling.get_parent() == _figure.back:
		return
	if is_instance_valid(_sling):
		_sling.get_parent().remove_child(_sling)
		_sling.queue_free()
	_sling = null
	if pan == null or _figure == null or _figure.back == null:
		return
	var source: ThirdPartyModel = pan.get_node_or_null("PanModel") as ThirdPartyModel
	if source == null:
		return
	_sling = PanSling.new()
	_sling.pan_position = sling.pan_position
	_sling.lean_degrees = sling.lean_degrees
	_sling.tip_degrees = sling.tip_degrees
	_sling.pan_scale = sling.pan_scale
	_sling.strap_path = sling.strap_path
	_sling.strap_width = sling.strap_width
	_sling.strap_thickness = sling.strap_thickness
	_sling.strap_colour = sling.strap_colour
	_figure.back.add_child(_sling)
	var hung: Node3D = Node3D.new()
	hung.transform = _sling.pan_transform()
	_sling.add_child(hung)
	var model: ThirdPartyModel = ThirdPartyModel.new()
	model.path = source.path
	model.fit_size = source.fit_size
	model.transform = source.transform
	hung.add_child(model)


## Draws and animates them while [param live], and costs nothing otherwise.
func set_live(live: bool) -> void:
	_dragging = false
	process_mode = Node.PROCESS_MODE_INHERIT if live else Node.PROCESS_MODE_DISABLED
	_studio.render_target_update_mode = SubViewport.UPDATE_ALWAYS if live \
			else SubViewport.UPDATE_DISABLED


func _build_studio() -> void:
	var environment: Environment = Environment.new()
	environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.72, 0.68, 0.78)
	environment.ambient_light_energy = 0.55
	var world: WorldEnvironment = WorldEnvironment.new()
	world.environment = environment
	_studio.add_child(world)
	# A warm lamp from the front and to one side, and a cool edge from behind.
	_add_lamp(Vector3(-32.0, 212.0, 0.0), Color(1.0, 0.91, 0.78), 1.15)
	_add_lamp(Vector3(-22.0, -38.0, 0.0), Color(0.68, 0.82, 1.0), 1.7)
	var camera: Camera3D = Camera3D.new()
	camera.fov = FOV
	var distance: float = FRAMED_HEIGHT / (2.0 * tan(deg_to_rad(FOV) / 2.0))
	# The kid faces -Z, so the camera stands there, looking back.
	camera.position = Vector3(0.0, LOOK_HEIGHT + 0.12, -distance)
	_studio.add_child(camera)
	camera.look_at_from_position(camera.position, Vector3(0.0, LOOK_HEIGHT, 0.0))
	camera.current = true
	_pivot = Node3D.new()
	_pivot.name = "Pivot"
	_studio.add_child(_pivot)


func _add_lamp(angles: Vector3, colour: Color, energy: float) -> void:
	var lamp: DirectionalLight3D = DirectionalLight3D.new()
	lamp.rotation_degrees = angles
	lamp.light_color = colour
	lamp.light_energy = energy
	_studio.add_child(lamp)
