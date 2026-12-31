shader_type spatial;
render_mode cull_disabled,diffuse_burley,specular_schlick_ggx;
#include "res://shaders/habitat.gdshaderinc"
// Grass that somebody has pushed over: pale undersides, folded the way they went.
// It rises again over its last third and is gone when its time is up.
uniform float now=0.;
varying float shade;
varying float dry;
varying float up;
void vertex(){
 // Laid at, lasts, height, seed.
 float age=clamp((now-INSTANCE_CUSTOM.x)/max(.1,INSTANCE_CUSTOM.y),0.,1.);
 float hold=1.-smoothstep(.62,1.,age);
 float in_quickly=smoothstep(0.,.006,age);
 VERTEX.y*=INSTANCE_CUSTOM.z;
 VERTEX*=hold*in_quickly;
 vec3 w=MODEL_MATRIX[3].xyz;
 // The same distance on every preset, and past the reach of a naked eye.
 if(age>=1.||distance(w,CAMERA_POSITION_WORLD)>170.)VERTEX=vec3(0.);
 shade=canopy_at(w.xz);
 dry=clamp(dry_patch(w.xz,shade)+.3*(COLOR.g-.5),0.,1.);
 up=COLOR.r;
 NORMAL=normalize(vec3(NORMAL.x*.5,1.,NORMAL.z*.5));
}
void fragment(){
 if(!FRONT_FACING)NORMAL=-NORMAL;
 vec3 base=mix(vec3(.13,.15,.055),vec3(.34,.35,.19),up);
 base=mix(base,vec3(.40,.34,.19),dry*.6*up);
 ALBEDO=base*(1.-.3*shade);
 ROUGHNESS=.62;SPECULAR=.12;
 BACKLIGHT=ALBEDO*.4;
}
