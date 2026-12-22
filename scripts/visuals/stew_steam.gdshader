shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float offset;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], vec4(0., 1., 0., 0.),
		INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	float y = 1.0-UV.y;
	float t = TIME*1.4+offset;
	float mist = 0.0;
	for (int i=0; i<5; i++) {
		float seed = float(i)*3.75;
		float wave = y*9.0-t+seed;
		float centre = 0.22+float(i)*0.14 + (0.024+y*0.06)*sin(wave)
			+ 0.023*sin(1.95*wave+seed);
		float width = 0.045 + y*0.065 + 0.014*sin(wave*1.7);
		mist += (1.0-smoothstep(0.0, width, abs(UV.x-centre)))*(0.58+0.4*sin(wave));
	}
	ALBEDO = vec3(1.0, 0.88, 0.66);
	ALPHA = mist*0.24*smoothstep(0.0, 0.19, y)*(1.0-smoothstep(0.15, 1.0, y));
}
