// The drops a fall throws up where it lands, and the ones that come away from
// its curtain on the way down (Waterfall, scripts/terrain/waterfall.gd). Each
// is one square of a MultiMesh on its own path: thrown, then falling, drawn
// as a short streak along the way it is going.
//
// A drop's place in the MultiMesh is where it starts, its x axis how far
// across the fall that wanders, its z axis the way the water runs.
// INSTANCE_CUSTOM: x a seed; y the drop below it before it is gone, in metres
// (0 for one thrown up from the foot); z its size in metres; w how fast it is
// thrown.
shader_type spatial;
render_mode cull_disabled, depth_draw_never, blend_mix, shadows_disabled, specular_disabled;

uniform vec4 colour : source_color = vec4(0.93, 0.97, 1.0, 1.0);
uniform float strength : hint_range(0.0, 1.0) = 0.7;
uniform float own_light : hint_range(0.0, 1.0) = 0.2;

const float GRAVITY = 7.5;

varying flat float fade;


float hash(float n) {
	return fract(sin(n * 91.345) * 47453.5453);
}


void vertex() {
	float seed = INSTANCE_CUSTOM.x;
	float below = INSTANCE_CUSTOM.y;
	float thrown = INSTANCE_CUSTOM.w * (0.55 + 0.6 * hash(seed + 5.0));
	float up = below > 0.0 ? 0.0 : thrown;
	// Until it is back where it began, or has fallen as far as it can.
	float life = (up + sqrt(up * up + 2.0 * GRAVITY * below)) / GRAVITY;
	float clock = TIME / life + hash(seed);
	float age = fract(clock);
	float turn = floor(clock);
	float a = hash(seed + turn * 0.37) * 2.0 - 1.0;
	float b = hash(seed * 1.7 + turn * 0.53);
	vec3 across = MODEL_MATRIX[0].xyz;
	vec3 flow = normalize(MODEL_MATRIX[2].xyz);
	float seconds = age * life;
	vec3 speed = flow * thrown * (0.15 + 0.55 * b) + normalize(across) * a * thrown * 0.45
			+ vec3(0.0, up, 0.0);
	vec3 at = MODEL_MATRIX[3].xyz + across * a + speed * seconds;
	at.y -= 0.5 * GRAVITY * seconds * seconds;
	vec3 going = speed - vec3(0.0, GRAVITY * seconds, 0.0);
	vec3 along = going / max(length(going), 0.001);
	vec3 side = normalize(cross(along, normalize(CAMERA_POSITION_WORLD - at)));
	float size = INSTANCE_CUSTOM.z * (0.6 + 0.8 * b);
	float drawn_out = size * (1.0 + 0.45 * length(going));
	VERTEX = at + side * VERTEX.x * size + along * VERTEX.y * drawn_out;
	MODELVIEW_MATRIX = VIEW_MATRIX;
	MODELVIEW_NORMAL_MATRIX = mat3(VIEW_MATRIX);
	NORMAL = INV_VIEW_MATRIX[2].xyz;
	fade = smoothstep(0.0, 0.08, age) * (1.0 - smoothstep(0.82, 1.0, age));
}


void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	ALPHA = (1.0 - smoothstep(0.35, 1.0, length(p))) * fade * strength;
	ALBEDO = colour.rgb;
	EMISSION = colour.rgb * own_light;
	ROUGHNESS = 1.0;
}


void light() {
	// A drop is a little lens: it glows with the sun behind it.
	float through = pow(clamp(dot(-VIEW, LIGHT), 0.0, 1.0), 3.0) * 1.5;
	DIFFUSE_LIGHT += (0.75 + through) * ATTENUATION * LIGHT_COLOR / PI;
}
