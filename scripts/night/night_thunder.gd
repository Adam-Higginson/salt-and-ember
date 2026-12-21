extends AudioStreamWAV
## The same rolling thunder inside and outside. The walls muffle the crack.


func _init(close: bool = false) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 771
	mix_rate = 11025
	format = AudioStreamWAV.FORMAT_16_BITS
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(mix_rate * 8)
	var low: float = 0.0
	var mid: float = 0.0
	for i: int in mix_rate * 4:
		var t: float = float(i) / mix_rate
		var noise: float = rng.randf_range(-1.0, 1.0)
		low = lerpf(low, noise, 0.063)
		mid = lerpf(mid, low, 0.1)
		var roll: float = smoothstep(0.0, 0.08, t) * (1.0 - smoothstep(0.3, 4.0, t))
		var sample: float = (mid * 3.4 + low * exp(-5.0 * t)) * roll
		if close:
			# A sharp initial report splits into two shorter echoes over the roll.
			var split: float = maxf(0.0, t - 0.125)
			var echo: float = maxf(0.0, t - 0.32)
			var crack: float = exp(-16.0 * t) + 0.7 * exp(-22.0 * split) * smoothstep(0.0, 0.003, split)
			crack += 0.45 * exp(-14.0 * echo) * smoothstep(0.0, 0.003, echo)
			sample = tanh(sample * 1.35 + (noise * 0.58 + low * 3.8) * crack * smoothstep(0.0, 0.003, t))
		bytes.encode_s16(i * 2, clampi(roundi(sample * 32767.0), -32767, 32767))
	data = bytes
