class_name TheBreak
extends Node3D
## The opening's second beat (#229): the chain breaks and the sea takes you
## away from home. It starts where the buoy left off, tied up beside it at
## dusk, and ends in the fog, handing on to the Grave ([IntoTheGrave]).
##
## The order of things is a script you can edit, not code:
## data/dialogue/the_break.dlg, played by this scene's [Conversation]. Its
## [code]@break[/code] cues ([BreakCues]) call the methods below, and its
## [code]@say[/code] lines are the lantern's. What this node keeps is the
## state the cues change and the one rule of the beat:
##
## [b]It must never feel like you failed to catch it.[/b] The sea had you the
## whole time. So there's nothing to catch: the chain's end is gone into the
## water before the oars are in your hands, and [method give_the_oars] gives
## them to you for real (the stick rows, at first the boat answers) while the
## current, raised over [member sweep_seconds] by [method SeaCurrent.sweep],
## takes the steering away a little at a time. Nothing you do changes when it
## ends: the script's own timing does ([signal finished]), and the oars never
## "lose" to anything you did.
##
## The chain's hum is the same [ChainHum] you felt at the summit and at the
## buoy, so its stopping is the break: [method stop_hum] goes first, before
## any ringing, and the quiet is left to sit.
##
## Open scenes/prototype/intro/the_break.tscn and press F6, or jump here with
## the beat picker (F3, "Home: the chain breaks").

## Emitted when the hum has stopped (the first sign of the break).
signal hum_stopped
## Emitted when the alarm bells start ringing.
signal alarm_rung
## Emitted when the chain has fallen into the sea.
signal chain_fell
## Emitted when the oars are given to you, just before the sea starts to take
## the steering.
signal oars_given
## Emitted when your twin starts to run along the jetty.
signal twin_ran
## Emitted once, when the beat is over: home is gone in the fog.
signal finished

## Where the beat is up to.
enum Beat {
	## Not begun.
	WAITING,
	## Tied beside the buoy, the chain humming as it always has.
	HUMMING,
	## The hum has stopped.
	SILENT,
	## The chain is falling and the bells are ringing.
	RINGING,
	## You have the oars and the sea is taking them.
	ROWING,
	## The fog is closing.
	FOG,
	## It's over.
	DONE,
}

## The file the lantern's lines and the beat's order are in.
const LINES: StringName = &"the_break"
## How far the chain is dragged below the surface when it's gone, in metres.
const CHAIN_GONE_DEPTH: float = 70.0

## The boat you row.
@export var boat: Rowboat
## The current that takes it.
@export var current: SeaCurrent
## The camera that follows the boat.
@export var camera: FollowCamera
## The sea, kept centred under the boat.
@export var sea: Sea
## The scene's environment, whose fog closes at the end.
@export var world: WorldEnvironment
## The great chain, from the summit down into the sea by the buoy.
@export var chain: HangingChain
## The chain's hand at the buoy, whose hum stops.
@export var chain_hand: ChainHand
## The buoy's lamp, lit as you left it.
@export var buoy_lamp: BuoyLamp
## Your twin, small and far, with a lamp. Hidden until they run.
@export var twin: Node3D
## Where your twin starts running from (the shore end of the jetty).
@export var twin_from: Marker3D
## Where your twin stops (the jetty's end), holding the lamp up.
@export var twin_to: Marker3D
## What your twin carries. Its light gutters as they run.
@export var twin_lamp: OmniLight3D
## What the camera looks back at while the island slides away.
@export var home_mark: Marker3D
## The conversation that plays the beat's script.
@export var conversation: Conversation
## Where the lantern's words are shown. Given to [member conversation].
@export var dialogue_box: DialogueBox
## Shown when it's over if nothing carries on from here (F6 on this scene).
@export var ending: Control
## Whether to begin as soon as the scene is ready. Off when the opening flow
## ([OpeningFlow]) begins it.
@export var begin_on_start: bool = true

@export_group("The sweep")
## How long the sea takes to take the steering from you, in seconds. The
## takeover eases in, so the first seconds are barely noticeable: the boat
## answers, then answers less, then not at all.
@export var sweep_seconds: float = 20.0
## The way the water runs, in degrees (see [member SeaCurrent.direction_degrees]).
## Sideways to home, so home slides off to one side instead of falling behind.
@export var current_degrees: float = 90.0
## How fast the water runs at full takeover, in metres per second.
@export var current_speed: float = 4.0

@export_group("The fog")
## How thick the fog gets, as the environment's fog density.
@export var closed_fog_density: float = 0.075
## What colour the fog closes to: the white the next beat hands over from.
@export var closed_fog_color: Color = Color(0.82, 0.8, 0.86)

## Where it's up to.
var beat: Beat = Beat.WAITING
## Whether the oars have been given.
var oars_are_yours: bool = false

## The twin answers a real stroke once. Rowing never decides the outcome.
var answered_stroke: bool = false

