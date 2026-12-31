shader_type spatial;
render_mode cull_disabled,diffuse_burley;
// Instance data: x spread of the wings, y beat offset, z tint.
varying float hue;
varying vec3 rest;
void vertex(){
 rest=VERTEX;hue=INSTANCE_CUSTOM.z;
 if(COLOR.a<.6){
  float span=abs(VERTEX.x);
  float s=sign(VERTEX.x);
  float open=INSTANCE_CUSTOM.x;
  float beat=sin(TIME*62.+INSTANCE_CUSTOM.y*6.28)*1.05+.15;
  vec3 spread=vec3(s*span*cos(beat),VERTEX.y+span*sin(beat),VERTEX.z);
  vec3 folded=vec3(s*(.0215-span*.09),VERTEX.y-.008-span*.13-VERTEX.z*.5,VERTEX.z*.12+span*.68-.004);
  VERTEX=mix(folded,spread,open);
 }
}
void fragment(){
 // Antialiasing can push a colour below zero at an edge, which pow() cannot take.
 vec3 tone=pow(clamp(COLOR.rgb,vec3(.002),vec3(1.)),vec3(2.2))*.75;
 vec3 warm=mix(vec3(1.),vec3(1.5,.82,.6),step(.66,hue)*step(rest.z,-.01)*step(rest.y,.034));
 vec3 blue=mix(vec3(1.),vec3(.62,.86,1.5),step(hue,.33));
 ALBEDO=tone*warm*blue;
 ROUGHNESS=.72;SPECULAR=.2;
 BACKLIGHT=tone*.2*float(COLOR.a<.6);
}
