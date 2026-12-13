class_name LogoLabel
extends Label
## The game's name as a title (#232): a label whose fill is the logo gradient
## ([code]shaders/logo_gradient.gdshader[/code]). The shader needs to know
## where the line of text sits in the label, so this tells it whenever the
## label changes size.

## The initially transparent container animated by the cinematic title fade.
## Leave unset on the menu, where the letters are already drawn at startup.
@export var fade_root: Control


func _ready() -> void:
	resized.connect(_fit)
	_fit()
	if fade_root != null and fade_root.modulate.a == 0.0 \
			and DisplayServer.get_name() != "headless":
		_prepare_fade()


# A transparent parent skips drawing the entire branch. Let the renderer
# draw the four layers invisibly once while loading, before the piano starts.
# Only override the render items, keeping the animation's values intact.
func _prepare_fade() -> void:
	var layers: Array[Label] = []
	for child: Node in get_parent().get_children():
		var layer: Label = child as Label
		if layer != null:
			layers.append(layer)
			RenderingServer.canvas_item_set_self_modulate(layer.get_canvas_item(), Color.TRANSPARENT)
	RenderingServer.canvas_item_set_modulate(fade_root.get_canvas_item(), Color.WHITE)
	await RenderingServer.frame_post_draw
	if is_instance_valid(fade_root):
		RenderingServer.canvas_item_set_modulate(fade_root.get_canvas_item(), fade_root.modulate)
	for layer: Label in layers:
		if is_instance_valid(layer):
			RenderingServer.canvas_item_set_self_modulate(layer.get_canvas_item(), layer.self_modulate)


# Tells the shader the top and bottom of the text line, in the label's pixels.
func _fit() -> void:
	var shaded: ShaderMaterial = material as ShaderMaterial
	if shaded == null:
		return
	var line: float = get_line_height()
	var top: float = (size.y - line) * 0.5
	shaded.set_shader_parameter("band", Vector2(top, top + line))
