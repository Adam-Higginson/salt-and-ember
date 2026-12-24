class_name ReactionVoices
extends RefCounted
## The noises people make when startled (#949): a gasp, yelp, huff or "ooh" in the
## [member Person.reaction_voice] of whoever it is, and a soft thud when food hits
## them. A missing file is silence, so the game runs without the art.

## Every take, written out in full so [ExportList] can find it.
const TAKES: Dictionary[StringName, Array] = {
	&"woman_gasp": [
		"res://assets/third_party/elevenlabs/reactions/woman_gasp_1.ogg",
		"res://assets/third_party/elevenlabs/reactions/woman_gasp_2.ogg"],
	&"woman_yelp": [
		"res://assets/third_party/elevenlabs/reactions/woman_yelp_1.ogg",
		"res://assets/third_party/elevenlabs/reactions/woman_yelp_2.ogg"],
	&"woman_huff": [
		"res://assets/third_party/elevenlabs/reactions/woman_huff_1.ogg"],
	&"woman_ooh": [
		"res://assets/third_party/elevenlabs/reactions/woman_ooh_1.ogg",
		"res://assets/third_party/elevenlabs/reactions/woman_ooh_2.ogg"],
	&"man_gasp": [
		"res://assets/third_party/elevenlabs/reactions/man_gasp_1.ogg",
		"res://assets/third_party/elevenlabs/reactions/man_gasp_2.ogg"],
	&"man_yelp": [
		"res://assets/third_party/elevenlabs/reactions/man_yelp_1.ogg",
		"res://assets/third_party/elevenlabs/reactions/man_yelp_2.ogg"],
	&"man_huff": [
		"res://assets/third_party/elevenlabs/reactions/man_huff_1.ogg",
		"res://assets/third_party/elevenlabs/reactions/man_huff_2.ogg"],
	&"man_ooh": [
		"res://assets/third_party/elevenlabs/reactions/man_ooh_1.ogg",
		"res://assets/third_party/elevenlabs/reactions/man_ooh_2.ogg"],
	&"old_woman_gasp": [
		"res://assets/third_party/elevenlabs/reactions/old_woman_gasp_1.ogg",
		"res://assets/third_party/elevenlabs/reactions/old_woman_gasp_2.ogg"],
	&"old_woman_yelp": [
		"res://assets/third_party/elevenlabs/reactions/old_woman_yelp_1.ogg",
		"res://assets/third_party/elevenlabs/reactions/old_woman_yelp_2.ogg"],
	&"old_woman_huff": [
		"res://assets/third_party/elevenlabs/reactions/old_woman_huff_1.ogg",
		"res://assets/third_party/elevenlabs/reactions/old_woman_huff_2.ogg"],
	&"old_woman_ooh": [
		"res://assets/third_party/elevenlabs/reactions/old_woman_ooh_1.ogg",
		"res://assets/third_party/elevenlabs/reactions/old_woman_ooh_2.ogg"],
	&"old_man_gasp": [
		"res://assets/third_party/elevenlabs/reactions/old_man_gasp_1.ogg",
		"res://assets/third_party/elevenlabs/reactions/old_man_gasp_2.ogg"],
	&"old_man_yelp": [
		"res://assets/third_party/elevenlabs/reactions/old_man_yelp_1.ogg",
		"res://assets/third_party/elevenlabs/reactions/old_man_yelp_2.ogg"],
	&"old_man_huff": [
		"res://assets/third_party/elevenlabs/reactions/old_man_huff_1.ogg",
		"res://assets/third_party/elevenlabs/reactions/old_man_huff_2.ogg"],
	&"old_man_ooh": [
		"res://assets/third_party/elevenlabs/reactions/old_man_ooh_1.ogg",
		"res://assets/third_party/elevenlabs/reactions/old_man_ooh_2.ogg"],
	&"child_gasp": [
		"res://assets/third_party/elevenlabs/reactions/child_gasp_1.ogg",
		"res://assets/third_party/elevenlabs/reactions/child_gasp_2.ogg"],
	&"child_yelp": [
		"res://assets/third_party/elevenlabs/reactions/child_yelp_1.ogg",
		"res://assets/third_party/elevenlabs/reactions/child_yelp_2.ogg"],
	&"child_huff": [
		"res://assets/third_party/elevenlabs/reactions/child_huff_1.ogg",
		"res://assets/third_party/elevenlabs/reactions/child_huff_2.ogg"],
	&"child_ooh": [
		"res://assets/third_party/elevenlabs/reactions/child_ooh_1.ogg",
		"res://assets/third_party/elevenlabs/reactions/child_ooh_2.ogg"],
	&"thud": [
		"res://assets/third_party/elevenlabs/reactions/thud_1.ogg",
		"res://assets/third_party/elevenlabs/reactions/thud_2.ogg"],
}
const VOICES: Dictionary[Person.Voice, String] = {
	Person.Voice.WOMAN: "woman",
	Person.Voice.MAN: "man",
	Person.Voice.OLD_WOMAN: "old_woman",
	Person.Voice.OLD_MAN: "old_man",
	Person.Voice.CHILD: "child",
}

