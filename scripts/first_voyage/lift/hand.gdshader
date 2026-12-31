shader_type spatial;
render_mode diffuse_burley;
uniform sampler2D pigment: source_color,filter_linear_mipmap_anisotropic;
uniform vec3 grip;
varying vec3 p;
void vertex(){p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
 vec3 skin=texture(pigment,UV).rgb;
 float close=1.-smoothstep(.14,.24,distance(p,grip));
 float rim=pow(1.-abs(dot(NORMAL,VIEW)),2.);
 vec3 hand=mix(vec3(.23,.065,.034),vec3(.55,.184,.076),smoothstep(-.03,.05,p.y-grip.y));
 // Local occlusion around the brass where the fingers touch the handle.
 vec3 d=mat3(vec3(.83094,0.,.55636),vec3(0.,1.,0.),vec3(-.55636,0.,.83094))*(p-grip);
 float grain=sin(UV.y*3800.+sin(UV.x*702.))*sin(UV.x*2870.+UV.y*1273.);
 hand*=.83+.055*grain+.13*smoothstep(-.002,.024,d.y);
 float wire=length(vec2(d.z,d.y-.16*d.x+3.55*d.x*d.x));
 float contact=smoothstep(.008,.032,wire);
 ALBEDO=mix(skin,hand*(.39+.61*contact),close*.86);
 ROUGHNESS=.58;
 EMISSION=close*(.022+rim*.22)*vec3(.95,.38,.122);
 SPECULAR=.17;
}