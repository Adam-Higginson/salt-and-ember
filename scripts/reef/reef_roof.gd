class_name ReefRoof
extends Node
## What stands over the reef (#1143): a picture taken once from above, looking down, of the
## height of the highest rock, arch or plank at every spot. The water's light asks it whether
## the sun gets through; a swimmer asks it whether there's open water overhead.

signal taken(picture: Texture2D, area: Vector4)

const PIXELS: Vector2i = Vector2i(1024, 1024)
## The part of the sea it covers: a corner and a size, x and z in metres.
const AREA: Rect2 = Rect2(-100.0, -124.0, 200.0, 200.0)
## It looks down from here. Higher than the jetty's deck and lower than the treetops.
const FROM_HEIGHT: float = 14.0
const REACHES: float = 190.0
## The picture's heights are this much too high, so none is below nothing. The water's light
## (reef_optics.gdshaderinc) takes it off again.
const LIFTED: float = 200.0
const DEPTH_SHADER: String = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, fog_disabled;
uniform sampler2D distances : hint_depth_texture, filter_nearest;
void vertex() { POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0); }
void fragment() {
	float d = texture(distances, SCREEN_UV).r;
	vec4 seen = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	float height = (INV_VIEW_MATRIX * vec4(seen.xyz / seen.w, 1.0)).y;
	ALBEDO = vec3(height + 200.0, 0.0, 0.0);
	ALPHA = 1.0;
}
"""

var _heights: Image


func _ready() -> void:
	_take.call_deferred()


## Whether [param spot] has open water straight above it.
func is_open(spot: Vector3) -> bool:
	if _heights == null:
		return true
	var share: Vector2 = (Vector2(spot.x, spot.z) - AREA.position) / AREA.size
	if share.x < 0.0 or share.y < 0.0 or share.x >= 1.0 or share.y >= 1.0:
		return true
	return _heights.get_pixelv(Vector2i(share * Vector2(PIXELS))).r - LIFTED < spot.y + 0.3


func _take() -> void:
	var view: SubViewport = SubViewport.new()
	view.size = PIXELS
	view.use_hdr_2d = true
	view.own_world_3d = false
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(view)
	var eye: Camera3D = Camera3D.new()
	eye.projection = Camera3D.PROJECTION_ORTHOGONAL
	eye.size = AREA.size.y
	eye.near = 0.05
	eye.far = REACHES
	# Weed and coral are no roof.
	eye.cull_mask &= ~ReefKit.GROWTH_LAYER
	view.add_child(eye)
	var middle: Vector2 = AREA.get_center()
	eye.look_at_from_position(Vector3(middle.x, FROM_HEIGHT, middle.y),
			Vector3(middle.x, 0.0, middle.y), Vector3.FORWARD)
	# A plain picture: no sky, no grade, or the heights would be tinted.
	var plain: Environment = Environment.new()
	plain.background_mode = Environment.BG_COLOR
	eye.environment = plain
	eye.current = true
	var sheet: MeshInstance3D = MeshInstance3D.new()
	sheet.mesh = QuadMesh.new()
	var paint: ShaderMaterial = ShaderMaterial.new()
	paint.shader = Shader.new()
	paint.shader.code = DEPTH_SHADER
	paint.render_priority = 127
	sheet.material_override = paint
	sheet.position = Vector3(0.0, 0.0, -5.0)
	sheet.extra_cull_margin = 200.0
	eye.add_child(sheet)
	for i: int in 20:
		await get_tree().process_frame
	# Only the ground, the rocks and what people built: nothing that walks about.
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var got: Image = view.get_texture().get_image()
	view.queue_free()
	if got == null or got.is_empty():
		return
	got.convert(Image.FORMAT_RF)
	_heights = got
	taken.emit(ImageTexture.create_from_image(got), Vector4(AREA.position.x, AREA.position.y,
			AREA.size.x, AREA.size.y))
