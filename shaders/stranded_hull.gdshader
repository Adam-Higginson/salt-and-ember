shader_type spatial;
render_mode cull_disabled;
uniform sampler2D timber : source_color, filter_linear_mipmap_anisotropic;
uniform vec4 stain : source_color;
uniform mat4 to_boat;
uniform bool split = true;
uniform bool leak = true;
uniform bool broken_fork = true;
uniform float seep = 0.0;
varying vec3 p;
void vertex() {
	p = (to_boat * vec4(VERTEX,1.0)).xyz;
}
void fragment() {
	vec3 col = texture(timber,UV).rgb * stain.rgb;
	// Break the existing rowlock at its stem. The other half and its
	// mounting block remain part of the hull in both states.
	if (p.x > .53 && p.x < .62 && p.y > .166 && abs(p.z + .041) < .10) {
		if (broken_fork && p.z > -.024 && p.y > .216 + .12*(p.x-.57)) {discard;}
		col = mix(col, vec3(.53,.26,.064),.64);
	}
	if (p.x > 0.38) {
		float tooth = fract(sin(floor(p.y*73.0)*9.73)*1345.7);
		float extent = 0.39 - abs(p.y-0.076)*3.35 + 0.133*(tooth-0.5);
		float cut = abs(p.z+0.61+(p.y-0.076)*1.27) - extent;
		if (split && abs(p.y-0.076)<0.095) {
			if (cut < 0.0) {discard;}
			col = mix(vec3(0.84,0.39,0.13),col,smoothstep(0.0,0.048,cut));
		}
		float seam = abs(p.y+0.026-0.018*p.z-0.005*sin(24.0*p.z));
		if (leak && p.z > 0.19 && p.z < 1.10) {
			float taper = smoothstep(0.0,0.35,min(p.z-0.19,1.1-p.z));
			col *= mix(0.17,1.0,smoothstep(0.002,0.011,seam+0.012*(1.0-taper)));
		}
	}
	// The old opaque bailing pool hid the bottom boards entirely. Carry
	// the turquoise paint onto the dry floor, preserving the timber grain.
	vec3 face = normalize(cross(dFdx(p), dFdy(p)));
	if (p.y > -0.24 && p.y < -0.18 && abs(p.x) < 0.533 && abs(face.y) > 0.83) {
		float pigment = col.r;
		col = vec3(0.085, 0.68, 0.64) * pigment + col * 0.09;
	}
	float wet = 0.0;
	float gleam = 0.0;
	if (leak && seep > 0.0 && p.z > 0.22 && p.z < 0.97 && p.y < 0.025 && p.y > -0.212) {
		// Tracks follow the grain of the starboard seam before spilling
		// down the inside face. Leave the red outer planking dry.
		float gap = p.y + 0.026 - 0.018*p.z - 0.005*sin(24.0*p.z);
		float dz = p.z - 0.63;
		float flow = smoothstep(0.0, 1.15, seep);
		float run = clamp(-gap / 0.177, 0.0, 1.0);
		float reach = smoothstep(0.0, 0.095, seep - 0.18 - 0.65*sqrt(run)
				- smoothstep(0.017,0.04,-dz)*0.43);
		float wave = sin(run*12.0 - TIME*8.6 + 0.7*sin(run*6.8));
		float zig = run * (0.014 + 0.007*sin(run*6.2) + 0.0013*wave);
		float channel = dz + zig;
		float strand = abs(channel) / 0.013;
		strand = min(strand, abs(channel + 0.052 + 0.015*run) / 0.005 + 1.0-flow);
		strand = min(strand, abs(channel - 0.019 + 0.014*run) / 0.005 + 0.27);
		float side = smoothstep(0.545 - 0.04*run, 0.558 - 0.04*run, p.x)
				* (1.0 - smoothstep(0.573, 0.587, p.x));
		float head = 0.8*(1.0-smoothstep(0.0,0.09,abs(seep - 0.18 - 0.65*sqrt(run))));
		float rim = strand - 0.16*wave - head + 0.19*run;
		float trickle = reach * side * (1.0-smoothstep(0.0,0.005,gap))
				* (1.0-smoothstep(0.80,1.10,rim));
		float bead = smoothstep(0.0,0.10,seep) * side * (1.0-smoothstep(0.002,0.005,abs(gap + 0.002)))
				* (1.0-smoothstep(0.0,0.024,abs(dz) - 0.084*flow));
		float basin = smoothstep(0.79, 3.15, seep);
		vec2 from_drip = p.xz - vec2(0.521,0.609);
		float ring = length(from_drip);
		float ripple = sin(ring*137.0 - TIME*10.0 + 0.6*sin(dz*63.0));
		float edge = length(from_drip * vec2(1.0,1.92)) - 0.50*basin
				+ 0.008*sin(dz*117.0) + 0.013*sin(p.x*47.0 + TIME) + 0.003*ripple;
		float pool = (1.0-smoothstep(-0.007,0.002,edge)) * smoothstep(0.0,0.025,basin)
				* (1.0-smoothstep(-0.19,-0.177,p.y)) * (1.0-smoothstep(0.53,0.54,p.x));
		float curl = sin(p.z*90.0 + 2.7*sin(p.x*44.0 + TIME*2.1) + 0.73*ripple);
		float sun = sin(p.x*68.0 + 2.2*sin(p.z*51.0 - TIME*1.9) + curl);
		float glints = smoothstep(0.35,0.97,sun*curl);
		wet = max(pool,max(bead,trickle));
		gleam = trickle * ((0.46 + 0.38*wave)*smoothstep(0.45,0.8,rim) + 0.35*glints + head);
		gleam = max(gleam, bead*smoothstep(-0.001,0.003,gap)*(0.4 + 0.6*sun));
		gleam = max(gleam, pool * max(smoothstep(-0.009,-0.001,edge),
				smoothstep(0.82,1.0,ripple) * (1.0 - smoothstep(0.025,0.21,ring)))
				* (0.3+0.7*glints));
		col = mix(col, col*0.55 + vec3(0.01,0.14,0.23)*(0.8+0.35*sun), wet);
		gleam += pool * glints*0.21;
	}
	ALBEDO = col;
	EMISSION = vec3(0.02,0.13,0.16) * wet + vec3(0.93,1.0,0.95) * gleam;
	ROUGHNESS = mix(0.74, 0.12, wet);
}