var _passage_time: float = -1.0
var _before_zoom: float = 0.0
var _answer_time: float = -1.0
var _watch: bool = false
var _halo: MeshInstance3D
var _tween: Tween = null
var _home_fog: float = 0.0
var _home_fog_color: Color = Color.WHITE
var _chain_top: Vector3 = Vector3.ZERO
var _chain_bottom: Vector3 = Vector3.ZERO
var _chain_sag: float = 0.0
var _looking_back: float = 0.0
var _twin_base_energy: float = 1.0
var _twin_time: float = 0.0


func _ready() -> void:
	RowingGreybox.clear_hull_cutout(sea)
	if ending != null:
		ending.visible = false
	if twin != null:
		twin.visible = false
		_halo = twin.get_node_or_null(^"Lamp/Halo") as MeshInstance3D
	if twin_lamp != null:
		_twin_base_energy = twin_lamp.light_energy
	if world != null and world.environment != null:
		_home_fog = world.environment.fog_density
		_home_fog_color = world.environment.fog_light_color
	if chain != null:
		_chain_top = chain.top
		_chain_bottom = chain.bottom
		_chain_sag = chain.sag
	if current != null:
		current.direction_degrees = current_degrees
		current.speed = current_speed
		current.takeover = 0.0
	if boat != null:
		boat.controls_enabled = false
		boat.stroked.connect(_on_stroked)
	if conversation != null:
		if dialogue_box != null:
			conversation.box = dialogue_box
		conversation.ended.connect(_on_talk_ended)
	if begin_on_start:
		begin.call_deferred()


func _process(delta: float) -> void:
	RowingGreybox.centre_sea_under(sea, boat)
	if _passage_time >= 0.0:
		_passage_time += delta
		_update_passage()
	if _looking_back > 0.0:
		_turn_towards_home(delta)
	if twin != null and twin.visible and twin_lamp != null:
		_twin_time += delta
		if _answer_time >= 0.0 and _halo != null:
			_answer_time += delta
			var note: Vector2 = Hum.note_at(_answer_time)
			if note.x < 0.0:
				_halo.scale = Vector3.ONE
				_answer_time = -1.0
			else:
				var pulse: float = sin(PI * note.y / Hum.LENGTHS[int(note.x)])
				_halo.scale = Vector3.ONE * (1.0 + pulse * 1.4)
		# A lamp swung at a run gutters a little.
		twin_lamp.light_energy = _twin_base_energy \
				* (0.85 + 0.15 * sin(_twin_time * 13.0) * sin(_twin_time * 5.3))


## Starts the beat: the chain hums as it was, and the script plays. Does
## nothing if it has already begun. Returns whether it began.
func begin() -> bool:
	if beat != Beat.WAITING:
		return false
	beat = Beat.HUMMING
	if buoy_lamp != null:
		buoy_lamp.light_up()
	_watch = Game.dialogue.is_set(&"home_beacon_answered")
	if _watch:
		stop_hum()
	elif chain_hand != null:
		chain_hand.start_hum()
	if conversation == null or not conversation.play(LINES, null, DialogueTree.START):
		push_warning("TheBreak: couldn't play '%s'" % LINES)
		finish()
	return true


## Stops the chain's hum: the sound, the rumble and the shiver, all at once.
## The quiet that follows is the beat's loudest moment.
func stop_hum() -> void:
	if beat >= Beat.SILENT:
		return
	beat = Beat.SILENT
	if chain_hand != null:
		chain_hand.stop_hum()
	hum_stopped.emit()


## Rings the alarm in the bell tower on the hill.
func ring_alarm() -> void:
	if beat < Beat.RINGING:
		beat = Beat.RINGING
	var tower: BellTower = get_tree().get_first_node_in_group(BellTower.GROUP) as BellTower
	if tower != null:
		tower.ring_alarm()
	if _watch and sea != null and boat != null and beat == Beat.RINGING:
		_passage_time = 0.0
		if camera != null:
			_before_zoom = camera.distance
	alarm_rung.emit()


## The chain goes slack and slides into the sea over [param seconds]: its top
## end falls from the summit to the water and then down, the whole of it
## drawn after.
func drop_chain(seconds: float) -> void:
	if chain == null:
		chain_fell.emit()
		return
	if beat < Beat.RINGING:
		beat = Beat.RINGING
	var fall: Callable = func(share: float) -> void:
		_set_chain_fall(share)
	var dropping: Tween = _new_tween()
	dropping.tween_method(fall, 0.0, 1.0, maxf(seconds, 0.01)) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	dropping.tween_callback(chain_fell.emit)


## Gives you the oars, for real: the stick rows, and the sea starts taking
## the steering over [param seconds] (see [member sweep_seconds]).
func give_the_oars(seconds: float = -1.0) -> void:
	if oars_are_yours:
		return
	oars_are_yours = true
	if beat < Beat.ROWING:
		beat = Beat.ROWING
	var took: float = sweep_seconds if seconds < 0.0 else seconds
	if boat != null:
		boat.controls_enabled = true
	if current != null:
		current.sweep(1.0, maxf(took, 0.01))
	oars_given.emit()


