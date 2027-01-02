extends Node
## What sleeps under the Mooring, before anybody has met it (#1180): four small signs, one to a
## place, each once. Nothing says what they are, and none of them touches you. The fourth is the
## long back that goes by on the black stair (guardians_nest.gd).

const Space = preload("res://scripts/great_mooring/spaces/space.gd")
const Finish = preload("res://scripts/great_mooring/finish.gd")
const UNDERNEATH: Shader = preload("res://shaders/great_mooring/underneath.gdshader")
## How long somebody has been about in a place before its sign, in seconds.
const POOL_WAITS: float = 1.2
const CHAIN_WAITS: float = 3.0
## The chain is tugged once it is in the picture and this near, in metres, or unseen after a while.
const CHAIN_SEEN_FROM: float = 26.0
const CHAIN_GIVES_UP: float = 30.0
const GROAN_WAITS: float = 9.0
## Across the pool under the bridge, in island metres, and how long it takes.
const POOL_FROM: Vector3 = Vector3(36.0, -3.02, 78.0)
const POOL_TO: Vector3 = Vector3(23.0, -3.02, 80.0)
const CROSSES_IN: float = 5.5
## Where the groan comes from: under the nest.
const DEN: Vector3 = Vector3(-14, -24, 104)

var _told: Dictionary[String, bool] = {}
var _waited: float = 0.0
var _was_in: String = ""


## Each tick, with [param space] the one the player is in.
func watch(delta: float, space: String, here: Space) -> void:
	if space != _was_in:
		_was_in = space
		_waited = 0.0
	if here.done("gullet_met") or _told.has(space) or not _may(space, here):
		return
	_waited += delta
	match space:
		"crossing":
			if _waited > POOL_WAITS:
				_told[space] = true
				_pass_under(here)
		"mill":
			if _waited > CHAIN_GIVES_UP or _waited > CHAIN_WAITS and here.call(&"sees_chain", CHAIN_SEEN_FROM):
				_told[space] = true
				here.call(&"tug_chain")
		"vault":
			if _waited > GROAN_WAITS:
				_told[space] = true
				here.say(&"gullet_heave", here.to_local(DEN), -9.0, 0.5)
				here.player.camera_rig.shake(0.02, Vector3.UP)


func _may(space: String, here: Space) -> bool:
	if not here.player.controls_enabled:
		return false
	match space:
		# With the clawshot in hand, at the edge of the water there is to cross.
		"crossing":
			return here.done("launcher") and not here.done("culvert") and here.player.global_position.z < 86.5
		# Up on the walkway again, by the great chain.
		"mill":
			return here.done("met") and not here.done("stair")
		"vault":
			return not here.done("vault")
	return false


# Something long and dark, under the whole width of the pool.
func _pass_under(here: Space) -> void:
	var look: ShaderMaterial = ShaderMaterial.new()
	look.shader = UNDERNEATH
	look.set_shader_parameter(&"noise",
			(Finish.surface(Space.BOARD) as ShaderMaterial).get_shader_parameter(&"brush"))
	look.set_shader_parameter(&"shows", 0.0)
	look.render_priority = 1
	var sheet: PlaneMesh = PlaneMesh.new()
	sheet.size = Vector2(3.6, 10.5)
	sheet.material = look
	var shade: MeshInstance3D = MeshInstance3D.new()
	shade.name = "Underneath"
	shade.mesh = sheet
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	here.add_child(shade)
	var from: Vector3 = here.to_local(POOL_FROM)
	var to: Vector3 = here.to_local(POOL_TO)
	shade.position = from
	shade.rotation.y = atan2(to.x - from.x, to.z - from.z)
	var goes: Tween = shade.create_tween().set_parallel()
	goes.tween_property(shade, "position", to, CROSSES_IN)
	goes.tween_property(look, "shader_parameter/shows", 1.0, CROSSES_IN * 0.3)
	goes.tween_property(look, "shader_parameter/shows", 0.0, CROSSES_IN * 0.3).set_delay(CROSSES_IN * 0.7)
	goes.chain().tween_callback(shade.queue_free)
	here.say(&"deep_tone", from.lerp(to, 0.5), -6.0, 0.55)
