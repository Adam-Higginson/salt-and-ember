class_name FaceSpec
extends Resource
## What a whole character's face needs to move (#409): where its eyes are on
## its face plate, and the expressions that push its paint about. A Meshy
## face is one painted texture with no eyelids or mouth, so it's animated as
## paint: the face is repainted from a flat picture of itself (the plate),
## and a [FaceRig] says how. Made by tools/anim/face/ (build_face.py makes
## the plate and the model that carries it, face_paint.py finds the eyes and
## writes this file): don't edit one by hand, change its spec folder and
## export it again.
## [br][br]
## Lengths are in plate widths (0 to 1), x to the right and y down as you
## look at the plate. "Left" and "right" are the picture's: the left eye is
## the character's own right.

## How many samples run across each eye's edges.
const EDGE_SAMPLES: int = 64
## The most pushes the shader takes.
const MAX_PUSHES: int = 32
## Numbers per push in [member pushes].
const PUSH_SIZE: int = 7

## The model that carries the plate's UVs: a copy of the one the character
## is drawn from. That is the outfit's, when the outfit is a whole model of
## its own ([member CharacterOutfit.model]): a face belongs to one model, so
## each such outfit needs its own.
@export_file("*.glb") var model: String = ""
## The plate, the eye whites (irises painted out) and the irises alone.
@export_file("*.png") var plate: String = ""
@export_file("*.png") var eyes: String = ""
@export_file("*.png") var iris: String = ""
## Each eye's left and right end.
@export var left_span: Vector2 = Vector2.ZERO
@export var right_span: Vector2 = Vector2.ZERO
## Each eye's height, and the colour of its lid.
@export var left_height: float = 0.1
@export var right_height: float = 0.1
@export var left_lid: Color = Color(0.85, 0.56, 0.34)
@export var right_lid: Color = Color(0.85, 0.56, 0.34)
## Across each eye, [constant EDGE_SAMPLES] times: the opening's top, its
## bottom, and where the lash ends and starts above it.
@export var left_edges: PackedFloat32Array = PackedFloat32Array()
@export var right_edges: PackedFloat32Array = PackedFloat32Array()
## The expressions' names, and how far each shuts the upper lids and raises
## the lower ones at full weight.
@export var expressions: PackedStringArray = PackedStringArray()
@export var lids: PackedFloat32Array = PackedFloat32Array()
@export var squints: PackedFloat32Array = PackedFloat32Array()
## Every push, [constant PUSH_SIZE] numbers each: which expression it
## belongs to, where it is (x, y), how wide (x, y) and how far it moves the
## paint there (x, y) at full weight.
@export var pushes: PackedFloat32Array = PackedFloat32Array()


## Whether the art this needs is here (it isn't in a checkout without the
## private art, or in CI).
func has_art() -> bool:
	for path: String in [model, plate, eyes, iris]:
		if path.is_empty() or not ResourceLoader.exists(path):
			return false
	return true


## Which expression is called [param called], or -1.
func index_of(called: StringName) -> int:
	return expressions.find(String(called))


## How many pushes there are.
func push_count() -> int:
	return mini(pushes.size() / PUSH_SIZE, MAX_PUSHES)


## How far each push moves the paint with the expressions at
## [param weights] (one per expression, in [member expressions]' order).
func moves_for(weights: PackedFloat32Array) -> PackedVector2Array:
	var moves: PackedVector2Array = PackedVector2Array()
	moves.resize(MAX_PUSHES)
	for i: int in push_count():
		var at: int = i * PUSH_SIZE
		var which: int = int(pushes[at])
		var weight: float = weights[which] if which < weights.size() else 0.0
		moves[i] = Vector2(pushes[at + 5], pushes[at + 6]) * weight
	return moves


## How far the paint at [param point] is pushed with the expressions at
## [param weights]: the sum the shader does.
func push_at(point: Vector2, weights: PackedFloat32Array) -> Vector2:
	var moves: PackedVector2Array = moves_for(weights)
	var total: Vector2 = Vector2.ZERO
	for i: int in push_count():
		var at: int = i * PUSH_SIZE
		var from: Vector2 = (point - Vector2(pushes[at + 1], pushes[at + 2])) \
				/ Vector2(pushes[at + 3], pushes[at + 4])
		total += moves[i] * exp(-from.length_squared())
	return total


## The eyes' edges as the shader reads them: a row for each eye.
func edges_texture() -> ImageTexture:
	var image: Image = Image.create(EDGE_SAMPLES, 2, false, Image.FORMAT_RGBAF)
	var rows: Array[PackedFloat32Array] = [left_edges, right_edges]
	for row: int in 2:
		var edges: PackedFloat32Array = rows[row]
		for i: int in EDGE_SAMPLES:
			if edges.size() < (i + 1) * 4:
				break
			image.set_pixel(i, row, Color(edges[i * 4], edges[i * 4 + 1], edges[i * 4 + 2],
					edges[i * 4 + 3]))
	return ImageTexture.create_from_image(image)


## Writes everything that doesn't change from frame to frame into a stylised
## material, and turns its face on. Does nothing without the art.
func apply(material: ShaderMaterial) -> void:
	if not has_art():
		return
	material.set_shader_parameter(&"face_plate", load(plate) as Texture2D)
	material.set_shader_parameter(&"face_eyes", load(eyes) as Texture2D)
	material.set_shader_parameter(&"face_iris", load(iris) as Texture2D)
	material.set_shader_parameter(&"face_edges", edges_texture())
	material.set_shader_parameter(&"face_eye_spans",
			Vector4(left_span.x, left_span.y, right_span.x, right_span.y))
	material.set_shader_parameter(&"face_eye_heights", Vector2(left_height, right_height))
	material.set_shader_parameter(&"face_lid_left", left_lid)
	material.set_shader_parameter(&"face_lid_right", right_lid)
	var places: PackedVector4Array = PackedVector4Array()
	places.resize(MAX_PUSHES)
	for i: int in MAX_PUSHES:
		places[i] = Vector4(0.0, 0.0, 1.0, 1.0)
	for i: int in push_count():
		var at: int = i * PUSH_SIZE
		places[i] = Vector4(pushes[at + 1], pushes[at + 2], pushes[at + 3], pushes[at + 4])
	material.set_shader_parameter(&"face_pushes", places)
	material.set_shader_parameter(&"face_push_count", push_count())
	material.set_shader_parameter(&"face_on", true)
