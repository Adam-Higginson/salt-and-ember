@tool
extends RefCounted
## One shared set of oil stains and mineral washes for the mill, keyed by the
## construction palette. Use metre_uv for hand-built meshes with U along the timber.

enum Kind { TIMBER, DECK, MASONRY, IRON, BRASS, LAMP, OTHER }

const PAINT: Shader = preload("res://shaders/great_mooring/finish.gdshader")
const STAINS: Dictionary[Color, Color] = {
	Color("a27252"): Color("834e40"),
	Color("6f4938"): Color("603a33"),
	Color("cc9968"): Color("895f50"),
	Color("78818a"): Color("776c70"),
	Color("354354"): Color("453f4a"),
	Color("3f3938"): Color("5d4338"),
	Color("e7a646"): Color("e59a37"),
}

static var _coats: Dictionary[String, ShaderMaterial] = {}
static var _brush: Texture2D


static func surface(color: Color, box: bool = true, metre_uv: bool = false) -> Material:
	var key: String = "%s/%s/%s" % [color.to_html(), box, metre_uv]
	if _coats.has(key):
		return _coats[key]
	if _brush == null:
		_brush = _make_brush()
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = PAINT
	mat.set_shader_parameter(&"stain", STAINS.get(color, color))
	mat.set_shader_parameter(&"brush", _brush)
	mat.set_shader_parameter(&"finish", _kind(color))
	mat.set_shader_parameter(&"square_cut", box)
	mat.set_shader_parameter(&"metre_uv", metre_uv)
	# The green of what comes to you has to read as green in the darkest corner.
	if color == Color("2f7d72"):
		mat.set_shader_parameter(&"ember", 0.16)
	_coats[key] = mat
	return mat


static func _kind(color: Color) -> Kind:
	if color == Color("ffb658"):
		return Kind.LAMP
	if color == Color("e7a646") or color == Color("88704b") or color == Color("2f7d72"):
		return Kind.BRASS
	if color == Color("3f3938"):
		return Kind.IRON
	if color == Color("cc9968"):
		return Kind.DECK
	if color.r > color.g and color.g > color.b and color.g < 0.82:
		return Kind.TIMBER
	if color.b >= color.g and color.g >= color.r and color.b - color.r < 0.26:
		return Kind.MASONRY
	return Kind.OTHER


static func _make_brush() -> Texture2D:
	# Keep the paint stationary on each local face. One mipmapped wash is
	# sampled at several scales under the varnish, even on moving wheel spokes.
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.seed = 3817
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.047
	noise.fractal_octaves = 4
	var wash: Image = noise.get_seamless_image(384, 384)
	wash.generate_mipmaps()
	return ImageTexture.create_from_image(wash)
