class_name FloatingWords
extends Label3D
## A few words popping up in the world ("Perfect" over the chopping board, the
## XP a job paid): they rise, drift and fade, then free themselves. Fights show
## none (#875): how a blow lands is told by the body it lands on.
##
## A [Label3D] is text placed in the 3D world. With billboarding on it always
## turns to face the camera, and with depth testing off it's drawn over
## whatever is in front of it, so the words are never hidden.

const FONT: Font = preload("res://assets/fonts/dialogue_font.tres")
## The quieter face of a note ([method spawn_note]): the book's serif.
const NOTE_FONT: Font = preload("res://assets/fonts/book_font.tres")
const NORMAL_COLOUR: Color = Color(1.0, 0.98, 0.94)
## A note nearer the camera than this shrinks to look no bigger than from here,
## down to the smallest scale, so it never covers the key hints.
const NOTE_FULL_AT: float = 1.6
const NOTE_SMALLEST: float = 0.45

## How long they last, in seconds.
@export var lifetime: float = 0.8
## How far they rise over their life, in metres.
@export var rise: float = 0.7

## What they say.
var words: String = ""
## Their colour.
var words_colour: Color = NORMAL_COLOUR
## Whether they pop in large and settle.
var big: bool = false
## A small picture before the words (a craft's glyph beside its XP), or null.
var glyph: Texture2D = null
## A note: small, in the book's serif, with a soft edge rather than the
## painted outline ([method spawn_note]).
var note: bool = false
## Words over close work: they shrink as a note does when the camera is nearer
## than [constant NOTE_FULL_AT].
var eases_close: bool = false

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _age: float = 0.0
var _start: Vector3 = Vector3.ZERO
## Which way it drifts sideways as it rises, in metres over its life.
var _drift: Vector3 = Vector3.ZERO
var _glyph: Sprite3D = null
## The size of a pixel of the words, and of the picture, at full size.
var _full_size: float = 0.0
var _glyph_full_size: float = 0.0


## Makes a pop-up of [param said], in [param colour]: how a cut on the chopping
## board went. [param large] pops it in large.
static func spawn_words(parent: Node, at: Vector3, said: String, colour: Color,
		large: bool = false, picture: Texture2D = null) -> FloatingWords:
	var label: FloatingWords = FloatingWords.new()
	label.words = said
	label.glyph = picture
	label.words_colour = colour
	label.big = large
	label.rise = 0.22
	_place(label, parent, at)
	return label


## Makes a quiet note of [param said] at [param at], with [param picture]
## before it: the XP a job paid ("+12 Cleaning"), floating up beside the work.
## Smaller and softer than [method spawn_words], so it reads as a remark, not
## a hit.
static func spawn_note(parent: Node, at: Vector3, said: String, colour: Color,
		picture: Texture2D = null) -> FloatingWords:
	var label: FloatingWords = FloatingWords.new()
	label.words = said
	label.glyph = picture
	label.words_colour = colour
	label.note = true
	label.lifetime = 1.8
	label.rise = 0.3
	_place(label, parent, at)
	return label


# Puts [param label] at [param at] in the world, as a child of [param parent].
# It's placed before it joins the tree, so it rises from there: it notes
# where it starts as it becomes ready.
static func _place(label: FloatingWords, parent: Node, at: Vector3) -> void:
	var space: Node3D = parent as Node3D
	label.position = space.global_transform.affine_inverse() * at \
			if space != null and space.is_inside_tree() else at
	parent.add_child(label)


func _ready() -> void:
	Seeding.apply(_rng, self, &"floating_words")
	text = words
	font = FONT
	font_size = 30 if big else 24
	pixel_size = 0.004
	outline_size = 18
	outline_modulate = Color(0.12, 0.08, 0.06, 1.0)
	modulate = words_colour
	if note:
		font = NOTE_FONT
		font_size = 54
		pixel_size = 0.002
		outline_size = 10
		outline_modulate = Color(0.1, 0.06, 0.04, 0.55)
	billboard = BaseMaterial3D.BILLBOARD_ENABLED
	no_depth_test = true
	# Drawn after the world and its particles.
	render_priority = 10
	outline_render_priority = 9
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if glyph != null:
		_add_glyph()
		_glyph_full_size = _glyph.pixel_size
	_full_size = pixel_size
	_start = position
	_drift = Vector3(_rng.randf_range(-0.25, 0.25), 0.0, _rng.randf_range(-0.1, 0.1))


## Rise directly above the point of contact without drifting sideways.
func steady() -> void:
	_drift = Vector3.ZERO


func _process(delta: float) -> void:
	_age += delta
	var through: float = clampf(_age / lifetime, 0.0, 1.0)
	# Quick up, then slowing: an ease out.
	var lift: float = 1.0 - pow(1.0 - through, 3.0)
	position = _start + Vector3.UP * rise * lift + _drift * through
	# Big ones pop in large and settle.
	var pop: float = 1.0 + (0.5 * (1.0 - minf(through * 5.0, 1.0)) if big else 0.0)
	var view: Viewport = get_viewport()
	var camera: Camera3D = view.get_camera_3d()
	var shrink: float = SpeechBubble3D.scale_through(camera, view.get_visible_rect().size)
	if (note or eases_close) and camera != null:
		shrink *= clampf(camera.global_position.distance_to(global_position) / NOTE_FULL_AT,
				NOTE_SMALLEST, 1.0)
	scale = Vector3.ONE * pop
	# Sized by the pixel, the words and their picture alike: a billboard child
	# doesn't follow its parent's scale the way the words do.
	pixel_size = _full_size * shrink
	if _glyph != null:
		_glyph.pixel_size = _glyph_full_size * shrink
	# Fades over its last half.
	var alpha: float = clampf(2.0 - through * 2.0, 0.0, 1.0)
	modulate.a = alpha
	outline_modulate.a = alpha * (0.55 if note else 1.0)
	if _glyph != null:
		_glyph.modulate.a = alpha
	if _age >= lifetime:
		queue_free()


# The glyph, a little taller than the words, just before them.
func _add_glyph() -> void:
	var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var tall: float = font_size * pixel_size * 1.25
	_glyph = Sprite3D.new()
	_glyph.texture = glyph
	_glyph.pixel_size = tall / maxf(1.0, glyph.get_height())
	# Offset in the picture's own plane, which turns to the camera with it.
	_glyph.offset = Vector2(-(width * pixel_size + tall * 1.1) / 2.0 / _glyph.pixel_size, 0.0)
	_glyph.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_glyph.no_depth_test = true
	_glyph.render_priority = render_priority
	_glyph.shaded = false
	_glyph.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_glyph.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_glyph)
