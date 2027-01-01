shader_type spatial;
render_mode cull_disabled, specular_disabled;
varying vec3 p;
float h(vec3 v) {
	v = fract(v*vec3(.1031,.11369,.13787));
	v += dot(v, v.yzx+19.19);
	return fract((v.x+v.y)*v.z);
}
float n(vec3 p0) {
	vec3 i=floor(p0), f=fract(p0);
	f=f*f*(3.-2.*f);
	vec3 a=vec3(1,0,0), b=a.yxz, c=a.zyx;
	return mix(mix(mix(h(i),h(i+a),f.x),mix(h(i+b),h(i+a+b),f.x),f.y),
		mix(mix(h(i+c),h(i+a+c),f.x),mix(h(i+c+b),h(i+a+b+c),f.x),f.y),f.z);
}
void vertex() {p=VERTEX;}
void fragment(){
	vec3 q=p*vec3(1.6,6.2,1.6);
	q.y+=1.7*n(p*1.3);
	float vein=n(q)+.45*n(q*3.2)+.23*n(q*9.);
	float shift=floor(vein*8.)*.125;
	vec3 paint=mix(vec3(.043,.04,.065),vec3(.33,.25,.21),shift*.82);
	ALBEDO=paint;
	ROUGHNESS=.91;
	EMISSION=paint*vec3(.14,.13,.23);
}
