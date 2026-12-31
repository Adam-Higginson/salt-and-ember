shader_type canvas_item;
render_mode unshaded;

// The last page is still drawn by Legend, including the twelve-frame flame.
uniform sampler2D paper : filter_linear, repeat_disable;
uniform float closing;
uniform float change;
uniform float flare;

void fragment() {
	vec2 size = 1.0 / SCREEN_PIXEL_SIZE;
	float unit = min(size.x, size.y);
	vec2 p = (SCREEN_UV - 0.5) * size / unit;
	vec2 page_uv = p / vec2(1.777778, 1.0) + 0.5;
	float radius = mix(1.05, 0.484, closing);
	float r = length(p);
	float feather = mix(0.004, 0.014, closing);
	float inside = 1.0 - smoothstep(radius - feather, radius + feather, r);
	float page = step(max(abs(page_uv.x - 0.5), abs(page_uv.y - 0.5)), 0.5);
	page_uv.y = abs(page_uv.y - 0.055 * closing);
	vec3 ink = texture(paper, page_uv).rgb * page;
	ink *= 1.0 - closing * 0.34 * smoothstep(0.32, 0.49, r);
	vec3 brass = vec3(0.66, 0.36, 0.14) * exp(-abs(r - radius) * 390.0);
	vec3 colour = ink * inside + brass * closing;
	// The live fire breaks through first, then the sky and the waterline.
	float d = length(p - vec2(0.0, -0.235));
	float front = mix(-0.23, 0.97, change);
	float reveal = 1.0 - smoothstep(front - 0.21, front + 0.21, d);
	float bloom = 0.77 * exp(-d * 5.2) + 0.17 * exp(-d * 1.7);
	float edge = (d - front) * 6.0;
	float light = flare * (bloom + 0.16 * exp(-edge * edge));
	float opacity = (1.0 - reveal) * mix(1.0, inside, smoothstep(0.81, 1.0, closing));
	float alpha = opacity + light * (1.0 - opacity);
	vec3 lit = mix(colour * opacity, vec3(1.0, 0.86, 0.58), light);
	COLOR = vec4(lit / max(alpha, 0.0001), alpha);
}
