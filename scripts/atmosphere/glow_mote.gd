class_name GlowMote
extends RefCounted
## The soft round glow DuskMotes and Fireflies draw (#306, #631).


## A small glow that always faces the camera, added to what's behind it (so it
## can't darken anything), tinted by each mote's own colour. Its picture fades
## to black at the rim: an added black adds nothing, so the corners never show
## as a square.
static func quad(size: float) -> QuadMesh:
	var gradient: Gradient = Gradient.new()
	gradient.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
	gradient.set_color(1, Color(0.0, 0.0, 0.0, 0.0))
	var texture: GradientTexture2D = GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 64
	texture.height = 64
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = texture
	material.disable_receive_shadows = true
	var made: QuadMesh = QuadMesh.new()
	made.size = Vector2(size, size)
	made.material = material
	return made
