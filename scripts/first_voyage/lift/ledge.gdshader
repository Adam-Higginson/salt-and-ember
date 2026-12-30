shader_type spatial;
render_mode cull_disabled;
varying vec3 p;
uniform float clock;
uniform sampler2D foam : repeat_enable, filter_linear_mipmap;
float hash(vec3 q){
 q=fract(q*vec3(.1031,.11369,.13787));q+=dot(q,q.yzx+19.19);
 return fract((q.x+q.y)*q.z);
}
float n(vec3 q){
 vec3 k=floor(q), f=fract(q);f=f*f*(3.-2.*f);
 vec3 x=vec3(1,0,0),y=x.yxz,z=x.zyx;
 return mix(mix(mix(hash(k),hash(k+x),f.x),mix(hash(k+y),hash(k+y+x),f.x),f.y),mix(mix(hash(k+z),hash(k+x+z),f.x),mix(hash(k+y+z),hash(k+y+x+z),f.x),f.y),f.z);
}

void vertex(){p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
 vec3 up=(INV_VIEW_MATRIX*vec4(NORMAL,0.)).xyz;
 float shade=n(p*6.+.3*n(p*9.));
 float fleck=n(p*30.);
 float grain=floor(7.*n(p*vec3(76,126,76)))/7.;
 float stria=sin((p.y-.25*p.x+.024*shade+.008*fleck)*90.);
 float ledge=smoothstep(.4,.57,shade*.55+.28*fleck+.15*grain+.09*stria);
 vec3 col=mix(vec3(.075,.055,.064),vec3(.29,.23,.18),ledge*.7+shade*.3);
 col*=.68+.56*grain;
 col+=vec3(.092,.068,.043)*smoothstep(.36,.8,up.y)*shade;
 float moss=smoothstep(.54,.68,shade*.7+.3*fleck+.3*grain-p.y*.51);
 col=mix(col,vec3(.175,.191,.035)*(.26+grain),moss*.87);
 col+=vec3(.15,.13,.085)*smoothstep(.68,.88,grain+fleck*.2);
 float caustic=texture(foam,p.xy*.86+vec2(.08*clock,p.z*.46)+.017*sin(p.z*15.+clock)).r;
 EMISSION=vec3(.14,.32,.23)*caustic*caustic*(1.-smoothstep(-.1,.16,p.y));
 ALBEDO=col;
 ROUGHNESS=mix(.29,.81,smoothstep(-.06,.17,p.y));
}
