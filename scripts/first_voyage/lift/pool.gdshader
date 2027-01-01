shader_type spatial;
render_mode cull_disabled, blend_mix, depth_prepass_alpha;
uniform sampler2D rays: repeat_enable,filter_linear_mipmap;
uniform float clock;
varying vec3 p;
void vertex(){
 p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 VERTEX.y+=.006*sin(p.x*14.+p.z*6.+clock*2.)+.003*sin(p.z*26.-clock*3.);
}
void fragment(){
 vec2 a=p.xz*.51;
 vec2 drift=vec2(sin(a.y*12.+clock*1.2),cos(a.x*9.-clock))*.018;
 float beam=texture(rays,a+drift+clock*.026).r;
 float wave=texture(rays,a*.73-drift-clock*.018).r;
 vec2 rip=vec2(beam-.3,wave-.3);
 NORMAL=normalize(NORMAL+vec3(rip*.42,0.));
 float edge=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
 float glint=smoothstep(.65,.94,beam*wave+.45*beam);
 float deep=smoothstep(1.,10.,length(p.xz));
 ALBEDO=mix(vec3(.009,.207,.182),vec3(.007,.112,.223),deep);
 EMISSION=vec3(.97,.91,.67)*glint*1.4+vec3(.042,.116,.13)*wave;
 ROUGHNESS=.21;
 SPECULAR=.34;
 ALPHA=mix(.49,.95,clamp(edge+deep+glint,0.,1.));
}