## Your twin runs out along the jetty to its end with a lamp, over
## [param seconds], and holds it up there.
func twin_runs(seconds: float) -> void:
	twin_ran.emit()
	if twin == null or twin_from == null or twin_to == null:
		return
	twin.global_position = twin_from.global_position
	twin.visible = true
	_twin_time = 0.0
	var run: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	run.tween_property(twin, "global_position", twin_to.global_position, maxf(seconds, 0.01)) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	# At the end they lift the lamp as high as they can.
	if twin_lamp != null:
		run.tween_property(twin_lamp, "position:y", twin_lamp.position.y + 0.7, 1.4) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


## Over [param seconds] the camera swings round, over your shoulder, to keep
## home in sight while it slides off to one side.
func look_back(_seconds: float) -> void:
	if camera == null:
		return
	camera.hold_look = true
	_looking_back = maxf(_seconds, 0.01)


## The fog closes over [param seconds], to the white the next beat starts
## from: home goes first, then everything.
func close_fog(seconds: float) -> void:
	if beat < Beat.FOG:
		beat = Beat.FOG
	if world == null or world.environment == null:
		return
	var environment: Environment = world.environment
	var closing: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	closing.set_parallel(true)
	closing.tween_property(environment, "fog_density", closed_fog_density,
			maxf(seconds, 0.01)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	closing.tween_property(environment, "fog_light_color", closed_fog_color,
			maxf(seconds, 0.01)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)


## Ends the beat. Does nothing if it's over.
func finish() -> void:
	if beat == Beat.DONE:
		return
	beat = Beat.DONE
	if _passage_time >= 0.0:
		_clear_passage()
	if ending != null:
		ending.visible = true
	finished.emit()


## How far the chain has fallen, 0 (hanging from the summit) to 1 (gone under
## the sea). Applies it: the chain's ends and its sag follow.
func _set_chain_fall(share: float) -> void:
	var gone_top: Vector3 = Vector3(_chain_bottom.x - 6.0, -CHAIN_GONE_DEPTH * 0.5,
			_chain_bottom.z + 22.0)
	var gone_bottom: Vector3 = _chain_bottom + Vector3(0.0, -CHAIN_GONE_DEPTH, 0.0)
	chain.top = _chain_top.lerp(gone_top, share)
	chain.bottom = _chain_bottom.lerp(gone_bottom, share)
	# Slack: the middle sags more than it did, most while it's falling.
	chain.sag = _chain_sag + sin(share * PI) * 14.0 + share * 4.0


# Swings the camera's look round towards home, a little each frame.
func _turn_towards_home(delta: float) -> void:
	if home_mark == null or boat == null:
		return
	var to_home: Vector3 = home_mark.global_position - boat.global_position
	var wanted_yaw: float = atan2(-to_home.x, -to_home.z)
	var wanted_look: float = angle_difference(boat.heading, wanted_yaw)
	var step: float = 1.0 - exp(-delta / maxf(_looking_back * 0.25, 0.05))
	camera.look(rad_to_deg(angle_difference(camera.look_yaw, wanted_look)) * step, 0.0)


# A pressure ridge cuts across the water between boat and home. The
# foremost lights die as the ridge reaches the chain, before the second ring.
func _update_passage() -> void:
	if _passage_time >= 5.2:
		_clear_passage()
		return
	var strength: float = smoothstep(0.0, 0.6, _passage_time)
	strength *= 1.0 - smoothstep(3.8, 5.2, _passage_time)
	var x: float = boat.global_position.x - 57.0 + 21.0 * _passage_time
	var z: float = boat.global_position.z + 4.0
	# Rise above the boat just long enough to see the lights below it.
	if camera != null:
		var lift: float = smoothstep(0.0, 2.6, _passage_time)
		lift *= 1.0 - smoothstep(3.3, 5.2, _passage_time)
		camera.zoom_to(lerpf(_before_zoom, camera.zoom_max, lift))
		camera.look(0.0, -44.0 * lift - rad_to_deg(camera.look_pitch))
	sea.set_instance_shader_parameter(&"undertow", Vector4(x, z, strength, _passage_time))


func _clear_passage() -> void:
	_passage_time = -1.0
	if camera != null:
		camera.zoom_to(_before_zoom)
		camera.look(0.0, -rad_to_deg(camera.look_pitch))
	sea.set_instance_shader_parameter(&"undertow", Vector4.ZERO)


func _on_stroked() -> void:
	if not _watch or answered_stroke or beat != Beat.ROWING or twin == null or not twin.visible:
		return
	answered_stroke = true
	_answer_time = 0.0
	var voice: Hum = Hum.new()
	boat.add_child(voice)
	voice.loudness = 0.48
	voice.hum()


func _on_talk_ended(tree_id: StringName) -> void:
	if tree_id == LINES:
		finish()


# A tween that runs on physics ticks, like everything that moves here.
func _new_tween() -> Tween:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	return _tween
