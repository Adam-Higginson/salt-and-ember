// Where a line hangs between two points, as [RopeLine] says each frame: shared by the
// rope and the chain (#873).
uniform vec3 from_point = vec3(0.0);
uniform vec3 to_point = vec3(1.0, 0.0, 0.0);
// How far the middle is out of line: its sag and the wind.
uniform vec3 bow = vec3(0.0);
// A shiver running along it: how far, how many waves, and where it's got to.
uniform vec3 shiver = vec3(0.0);
uniform float waves = 3.0;
uniform float phase = 0.0;
// A weight pulling it down, and how far along.
uniform vec3 dip = vec3(0.0);
uniform float dip_at = 0.5;


vec3 line_at(float t) {
	float hang = 4.0 * t * (1.0 - t);
	float weight = t < dip_at ? t / max(dip_at, 0.001) : (1.0 - t) / max(1.0 - dip_at, 0.001);
	return mix(from_point, to_point, t) + bow * hang + dip * weight
			+ shiver * sin(t * waves * TAU + phase) * min(1.0, hang * 2.0);
}
