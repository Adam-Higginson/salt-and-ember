// What water does to light round the home island's reef (#1143): the one place it is worked out,
// so the sea seen from the jetty and the reef seen from inside it are the same water.
//
// Four things are kept apart, as they are in the sea:
//   soak      how much of red, green and blue each metre of water takes. Red goes first.
//   murk     how much each metre scatters back: the haze, which has the daylight's colour in it.
//   daylight  the light that gets through the surface, which soaks away with depth.
//   caustics  the net of light the waves throw, which needs sun, a clear way up and a floor.
uniform vec3 soak = vec3(0.20, 0.052, 0.036);
uniform float murk : hint_range(0.0, 0.3) = 0.034;
// The colour the water glows with where there's light in it, near the surface.
uniform vec3 water_glow : source_color = vec3(0.10, 0.52, 0.58);
// How bright the day is under the surface, and the sun's own share of it.
uniform float daylight = 1.0;
uniform vec3 sunlight : source_color = vec3(1.0, 0.86, 0.6);
// Towards the sun as it is under water: bent up towards straight overhead.
uniform vec3 sun_under = vec3(-0.3, 0.8, -0.5);
uniform sampler2D caustic_net : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float caustic_strength : hint_range(0.0, 4.0) = 1.0;
uniform float caustic_size : hint_range(0.5, 20.0) = 4.6;
// How bright the bed is made to look: the eye does this for itself, under water.
uniform float bed_light = 1.35;
// How deep it has to be before the bed is lit through the water and not as dry land.
uniform float lit_from = 0.7;
// How finely the shade under rocks is looked for: 0 for none.
uniform float shade_steps = 5.0;
// How strong the shafts are.
uniform float shaft_strength : hint_range(0.0, 4.0) = 1.0;
// The height of whatever stands highest at each spot (rock, arch, jetty), for shade.
uniform sampler2D roof_map : repeat_disable, filter_linear;
uniform vec4 roof_area = vec4(-128.0, -128.0, 256.0, 256.0);
uniform float roof_known = 0.0;

// The end of the island's sea: which way it lies (x and z), and how near it is, 0 to 1.
uniform vec3 edge_dark = vec3(0.0, -1.0, 0.0);

// The Dark Cut (ReefCut): a slot in the reef no daylight gets down. How much of it is there to be seen,
// 0 to 1; the line it darkens along and how far from it; its room (x, z and half sizes) and roof.
uniform float cut_shows = 0.0;
uniform vec3 cut_mouth = vec3(0.0);
uniform vec3 cut_darkest = vec3(0.0, -1.0, 0.0);
uniform vec2 cut_hall = vec2(2.6, 5.2);
uniform vec4 cut_room = vec4(0.0);
uniform vec2 cut_roof = vec2(-13.0, -19.0);

// How dark the water is at [spot], 0 to 1. ReefCut.dark_at is the same sum: change both together.
float shut_in(vec3 spot) {
	vec3 way = cut_darkest - cut_mouth;
	float along = clamp(dot(spot - cut_mouth, way) / dot(way, way), 0.0, 1.0);
	float hall = (1.0 - smoothstep(cut_hall.x, cut_hall.y, distance(spot, cut_mouth + way * along)))
			* smoothstep(0.0, 0.8, along);
	vec2 out_by = max(abs(spot.xz - cut_room.xy) - cut_room.zw, vec2(0.0));
	float room = (1.0 - smoothstep(0.0, 1.5, length(out_by))) * (1.0 - smoothstep(cut_roof.y, cut_roof.x, spot.y));
	return cut_shows * max(hall, room);
}

// What is left of [seen], [far] metres off along [ray], with the edge that near: cold and nearly
// black out that way and down, and still the reef's own blue behind you.
vec3 edge_shade(vec3 seen, vec3 ray, float far) {
	float that_way = smoothstep(-0.75, 0.55, dot(ray.xz, edge_dark.xy) - ray.y * 0.45);
	float dark = edge_dark.z * that_way * (1.0 - exp(-far * 0.14));
	float grey = dot(seen, vec3(0.2, 0.5, 0.3));
	return mix(seen, grey * vec3(0.38, 0.62, 1.0), dark * 0.75) * (1.0 - 0.9 * dark);
}

// How much of each colour is left after [metres] of water.
vec3 soaked(float metres) {
	return exp(-soak * max(metres, 0.0));
}

