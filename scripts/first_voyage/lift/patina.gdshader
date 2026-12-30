shader_type spatial;
uniform vec3 base:source_color;
uniform bool pane=false;
varying vec3 p;
void vertex(){p=VERTEX;}
float hash(vec3 q){
 q=fract(q*vec3(.1031,.11369,.13787));q+=dot(q,q.yzx+19.19);
 return fract((q.x+q.y)*q.z);
}
float n(vec3 q){
 vec3 k=floor(q), f=fract(q);f=f*f*(3.-2.*f);
 vec3 x=vec3(1,0,0),y=x.yxz,z=x.zyx;
 return mix(mix(mix(hash(k),hash(k+x),f.x),mix(hash(k+y),hash(k+y+x),f.x),f.y),mix(mix(hash(k+z),hash(k+x+z),f.x),mix(hash(k+y+z),hash(k+y+x+z),f.x),f.y),f.z);
}
void fragment(){
 float dust=n(p*47.);
 float tarnish=n(p*6.)*.58+dust*.24+n(p*15.)*.18;
 float rim=1.-abs(dot(NORMAL,VIEW));
 float sky=(INV_VIEW_MATRIX*vec4(NORMAL,0.)).y;
 vec3 metal=vec3(.72,.52,.43)*base*(.68+.52*dust);
 metal=mix(metal,vec3(.052,.081,.06),smoothstep(.49,.68,tarnish)*.85);
 metal+=vec3(.48,.34,.14)*smoothstep(.78,.87,dust);
 ALBEDO=metal;
 METALLIC=.62; ROUGHNESS=.29+.23*tarnish;
 EMISSION=base*max(sky,0.)*.14+vec3(.27,.17,.065)*pow(rim,3.);
 if(pane){
  float streak=n(p*vec3(38.,3.,38.));
  ALBEDO=mix(vec3(.009,.018,.022),vec3(.06,.115,.14),streak);
  EMISSION=vec3(.15,.27,.34)*pow(rim,2.)+vec3(.12,.09,.05)*max(streak-.39,0.);
  ROUGHNESS=.19; METALLIC=.56;
 }
}