## The take each sound last used, so it isn't heard twice running.
static var _last: Dictionary[StringName, int] = {}


## How long after the swing a gasp comes, so the knife's swoosh is over, and
## after the thud a yelp does, so both are heard.
const AFTER_SWOOSH: float = 0.25
const AFTER_THUD: float = 0.07


## Which sound [param kind] calls for, or &"" for someone who makes none.
static func sound_for(voice: Person.Voice, kind: Commotion.Kind, cross: bool) -> StringName:
	if not VOICES.has(voice):
		return &""
	var noise: String = "gasp"
	match kind:
		Commotion.Kind.STRUCK:
			noise = "yelp"
		Commotion.Kind.NEAR_MISS:
			noise = "huff" if cross else "gasp"
		Commotion.Kind.FLY_PAST:
			noise = "huff" if cross else "ooh"
		_:
			noise = "huff" if cross else "gasp"
	return StringName("%s_%s" % [VOICES[voice], noise])


## Plays [param person]'s noise from [param player], with a thud beside it if
## they were struck.
static func play(player: AudioStreamPlayer3D, person: Person, kind: Commotion.Kind,
		cross: bool, rng: RandomNumberGenerator) -> void:
	if player == null or not player.is_inside_tree():
		return
	if kind == Commotion.Kind.STRUCK:
		_thud(player, rng)
	var voice: Person.Voice = Person.Voice.UNSET if person == null else person.reaction_voice
	var stream: AudioStream = _take(sound_for(voice, kind, cross), rng)
	if stream == null:
		return
	stop(player)
	player.stream = stream
	# Only a little of their beep pitch: the takes are already their sort of voice.
	player.pitch_scale = lerpf(1.0, person.voice_pitch, 0.2) * rng.randf_range(0.96, 1.04)
	var wait: float = 0.0
	if kind == Commotion.Kind.STRUCK:
		wait = AFTER_THUD
	elif kind == Commotion.Kind.KNIFE:
		wait = AFTER_SWOOSH
	if wait <= 0.0:
		player.play()
		return
	var due: int = player.get_meta(&"noise", 0)
	# By its id: they can be gone with their scene by then.
	var id: int = player.get_instance_id()
	player.get_tree().create_timer(wait, false).timeout.connect(func() -> void:
		var still: AudioStreamPlayer3D = instance_from_id(id) as AudioStreamPlayer3D
		if still != null and still.get_meta(&"noise", 0) == due:
			still.play())


## Stops [param player], and any noise it was still waiting to make.
static func stop(player: AudioStreamPlayer3D) -> void:
	var due: int = player.get_meta(&"noise", 0)
	player.set_meta(&"noise", due + 1)
	player.stop()


static func _thud(beside: AudioStreamPlayer3D, rng: RandomNumberGenerator) -> void:
	var stream: AudioStream = _take(&"thud", rng)
	if stream == null:
		return
	var thud: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	thud.stream = stream
	thud.unit_size = beside.unit_size
	thud.max_distance = beside.max_distance
	thud.volume_db = 0.0
	thud.pitch_scale = rng.randf_range(0.92, 1.08)
	thud.finished.connect(thud.queue_free)
	beside.add_child(thud)
	thud.play()


static func _take(sound: StringName, rng: RandomNumberGenerator) -> AudioStream:
	if not TAKES.has(sound):
		return null
	var takes: Array = TAKES[sound]
	var index: int = rng.randi_range(0, takes.size() - 1)
	if takes.size() > 1 and index == _last.get(sound, -1):
		index = (index + 1) % takes.size()
	_last[sound] = index
	var path: String = takes[index]
	if not ResourceLoader.exists(path):
		return null
	return load(path) as AudioStream
