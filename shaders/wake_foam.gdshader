// The rowboat's wake and bow wave (BoatWake, scripts/sea/boat_wake.gd):
// painted foam lying on the water. The wake is a ribbon along the boat's
// recent path that spreads into a V behind the stern (its two arms soft and
// broken, a faint churned line down the middle); the bow wave two little
// curls either side of the stem.
//
// The meshes are laid flat; here each vertex is put on the sea's surface with
// the same wave maths as the water (wave_surface.gdshaderinc), so the foam
// rides the swell. A vertex raised above its node (the bow wave's curl) stays
// that much above the water.
//
// Vertex COLOR: r is how old the foam is (0 new, 1 gone), g how hard the boat
// was going when it was laid. UV.x runs across the ribbon (0 one edge, 0.5 the
// middle, 1 the other edge).
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled, world_vertex_coords;

#include "res://shaders/wave_surface.gdshaderinc"

instance uniform float night_foam = 0.;
uniform vec4 foam_color : source_color = vec4(0.78, 0.71, 0.74, 1.0);
uniform vec4 warm_color : source_color = vec4(1.0, 0.7, 0.42, 1.0);
// The direction towards the sun, as in the water's material.
uniform vec3 sun_direction = vec3(-0.37, 0.055, -0.93);
// A seamless noise for breaking the foam into patches.
uniform sampler2D foam_noise : filter_linear_mipmap, repeat_enable;
// How solid the newest foam is, and how far above the water it's drawn.
uniform float opacity : hint_range(0.0, 1.0) = 0.75;
uniform vec4 calm_pools[4];
uniform float churn = 0.0;
uniform float lift = 0.04;
// How strong this one is (the bow wave grows with speed). Set per node.
instance uniform float strength = 1.0;

varying vec3 v_world;
varying float v_sunward;

void vertex() {
	// VERTEX is already in world space (world_vertex_coords).
	float raised = VERTEX.y - NODE_POSITION_WORLD.y;
	vec2 still = still_point(VERTEX.xz);
	vec4 here = surface(still);
	// Match the sea's sheltered wave height at either end of the crossing.
	float share = 1.0;
	for (int i = 0; i < calm_pools.length(); i++) {
		vec4 pool = calm_pools[i];
		if (pool.w > 0.0) {
			float swell = smoothstep(pool.z, pool.w, distance(still, pool.xy));
			share = min(share, swell);
		}
	}
	VERTEX.y = mix(sea_level, here.y, mix(0.06, 1.0, share)) + lift + raised;
	v_world = VERTEX;
	vec3 from_eye = VERTEX - CAMERA_POSITION_WORLD;
	v_sunward = max(dot(normalize(from_eye.xz + vec2(0.0001)),
			normalize(sun_direction.xz + vec2(0.0001))), 0.0);
}

void fragment() {
	float age = COLOR.r;
	float power = clamp(COLOR.g * strength, 0.0, 1.0);
	float across = abs(UV.x * 2.0 - 1.0);
	float coarse = texture(foam_noise, v_world.xz * 0.18 + vec2(TIME * 0.01, 0.0)).r;
	float fine = texture(foam_noise, v_world.xz * 0.7 - vec2(0.0, TIME * 0.03)).r;
	// The two arms of the V: soft painted bands along the edges, their middle
	// wandering with a slow noise, their edges broken by a finer one. They
	// soften and widen as they age.
	float wobble = (coarse - 0.5) * 0.25;
	float arm_width = 0.1 + age * 0.12;
	float arm = 1.0 - smoothstep(arm_width * 0.2, arm_width, abs(across - 0.78 + wobble));
	arm *= smoothstep(0.25 + age * 0.35, 0.6 + age * 0.35, coarse * 0.6 + fine * 0.4);
	// A faint churned line down the middle, where the oars and the stern
	// stirred the water: much fainter than the arms, gone sooner.
	float centre = (1.0 - smoothstep(0.0, 0.18, across))
			* smoothstep(0.4, 0.75, fine) * 0.35 * (1.0 - smoothstep(0.0, 0.6, age));
	if (churn > 0.0) {
		float froth = texture(foam_noise, v_world.xz * 2.4 + vec2(TIME * 0.09, 0.0)).r;
		float lace = smoothstep(0.37, 0.78, fine * 0.52 + froth * 0.48);
		float wash = 1.0 - smoothstep(0.08, 0.45, abs(across - 0.6 + wobble));
		arm = mix(arm, (wash * 0.92 + 0.2) * lace, churn);
	}
	float shape = max(arm, centre) * (1.0 - smoothstep(0.85, 1.0, across));
	// Fades in brightness and strength as it ages, so the far end melts into
	// the water rather than stopping.
	float life = pow(1.0 - age, 1.6 + 2.8 * churn);
	ALPHA = smoothstep(0.05, 0.7, shape) * power * life * opacity;
	vec3 colour = mix(foam_color.rgb, warm_color.rgb, v_sunward * v_sunward * 0.35);
	if (night_foam > 0.) {
		colour = mix(vec3(.059, .074, .14), vec3(.26, .24, .34), fine);
		ALPHA *= mix(.46, .94, smoothstep(.24, .68, fine));
	}
	ALBEDO = colour * mix(0.55, 1.0, life);
}
