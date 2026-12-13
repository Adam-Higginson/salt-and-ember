shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;

uniform sampler2D timber : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D cedar : source_color, repeat_disable, filter_linear_mipmap;
uniform sampler2D stone : source_color, repeat_enable, filter_linear_mipmap;
varying vec3 world_point;

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// Broad grain and short, tapered streaks run with the cut of each board.
float fibre(vec2 uv) {
	vec2 cell = floor(uv);
	vec2 k = fract(uv);
	k = k*k*(3.0-2.0*k);
	vec4 offsets = vec4(0.0, 1.0, 59.0, 60.0);
	vec4 values = fract(sin(dot(cell, vec2(1.0, 59.0)) + offsets) * 1417.75);
	return mix(mix(values.x, values.y, k.x), mix(values.z, values.w, k.x), k.y);
}

void fragment() {
	// Each board carries a lengthwise UV. Other fittings sit in separate
	// bands so the roof, rope and iron keep their own painted colours.
	vec3 paint = COLOR.rgb;
	vec3 normal = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float top = smoothstep(0.58, 0.96, normal.y);
	if (UV.x < -0.9) {
		// The gate's cut faces occupy individual strips of the painted cedar.
		vec2 strip = vec2(-UV.x - 1.0, 1.0 - UV.y);
		vec3 grain = texture(cedar, strip).rgb;
		float value = dot(grain, vec3(0.34, 0.54, 0.12));
		vec3 silver = vec3(0.93, 0.99, 1.06) * value;
		paint *= mix(grain, silver, 0.49) * 0.84 + vec3(0.028, 0.023, 0.02);
	} else if (UV.x < 24.0) {
		vec2 board = vec2(UV.x, 1.0 - UV.y);
		float curl = sin(board.x*4.8 + board.y*5.0) + 0.35*sin(board.x*13.0 + board.y*8.0);
		board.y += curl*0.004;
		vec3 wood = texture(timber, board*vec2(0.54, 0.72)).rgb;
		float growth = texture(stone, board*vec2(0.38, 4.4)).r;
		float worn = smoothstep(0.09, 0.31, growth);
		paint *= clamp(wood / vec3(0.19, 0.111, 0.060), vec3(0.78), vec3(1.24));
		float streak = fibre(board * vec2(2.6, 58.0));
		float streaks = fibre(board * vec2(1.4, 17.0));
		float fine = 1.0 - smoothstep(0.006, 0.034, fwidth(board.y));
		float grain = mix(streaks, streak, 0.65*fine);
		paint *= mix(0.72, 1.14, worn);
		paint *= mix(0.55, 1.30, smoothstep(0.13, 0.85, grain));
		paint *= 1.0 - 0.39*fine*smoothstep(0.72, 0.87, streak);
		paint = mix(paint, vec3(0.53, 0.36, 0.22), top*(0.047 + 0.12*worn));
		float splash = 1.0 - smoothstep(0.48, 1.67, world_point.y + growth*0.8);
		paint = mix(paint, vec3(0.078, 0.096, 0.037), splash*0.88);
	} else if (UV.x < 64.0) {
		vec2 p = world_point.xz + world_point.y*vec2(0.68, 0.48);
		vec3 rock = texture(stone, p*0.63).rgb;
		paint *= clamp(rock*4.2, vec3(0.49), vec3(1.28));
		paint = mix(paint, vec3(0.16, 0.18, 0.054), top*smoothstep(0.12, 0.28, rock.g));
	}
	ALBEDO = paint;
	ROUGHNESS = 0.87;
	SPECULAR = 0.18;
}
