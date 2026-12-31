class_name RopeTrial
extends Node3D
## A greybox brook with a [RopeSwing] over it (#1204), for judging the feel. Open
## [code]scenes/prototype/islands/rope_trial.tscn[/code] and press F6. It is laid out like
## the brook under the oak, so what feels right here will there.

## The water's surface.
const WATER: float = 7.36
const HINTS: String = "Jump at the rope to grab it.  {button:move_up}{button:move_down} " \
		+ "push with the swing to build it, against it to slow.\n" \
		+ "{button:jump} leap    {button:sneak} tap: drop, hold: steady and turn"
## Which way the camera looks as you start: across the brook, a little from the side.
const LOOK: Vector3 = Vector3(-1.0, 0.0, -0.55)

@export var player: Player3D
@export var swing: RopeSwing

var _was_above: bool = true

@onready var _words: Label = $Hints/Words
@onready var _readout: Label = $Hints/Readout


func _ready() -> void:
	add_to_group(InputGlyphs.USERS)
	refresh_glyphs()
	player.face_towards(Vector3(0.0, player.global_position.y, 0.0))
	player.camera_rig.yaw = CameraRig.yaw_along(LOOK)


func _physics_process(_delta: float) -> void:
	var at: Vector3 = player.global_position
	var above: bool = at.y >= WATER
	if _was_above and not above:
		WaterSplash.make(self, Vector3(at.x, WATER, at.z), 0.9)
	_was_above = above
	_readout.text = "Swing %d deg, %.1f m/s" % [roundi(swing.angle()),
			swing.swing_velocity().length()] if swing.is_riding() else ""


func refresh_glyphs() -> void:
	_words.text = InputGlyphs.fill(HINTS)
