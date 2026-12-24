extends Node
## The sea's spray is painted for a low sun, and shines orange in the dark. For
## the night (#834) it is the colour of the storm. The paint is shared with
## every scene that loads it, so it is put back when the last night goes: one
## night scene can be on its way out as the next comes in.

const NIGHT: Dictionary[StringName, Color] = {
	&"warm_color": Color(0.2, 0.25, 0.42),
	&"cool_color": Color(0.13, 0.17, 0.33),
	&"lit_color": Color(0.17, 0.22, 0.4),
	&"shade_color": Color(0.05, 0.07, 0.18)}

static var _nights: int = 0
static var _was: Array[Callable] = []

var _dark: bool = false


func darken(spray: SeaSpray) -> void:
	if _dark:
		return
	_dark = true
	_nights += 1
	if _nights > 1:
		return
	var splashes: SeaSplashes = spray.get_node(^"Splashes") as SeaSplashes
	for paint: Material in [spray.draw_pass_1.surface_get_material(0), splashes.piece_material,
			splashes.mist_material, splashes.drop_material]:
		var coat: ShaderMaterial = paint as ShaderMaterial
		if coat == null:
			continue
		for part: StringName in NIGHT:
			var day: Variant = coat.get_shader_parameter(part)
			if typeof(day) == TYPE_COLOR:
				_was.append(coat.set_shader_parameter.bind(part, day))
				coat.set_shader_parameter(part, NIGHT[part])


func _exit_tree() -> void:
	if not _dark:
		return
	_dark = false
	_nights -= 1
	if _nights > 0:
		return
	for restore: Callable in _was:
		restore.call()
	_was.clear()
