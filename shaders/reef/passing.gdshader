shader_type spatial;
render_mode unshaded;
uniform sampler2D skin : source_color, filter_linear_mipmap;
void vertex(){
	float tail=smoothstep(-.21,.52,-VERTEX.z);
	float beat=TIME*2.03+VERTEX.z*5.;
	VERTEX.x+=sin(beat)*tail*tail*.101;
	VERTEX.z+=tail*.014*cos(beat*2.);
	VERTEX.y+=sin(beat*.5)*.006+smoothstep(.12,.3,abs(VERTEX.x))*.018*sin(beat);
}
void fragment(){
	ALBEDO=vec3(.002,.005,.012)+texture(skin,UV).rgb*vec3(.08,.125,.18);
}
