shader_type spatial;
render_mode cull_disabled,diffuse_burley,specular_schlick_ggx;
#include "res://shaders/breeze.gdshaderinc"
#include "res://shaders/habit.gdshaderinc"
#include "res://shaders/relief.gdshaderinc"
#include "res://shaders/snow.gdshaderinc"
uniform sampler2D base_d:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D base_n:hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D base_arm:filter_linear_mipmap,repeat_enable;
uniform bool boulder=false;
uniform float rain=0.;
uniform float motion=1.;
varying vec3 pos;
varying vec3 tint;
varying flat float age;
void vertex(){
 pos=VERTEX;
 vec2 root=MODEL_MATRIX[3].xz;
 vec3 h=chance(root+.71);
 // Some trunks are pale and dry, others dark and long overgrown.
 tint=mix(vec3(.86,.88,.90),vec3(1.12,1.05,.96),h.x)*(.90+.18*h.y);
 age=h.z;
 if(!boulder){
  vec3 move=sway(VERTEX,root);
  VERTEX=habit(VERTEX,root)+transpose(mat3(MODEL_MATRIX))*move*motion;
 }
}
void fragment(){
 vec3 c=texture(base_d,UV).rgb;
 vec2 arm=texture(base_arm,UV).rg;
 vec2 bump=texture(base_n,UV).rg*2.-1.;
 vec3 up=mat3(VIEW_MATRIX)*vec3(0.,1.,0.);
 vec3 flank=mat3(VIEW_MATRIX)*vec3(-.45,.1,-.89);
 float skyward=dot(NORMAL,up);
 vec3 smooth_n=NORMAL;
 NORMAL=relief(NORMAL,VERTEX,UV,bump*1.25);
 // Moss climbs from the damp flare, favours the shaded flank and settles on
 // upward faces. Pale lichen freckles the drier wood above it.
 float cells=texture(base_arm,UV*.23+.37).g+.6*texture(base_d,UV*.41).g;
 float damp=1.-smoothstep(.15,2.6,pos.y+cells*1.1);
 float moss=clamp(damp*.85+.55*max(0.,dot(smooth_n,flank))*(1.-smoothstep(1.5,5.,pos.y))+(boulder?.44:.5)*smoothstep(.25,.95,skyward),0.,1.);
 moss*=smoothstep(.44,.72,cells*.62+arm.r*.34+(boulder?0.:.16*(age-.45)));
 float lichen=smoothstep(.70,.80,texture(base_d,UV*.67+.19).r+cells*.33+(boulder?0.:.12*(.5-age)))*(1.-moss)*smoothstep(.5,2.5,pos.y);
 vec3 rind=c*COLOR.rgb*tint*(boulder?1.18:1.02);
 rind=mix(rind,vec3(dot(rind,vec3(.3,.59,.11))),boulder?.1:.16)*(boulder?vec3(1.13,1.,.80):vec3(1.10,.98,.84));
 rind=mix(rind,vec3(.27,.29,.23)*(.6+c.g),lichen*.42);
 vec3 felt=vec3(.052,.074,.020)*(.55+cells*.95)*(.7+arm.r*.6);
 ALBEDO=mix(rind,felt,moss*.86)*(1.-.32*rain);
 NORMAL=normalize(mix(NORMAL,smooth_n,moss*.35));
 if(snow>0.){
  // On top of rocks, logs and boughs, and blown against one side of the trunks.
  float top=smoothstep(.34,.66,skyward+.30*(cells-.85));
  float blown=.62*smoothstep(.52,.90,dot(smooth_n,mat3(VIEW_MATRIX)*vec3(-.72,.1,-.68))+.42*(cells-.85));
  float lie=max(top,boulder?0.:blown)*snow;
  ALBEDO=mix(ALBEDO,vec3(dot(ALBEDO,vec3(.3,.59,.11)))*vec3(1.05,1.,.92),(boulder?.78:.45)*snow);
  ALBEDO=mix(ALBEDO,snow_tone(cells*.55),lie);
  NORMAL=normalize(mix(NORMAL,smooth_n,lie*.7));
 }
 AO=arm.r*(.7+.30*smoothstep(-.1,.57,pos.y));
 AO_LIGHT_AFFECT=.55;
 ROUGHNESS=clamp(arm.g*(1.-rain*.42),.22,1.);
 SPECULAR=.12+.08*rain;
}
