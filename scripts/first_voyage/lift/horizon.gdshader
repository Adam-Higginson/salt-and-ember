shader_type sky;
uniform sampler2D clouds : repeat_enable, filter_linear_mipmap;
void sky(){
 vec3 d=normalize(EYEDIR);
 vec3 air=mix(vec3(.89,.71,.51),vec3(.127,.47,.97),smoothstep(-.05,.21,d.y));
 vec2 u=vec2(atan(d.x,-d.z)*.87,d.y*1.2);
 float w=texture(clouds,u).r+.29*texture(clouds,u*3.).r+.105*texture(clouds,u*11.).r;
 w+=.14*sin(u.x*7.+.6) -1.84*max(d.y-.035,0.);
 float puff=smoothstep(.65,.72,w);
 vec3 cloud=mix(vec3(1.85,1.45,1.03),vec3(.64,.56,.65),smoothstep(.70,.90,w-.79*d.y));
 COLOR=mix(air,cloud,puff);
}