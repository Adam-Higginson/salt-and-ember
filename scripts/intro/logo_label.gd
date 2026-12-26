class_name LogoLabel
extends Label
## The game's name as a title (#232): a label whose fill is the logo gradient
## ([code]shaders/logo_gradient.gdshader[/code]). The shader needs to know
## where the line of text sits in the label, so this tells it whenever the
## label changes size.


func _ready() -> void:
	resized.connect(_fit)
	_fit()


# Tells the shader the top and bottom of the text line, in the label's pixels.
func _fit() -> void:
	var shaded: ShaderMaterial = material as ShaderMaterial
	if shaded == null:
		return
	var line: float = get_line_height()
	var top: float = (size.y - line) * 0.5
	shaded.set_shader_parameter("band", Vector2(top, top + line))