// Whether the sun reaches [spot], 0 to 1: a short walk up the light over the roof map.
float sun_reaches(vec3 spot, float steps) {
	if (roof_known < 0.5) {
		return 1.0;
	}
	float open = 1.0;
	float far = min(-spot.y, 14.0) / max(sun_under.y, 0.2);
	for (float i = 1.0; i <= steps; i += 1.0) {
		vec3 on = spot + sun_under * far * pow(i / steps, 1.6);
		vec2 uv = (on.xz - roof_area.xy) / roof_area.zw;
		float roof = textureLod(roof_map, uv, 0.0).r - 200.0;
		open = min(open, 1.0 - smoothstep(0.15, 0.9 + 0.08 * far, roof - on.y));
	}
	return open;
}

// The net of light where the sun's ray through [spot] came through the surface.
float caustics_at(vec3 spot, float time, float blur) {
	vec2 came_in = spot.xz + sun_under.xz / max(sun_under.y, 0.2) * -spot.y;
	vec2 uv = came_in / caustic_size;
	float a = textureLod(caustic_net, uv + vec2(0.021, 0.013) * time, blur).r;
	float b = textureLod(caustic_net, uv * 0.83 + vec2(0.37, 0.61) - vec2(0.017, 0.024) * time, blur).g;
	return pow((a + b) * 1.28, 2.6);
}

// The glow's own colour that deep: turquoise near the top, blue on the reef, violet past the edge.
vec3 glow_at(float deep) {
	vec3 blue = water_glow * vec3(0.55, 0.70, 1.0);
	vec3 violet = water_glow * vec3(0.42, 0.26, 0.62);
	return mix(mix(water_glow, blue, smoothstep(3.0, 13.0, deep)), violet, smoothstep(13.0, 30.0, deep));
}

// Light scattered into a look of [far] metres along [ray] from [eye] (both under the surface at 0):
// worked out in full, not stepped, so near things are clear and the deep is truly dark.
vec3 haze(vec3 eye, vec3 ray, float far) {
	vec3 falls = soak * 1.15 + murk * 0.35;
	vec3 thins = soak + murk;
	vec3 rate = thins - falls * ray.y;
	rate = mix(rate, vec3(0.0005), lessThan(abs(rate), vec3(0.0005)));
	vec3 lit = exp(falls * min(eye.y, 0.0));
	float half_way = max(-(eye.y + ray.y * min(far, 24.0) * 0.5), 0.0);
	return glow_at(half_way) * daylight * lit * (vec3(1.0) - exp(-rate * far)) / rate * (murk * 1.6);
}

// The same haze with the cut in the way of it: water in the dark has no light to scatter, so from inside,
// the way out is still blue.
vec3 haze_past_the_cut(vec3 eye, vec3 ray, float far) {
	const float LOOKS = 7.0;
	float near = min(far, 32.0);
	float stride = near / LOOKS;
	vec3 seen = vec3(0.0);
	for (float i = 0.0; i < LOOKS; i += 1.0) {
		float along = i * stride;
		vec3 at = eye + ray * along;
		seen += haze(at, ray, stride) * exp(-(soak + murk) * along)
				* (1.0 - 0.97 * shut_in(at + ray * stride * 0.5));
	}
	if (far > near) {
		seen += haze(eye + ray * near, ray, far - near) * exp(-(soak + murk) * near);
	}
	return seen;
}

// The sun's colour that deep: whatever the hour, only blue gets far down.
vec3 sun_at(float deep) {
	float bright = dot(sunlight, vec3(0.3, 0.5, 0.2));
	return mix(sunlight, vec3(0.42, 0.72, 1.0) * bright, smoothstep(5.0, 20.0, deep));
}

// The daylight that falls on something at [spot] facing [facing], seen from [far] metres off.
vec3 light_under(vec3 spot, vec3 facing, float far, float time) {
	float deep = max(-spot.y, 0.0);
	float reach = sun_reaches(spot + facing * 0.12, shade_steps);
	float falls = smoothstep(-0.05, 0.65, dot(facing, sun_under));
	float net = caustics_at(spot, time, clamp(deep * 0.09 + far * 0.035, 0.0, 5.0));
	float focus = smoothstep(0.0, 1.6, deep) * exp(-deep * 0.055);
	// Down a wall the net would only smear.
	net = mix(0.45, net, smoothstep(0.62, 0.90, facing.y));
	vec3 sun = sun_at(deep) * reach * falls * (0.55 + net * caustic_strength * focus * 2.4);
	vec3 fill = mix(water_glow, vec3(1.0), 0.58) * (0.80 + 0.24 * facing.y);
	// Close to, in the deep, there is still a little to see by.
	fill *= 1.0 + 1.3 * exp(-far * 0.22) * smoothstep(5.0, 18.0, deep);
	// The picture already has the hour's light in it, so this is a share: one in no water at all.
	return mix(vec3(1.0), soaked(deep * 1.12) * (fill + sun) * bed_light, smoothstep(0.0, lit_from, deep));
}
