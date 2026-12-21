float hash(vec2 p) {
	vec3 q = fract(p.xyx * vec3(.1031,.1030,.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f*f*(3.-2.*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),
			mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);
}

float clouds(vec2 p) {
	float v = 0.;
	float a = .54;
	for (int i=0; i<6; i++) {
		v += a * noise(p);
		p = mat2(vec2(1.61,1.24),vec2(-1.24,1.61))*p + vec2(14.7,2.3);
		a *= .48;
	}
	return v;
}

vec2 curl(vec2 p, vec2 origin, float size, float turn) {
	vec2 d = p-origin;
	float angle = turn * exp(-dot(d,d)/(size*size));
	float c = cos(angle);
	float s = sin(angle);
	return origin + mat2(vec2(c,s), vec2(-s,c))*d;
}
