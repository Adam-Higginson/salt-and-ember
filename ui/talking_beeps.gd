class_name TalkingBeeps
extends AudioStreamPlayer
## The soft beeps under somebody's words as they type out (#864): lower for a
## gruff voice, higher for a bright one ([member Person.voice_pitch]).
##
## Every [DialogueBox] makes its own, so nothing has to be set up for a new
## scene. Narration has nobody to beep for, so it's silent. The player sets how
## loud they are in the pause menu ([method GameSettings.talking]).

const MIX_RATE: int = 22050
## The beep's note, in hertz, before a speaker's pitch is applied.
const HERTZ: float = 520.0
const SECONDS: float = 0.045
## A beep sounds for every this-many letters.
const LETTERS_PER_BEEP: int = 2
## How far each beep's pitch wanders from the speaker's, as a fraction.
const PITCH_WANDER: float = 0.06
## How loud they are with the player's setting all the way up, in decibels.
const LOUDEST_DB: float = -11.0

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _speaking: bool = false
var _voice_pitch: float = 1.0
var _letters: int = 0


func _ready() -> void:
	Seeding.apply(_rng, self, &"talking_beeps")
	stream = make_beep()
	# One beep may still be fading as the next begins.
	max_polyphony = 2


## Gets ready for a line said by [param speaker], or by nobody (a narrator).
func begin_line(speaker: Person) -> void:
	_speaking = speaker != null
	_voice_pitch = speaker.voice_pitch if speaker != null else 1.0
	_letters = 0


## Beeps for [param letter] as it's typed, if it's this letter's turn. Spaces
## are silent and aren't counted. Returns whether it beeped.
func on_letter(letter: String) -> bool:
	if not _speaking or letter.strip_edges().is_empty():
		return false
	_letters += 1
	if (_letters - 1) % LETTERS_PER_BEEP != 0:
		return false
	var loudness: float = GameSettings.talking()
	if is_zero_approx(loudness):
		return false
	volume_db = LOUDEST_DB + linear_to_db(loudness)
	pitch_scale = maxf(0.05,
			_voice_pitch * _rng.randf_range(1.0 - PITCH_WANDER, 1.0 + PITCH_WANDER))
	play()
	return true


## The beep: a short tone with a little overtone that fades away quickly.
static func make_beep() -> AudioStreamWAV:
	var count: int = int(MIX_RATE * SECONDS)
	var data: PackedByteArray = PackedByteArray()
	data.resize(count * 2)
	for i: int in count:
		var time: float = float(i) / MIX_RATE
		var fade: float = pow(1.0 - float(i) / count, 2.0)
		var wave: float = sin(TAU * HERTZ * time) + 0.3 * sin(TAU * HERTZ * 2.0 * time)
		data.encode_s16(i * 2, int(clampf(wave * fade * 0.6, -1.0, 1.0) * 32767.0))
	var beep: AudioStreamWAV = AudioStreamWAV.new()
	beep.format = AudioStreamWAV.FORMAT_16_BITS
	beep.mix_rate = MIX_RATE
	beep.data = data
	return beep
