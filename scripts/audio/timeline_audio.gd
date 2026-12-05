class_name TimelineAudio
extends Node
## Music and sounds from a Timeline. In Godot's Animation panel, add a
## [b]Call Method Track[/b] on this node and put keys on it:
## [br]- [code]play_music(track, fade)[/code],
## [code]crossfade_music(track, seconds)[/code] and [code]stop_music(fade)[/code],
## as [code]@music[/code] does in a conversation;
## [br]- [code]play_sound(sound)[/code], a sound of the library
## ([constant AudioLibrary.SOUND_FOLDER]). A third-party recording goes on a
## Timeline this way, so the scene never holds the file.
##
## The names are the ones [code]@music[/code] and [code]@sound[/code] use, and the
## story checker reads them. Skipping a cutscene leaves the music as the clip
## ends it, at once (a later [code]@music[/code] line still wins), and plays no
## sound. A looping clip does its keys again every pass; one already going round
## when it's skipped leaves the music as it is.

## The calls that change the music, which a skip has to put on.
const MUSIC_CALLS: Array[StringName] = [&"play_music", &"crossfade_music", &"stop_music"]

# Skips whose keys haven't been made yet: whatever those set off isn't meant.
# A count, because one skip can jump several clips in the same frame.
var _jumps: int = 0


## Brings in [param track] over [param fade] seconds.
func play_music(track: StringName, fade: float = MusicPlayer.DEFAULT_FADE) -> void:
	if _jumps == 0:
		_bring_in(track, fade, false)


## Crossfades to [param track] over [param seconds].
func crossfade_music(track: StringName,
		seconds: float = MusicPlayer.DEFAULT_CROSSFADE) -> void:
	if _jumps == 0:
		_bring_in(track, seconds, true)


## Fades the music out over [param fade] seconds.
func stop_music(fade: float = MusicPlayer.DEFAULT_STOP) -> void:
	if _jumps == 0:
		Audio.stop_music(fade)


## Plays the library's [param sound] once.
func play_sound(sound: StringName) -> void:
	if _jumps == 0 and not Audio.play_sound(sound):
		_warn("sound", sound, AudioLibrary.SOUND_FOLDER)


## Jumps [param player] over [param clip], as a skip does, by calling
## [param jump]. The keys of any TimelineAudio that the jump sets off are
## ignored, and the music the clip had still to put on is put on at once,
## before this returns: a later [code]@music[/code] line has the last word.
## Call it before the player is told to play the clip.
static func jump_over(player: AnimationPlayer, clip: StringName, jump: Callable) -> void:
	var animation: Animation = player.get_animation(clip)
	# Keys up to here have already been played.
	var passed: float = -1.0
	if player.is_playing() and player.current_animation == clip:
		# A loop under way puts nothing on: which pass it's on can't be told, and
		# a key it has had would undo what the script asked for since.
		passed = (player.current_animation_position
				if animation.loop_mode == Animation.LOOP_NONE else animation.length)
	var base: Node = player.get_node_or_null(player.root_node)
	var targets: Array[TimelineAudio] = []
	var last_at: float = -1.0
	var last_target: TimelineAudio = null
	var last_method: StringName = &""
	var last_params: Array = []
	for track: int in animation.get_track_count():
		if base == null or animation.track_get_type(track) != Animation.TYPE_METHOD \
				or not animation.track_is_enabled(track):
			continue
		var target: TimelineAudio = \
				base.get_node_or_null(animation.track_get_path(track)) as TimelineAudio
		if target == null:
			continue
		targets.append(target)
		for key: int in animation.track_get_key_count(track):
			var at: float = animation.track_get_key_time(track, key)
			var method: StringName = animation.method_track_get_name(track, key)
			if at <= passed or at < last_at or not MUSIC_CALLS.has(method):
				continue
			last_at = at
			last_target = target
			last_method = method
			last_params = animation.method_track_get_params(track, key)
	for target: TimelineAudio in targets:
		target._jumps += 1
	jump.call()
	if last_target != null:
		last_target._put_on(last_method, last_params)
	# Godot makes the calls the jump set off at the end of the frame, in the
	# order asked for: this comes after them.
	(func() -> void:
		for target: TimelineAudio in targets:
			if is_instance_valid(target):
				target._jumps -= 1
	).call_deferred()


# The music call [param method] with no time to fade, even while quiet.
func _put_on(method: StringName, params: Array) -> void:
	if method == &"stop_music":
		Audio.stop_music(0.0)
	elif not params.is_empty():
		_bring_in(StringName(str(params[0])), 0.0, method == &"crossfade_music")


func _bring_in(track: StringName, seconds: float, crossing: bool) -> void:
	var found: bool = (Audio.crossfade_music(track, seconds) if crossing
			else Audio.play_music(track, seconds))
	if not found:
		_warn("music track", track, AudioLibrary.MUSIC_FOLDER)


func _warn(kind: String, wanted: StringName, folder: String) -> void:
	push_warning("%s: a Timeline asks for the %s '%s', and there's none in %s"
			% [get_path(), kind, wanted, folder])
