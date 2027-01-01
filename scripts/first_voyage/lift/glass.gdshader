shader_type spatial;
render_mode cull_back;
void fragment() {
	float edge=pow(1.-abs(dot(NORMAL,VIEW)),2.);
	float sky=(INV_VIEW_MATRIX*vec4(NORMAL,0.)).y;
	float stripe=pow(max(0.,dot(NORMAL,normalize(vec3(.5,.1,.85)))),55.);
	ALBEDO=mix(vec3(.016,.085,.108),vec3(.36,.62,.71),smoothstep(.15,.9,sky));
	EMISSION=vec3(.88,.72,.45)*(.4*edge+.72*stripe);
	ALPHA=.22+.58*edge+.19*stripe;
	ROUGHNESS=.15;
	SPECULAR=.78;
}
