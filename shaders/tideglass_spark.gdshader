shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

// Negative during the travelling glint, zero to one for the departing flecks.
instance uniform float phase = -1.0;

void vertex() {
	// Keep the point facing the eye and let the world occlude it.
	vec3 centre = MODELVIEW_MATRIX[3].xyz;
	if (phase < 0.0) {
		float size = length(MODELVIEW_MATRIX[1].xyz);
		float wide = length(vec2(MODELVIEW_MATRIX[0].x, MODELVIEW_MATRIX[2].x * 0.44));
		centre += vec3(wide * (-0.087 + 0.071 * (phase + 1.0)), 0.122 * size, 0.168 * size);
		VERTEX.xy *= 0.36 * size;
	}
	MODELVIEW_MATRIX = mat4(vec4(1,0,0,0), vec4(0,1,0,0), vec4(0,0,1,0), vec4(centre,1));
}

void fragment() {
	vec2 point = UV * 2.0 - 1.0;
	vec3 gold = vec3(1.0,0.57,0.14);
	if (phase < 0.0) {
		float pulse = pow(sin(-phase * PI), 2.0);
		float angle = 0.25 + 0.32 * phase;
		vec2 axis = vec2(cos(angle), sin(angle));
		vec2 p = abs(mat2(axis, vec2(-axis.y,axis.x)) * point);
		float span = max(0.01, pulse);
		float rays = pow(max(0.0, 1.0 - max(p.x,p.y)/span), 2.1)
				* exp(-min(p.x,p.y) * 49.0);
		float hot = exp(-dot(p,p)*110.0);
		ALBEDO = gold * exp(-dot(p,p)*10.0) * 0.58 + vec3(1.0,0.90,0.67) * (hot*2.4 + rays*3.1);
		ALPHA = pulse;
	} else {
		float light = 0.0;
		for (int i = 0; i < 6; i++) {
			float k = float(i);
			float t = clamp(phase * 1.25 - mod(k, 3.0)*0.12, 0.0, 1.0);
			vec2 dir = vec2(cos(k*2.4), sin(k*2.4));
			vec2 centre = dir * (0.16 + 0.54 * t) + vec2(0.0, -0.42*t + 0.37*t*t);
			vec2 d = point - centre;
			float radius = mix(0.045,0.012,t);
			float a = dot(d,d) / (radius*radius);
			light += (exp(-a) + 0.13*exp(-0.10*a)) * smoothstep(0.0,0.13,t)
					* (1.0 - smoothstep(0.30,1.0,t));
		}
		ALBEDO = gold * 3.0 + vec3(0.9,0.93,0.8) * light;
		ALPHA = min(light, 1.0);
	}
}
