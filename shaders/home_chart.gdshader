shader_type canvas_item;
render_mode unshaded;

float grain(vec2 p) {
	vec3 q = fract(p.xyx * vec3(.1031, .1030, .0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 f = smoothstep(vec2(0.), vec2(1.), fract(p));
	vec2 i = floor(p);
	return mix(mix(grain(i), grain(i + vec2(1,0)), f.x),
			mix(grain(i + vec2(0,1)), grain(i + 1.), f.x), f.y);
}

// The sea uses the same projected metres as the camera, beyond the
// edges of the surveyed terrain as well as in the gaps between clouds.
uniform vec2 centre;
uniform vec2 span;
uniform vec2 ship;
uniform vec2 balloon;

void fragment() {
	vec2 p = centre + (UV - .5) * span;
	float wash = noise(p * .033) * .65 + noise(p * .11) * .35;
	float pigment = noise(p * .56) * .6 + noise(p * 1.8) * .4;
	float fleck = grain(floor(FRAGCOORD.xy)) - .5;
	vec3 sea = mix(vec3(.035, .255, .365), vec3(.095, .57, .60), wash);
	sea += .10 * (pigment - .5) + .032 * fleck;
	float ripples = noise((p + .28 * pigment) * vec2(.42, 2.8));
	sea += vec3(.24, .22, .17) * smoothstep(.76, .95, ripples) * (.22 + wash);
	sea += .045 * smoothstep(.69, .85, noise(p * vec2(1.5, 9.)));

	// Keep the shadows and wake anchored to the two offshore miniatures.
	vec2 keel = p - ship;
	keel = mat2(vec2(.94, -.342), vec2(.342, .94)) * keel;
	float hull = length(keel / vec2(10., 3.6));
	float wake = 1. - smoothstep(.0, .7, abs(abs(keel.y) - 2.8 + .19 * keel.x));
	sea += vec3(.64, .8, .72) * wake * ripples * smoothstep(-26., -4., keel.x)
			* (1. - smoothstep(4., 9., keel.x));
	sea *= .63 + .37 * smoothstep(.65, 1.45, hull + pigment * .2);
	float shade = length((p - balloon - vec2(5., 4.)) / vec2(8., 5.));
	sea *= .67 + .33 * smoothstep(.55, 1.2, shade + pigment * .25);
	sea *= 1. - .2 * dot(UV - .5, UV - .5);
	COLOR = vec4(sea, 1.);
}
