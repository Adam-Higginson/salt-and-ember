shader_type spatial;
render_mode cull_disabled, specular_disabled;

uniform sampler2D light_net : repeat_enable, filter_linear_mipmap;
uniform sampler2D brush : repeat_enable, filter_linear_mipmap;

varying vec3 at;

void vertex(){
	at = VERTEX;
}

// A relief picked out along the illuminated edge, and silt in the cuts.
float carving(vec2 p, bool seal){
	float frame = max(abs(p.x), abs(p.y));
	float line = abs(frame - 0.91);
	if (seal){
		float angle = atan(p.y, p.x + 0.0001);
		float ray = abs(cos(4.0 * angle));
		line = min(line, abs(length(p) - 0.16 - ray * ray * 0.56));
	} else {
		line = min(line, abs(abs(p.y) - 0.67));
		line = min(line, abs(p.y - sin(p.x * 3.6) * 0.37));
		line = min(line, abs(length(abs(p) - vec2(0.47,0.06)) - 0.11));
	}
	return 1.0 - smoothstep(0.035, 0.079 + 0.4 * fwidth(line), line);
}

void fragment(){
	vec2 point = at.xz + at.y * vec2(0.34, 0.47);
	float brushwork = texture(brush, point * 0.24).r;
	float grit = texture(brush, point * 1.9).r;
	vec3 paint;
	float raised = 0.0;
	if (UV2.x < 0.5) {
		float crest = cos(at.z * 25.0 + brushwork * 13.0 + sin(at.x * 3.0));
		paint = mix(vec3(0.009,0.053,0.046), vec3(0.34,0.32,0.21), smoothstep(0.43,0.74,brushwork + 0.15*(grit-0.5)));
		paint *= 0.82 + 0.11 * crest;
		paint *= smoothstep(-7.0,-2.65,at.y);
	} else {
		paint = vec3(0.62,0.50,0.31) * UV2.y;
		if (UV2.x > 1.5){
			vec2 p = UV * 2.0 - 1.0 + (grit - 0.5) * 0.045;
			bool seal = UV2.x > 2.5;
			raised = carving(p, seal);
			paint = mix(vec3(0.066,0.085,0.067), vec3(1.08,0.79,0.29), raised);
			paint *= 1.0 - 0.72 * carving(p + vec2(0.05,0.095), seal) * (1.0 - raised);
		}
		paint = mix(paint, vec3(0.13,0.21,0.06), smoothstep(0.64,0.84,brushwork + 0.19*(grit - 0.5)));
	}
	vec2 uv = point * 0.24;
	float net = texture(light_net, uv + TIME * vec2(0.033,0.012)).r;
	float flicker = texture(light_net, uv.yx * 0.8 - TIME * vec2(0.023,0.019)).r;
	paint *= 0.72 + 0.55 * grit;
	ALBEDO = paint;
	EMISSION = paint * (0.085 + 0.46 * min(net, flicker) + 0.68 * raised);
	ROUGHNESS = 1.0;
}
