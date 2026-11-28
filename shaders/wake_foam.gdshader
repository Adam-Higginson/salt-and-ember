// The rowboat's wake and bow wave (BoatWake, scripts/sea/boat_wake.gd):
// painted foam lying on the water. The wake is a ribbon along the boat's
// recent path; the bow wave two little curls either side of the stem.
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

uniform vec4 foam_color : source_color = vec4(0.62, 0.6, 0.8, 1.0);
uniform vec4 warm_color : source_color = vec4(1.0, 0.7, 0.42, 1.0);
// The direction towards the sun, as in the water's material.
uniform vec3 sun_direction = vec3(-0.37, 0.055, -0.93);
// A seamless noise for breaking the foam into patches.
uniform sampler2D foam_noise : filter_linear_mipmap, repeat_enable;
// How solid the newest foam is, and how far above the water it's drawn.
uniform float opacity : hint_range(0.0, 1.0) = 0.7;
uniform float lift = 0.04;
// How strong this one is (the bow wave grows with speed). Set per node.
instance uniform float strength = 1.0;

varying vec3 v_world;
varying float v_sunward;

void vertex() {
	// VERTEX is already in world space (world_vertex_coords).
	float raised = VERTEX.y - NODE_POSITION_WORLD.y;
	vec4 here = surface(still_point(VERTEX.xz));
	VERTEX.y = here.y + lift + raised;
	v_world = VERTEX;
	vec3 from_eye = VERTEX - CAMERA_POSITION_WORLD;
	v_sunward = max(dot(normalize(from_eye.xz + vec2(0.0001)),
			normalize(sun_direction.xz + vec2(0.0001))), 0.0);
}

void fragment() {
	float age = COLOR.r;
	float power = COLOR.g * strength;
	float across = abs(UV.x * 2.0 - 1.0);
	float coarse = texture(foam_noise, v_world.xz * 0.22 + vec2(TIME * 0.01, 0.0)).r;
	float fine = texture(foam_noise, v_world.xz * 0.9 - vec2(0.0, TIME * 0.03)).r;
	float churn = coarse * 0.6 + fine * 0.4;
	// Two thin broken lines along the edges last longest; the middle is a few
	// churned patches that open up and break away as they age.
	float wobble = (coarse - 0.5) * 0.2;
	float lines = (1.0 - smoothstep(0.03, 0.07 + age * 0.06, abs(across - 0.8 + wobble)))
			* smoothstep(0.42 + age * 0.3, 0.5 + age * 0.3, coarse * 0.7 + fine * 0.3);
	float middle = (1.0 - smoothstep(0.25, 0.7, across))
			* smoothstep(0.56 + age * 0.22, 0.63 + age * 0.22, churn);
	float shape = max(lines, middle) * (1.0 - smoothstep(0.9, 1.0, across));
	float life = 1.0 - smoothstep(0.45, 1.0, age);
	// Painted: a crisp edge, not a soft fade.
	float painted = smoothstep(0.4, 0.5, shape * clamp(power, 0.0, 1.0));
	ALPHA = painted * life * opacity;
	ALBEDO = mix(foam_color.rgb, warm_color.rgb, v_sunward * v_sunward * 0.45);
}
