extends Node3D
## Both the film and the fight drive the same rooted, ten-bone puppet.

const BODY: String = "res://assets/third_party/tripo/stumpback/Stumpback.glb"
const SOUNDS: Dictionary[StringName, AudioStream] = {
	&"flutter": preload("res://assets/audio/briar/flutter.wav"),
	&"roots": preload("res://assets/audio/briar/roots.wav"),
	&"eyes": preload("res://assets/audio/briar/eyes.wav"),
	&"blow": preload("res://assets/audio/briar/blow.wav"),
	&"split": preload("res://assets/audio/briar/split.wav"),
	&"draw": preload("res://assets/audio/briar/draw.wav"),
	&"mist": preload("res://assets/audio/briar/mist.wav"),
}

## The patch of bark under the carrier, in rig coordinates.
var crown: Vector3

var _bones: Skeleton3D
var _eyes: Node3D = Node3D.new()
var _glow: OmniLight3D = OmniLight3D.new()


func _ready() -> void:
	if ResourceLoader.exists(BODY):
		var scene: PackedScene = load(BODY) as PackedScene
		var skin: Node3D = scene.instantiate() as Node3D
		add_child(skin)
		_bones = skin.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	else:
		var stump: MeshInstance3D = MeshInstance3D.new()
		stump.mesh = CylinderMesh.new()
		stump.scale = Vector3(0.94, 0.56, 0.94)
		stump.position.y = 0.6
		add_child(stump)
	add_child(_eyes)
	var light: StandardMaterial3D = StandardMaterial3D.new()
	light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	light.albedo_color = Color(1.1, 2.8, 2.1)
	for side: int in [-1, 1]:
		var eye: MeshInstance3D = MeshInstance3D.new()
		eye.mesh = SphereMesh.new()
		eye.material_override = light
		eye.position.x = side * 0.092
		eye.scale = Vector3(0.065, 0.041, 0.047)
		eye.rotation.z = side * 0.23
		_eyes.add_child(eye)
	_glow.light_color = Color("66ffce")
	_glow.omni_range = 0.87
	add_child(_glow)


func pose(t: float, wind: float = 0.0, smash: float = 0.0, stride: float = 0.0,
		hurt: float = 0.0, asleep: float = 0.0, open: float = 1.0) -> void:
	var breath: float = 0.017 * sin(t * 3.4)
	var lean: float = breath + 0.66 * smash - 0.32 * wind - hurt * 0.26
	var twist: float = 0.46 * wind - 0.52 * smash
	var root: Vector3 = Vector3(0, 0.551 + breath - 0.13 * smash
			- 0.38 * asleep + 0.075 * absf(stride), 0)
	var torso: Basis = Basis.from_euler(Vector3(lean, twist, stride * 0.07))
	crown = root + torso * Vector3(-0.158, 0.849, 0.085)
	if _bones == null:
		crown = Vector3.UP * 1.16
	_eyes.position = root + torso * Vector3(0, 0.27, 0.432)
	_eyes.basis = torso.scaled_local(Vector3(1, maxf(open, 0.001), 1))
	_eyes.visible = open > 0.02
	_glow.position = _eyes.position + torso.z * 0.1
	_glow.light_energy = open * (0.42 + wind + breath * 3.0)
	if _bones == null:
		return
	_bones.set_bone_pose_position(_bones.find_bone("Trunk"), root)
	_bones.set_bone_pose_rotation(_bones.find_bone("Trunk"), torso.get_rotation_quaternion())
	_turn("Bud", Vector3(-lean * 0.8, 0, 0.2 * sin(t * 5.0) + hurt))
	for side: int in [-1, 1]:
		var suffix: String = "L" if side == 1 else "R"
		var swing: float = 1.0 if side == -1 else 0.28
		_turn("Arm" + suffix, Vector3(-0.25 - 2.16 * wind * swing - 0.84 * smash * swing
				+ stride * side * 0.36, -side * (0.44 + smash * 0.86),
				side * (breath * 3.0 + wind * 0.5 - asleep * 0.48)))
		_turn("Fist" + suffix, Vector3(-0.56 * wind - hurt * 0.22, 0, 0))
		_turn("Leg" + suffix, Vector3(-lean - stride * side * 0.49, -twist, 0))
		_turn("Foot" + suffix, Vector3(stride * side * 0.31, 0, 0))


func sound(cue: StringName) -> void:
	var voice: AudioStreamPlayer = AudioStreamPlayer.new()
	voice.stream = SOUNDS[cue]
	voice.volume_db = -7.0
	if AudioServer.get_bus_index(&"SFX") >= 0:
		voice.bus = &"SFX"
	add_child(voice)
	voice.finished.connect(voice.queue_free)
	voice.play()


func _turn(bone: String, angles: Vector3) -> void:
	_bones.set_bone_pose_rotation(_bones.find_bone(bone), Quaternion.from_euler(angles))
