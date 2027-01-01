shader_type spatial;
render_mode cull_disabled,diffuse_burley,specular_schlick_ggx;
#include "res://shaders/breeze.gdshaderinc"
#include "res://shaders/habit.gdshaderinc"
#include "res://shaders/relief.gdshaderinc"
#include "res://shaders/snow.gdshaderinc"
uniform sampler2D sheet:source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D sheet_n:hint_normal,filter_linear_mipmap_anisotropic,repeat_disable;
uniform float motion=1.;
uniform float quality=1.;
uniform float rain=0.;
uniform vec3 walker=vec3(0.,-100.,0.);
// Tint and hue, then needle leaf or broad leaf and how much relief to draw.
varying vec4 coat;
varying vec2 site;
void vertex(){
 float detail=quality*(1.-smoothstep(12.,29.,-MODELVIEW_MATRIX[3].z/max(.1,PROJECTION_MATRIX[1][1])));
 float needle=step(.5,COLOR.b);
 vec2 root=MODEL_MATRIX[3].xz;
 vec3 h=chance(root+.37);
 float free=COLOR.a;
 // Trunk and bough sway match bark.gdshader, so twigs stay on their branches.
 vec3 move=sway(VERTEX,root);
 VERTEX=habit(VERTEX,root);
 vec3 w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 // Leaves shiver on top of that, more of them as the gust goes through.
 float strong=length(gale.xy)*(.45+.75*swell(root));
 float shiver=sin(7.*flutter+dot(w,vec3(1.3,2.7,.26)))+.5*sin((needle>.5?11.:16.)*flutter+dot(w,vec3(6.1,3.7,7.3)));
 move+=free*(vec3(gale.x,0.,gale.y)*.10*swell(root)+vec3(.030,.055,-.042)*shiver*strong*mix(1.3,.8,needle));
 VERTEX+=transpose(mat3(MODEL_MATRIX))*move*motion;
 vec3 diff=w-walker;
 float bend=(1.-smoothstep(.25,1.33,length(diff)))*free;
 VERTEX+=transpose(mat3(MODEL_MATRIX))*vec3(diff.x,-.22,diff.z)*bend*.59;
 // Hue and depth drift per tree, then per twig. A few twigs have died back.
 float hue=clamp(COLOR.r+(h.x-.5)*.62,0.,1.);
 float twig=fract(COLOR.r*173.3+h.y*9.1);
 vec3 broad=mix(vec3(.84,.92,.68),vec3(1.14,1.01,.60),hue);
 vec3 needles=mix(vec3(.84,.96,.92),vec3(1.14,1.05,.80),hue);
 vec3 tone=mix(broad,needles,needle)*(.86+.28*h.z)*(.90+.2*twig);
 float dead=smoothstep(.945,.96,fract(COLOR.r*97.7+h.z*5.3));
 tone=mix(tone,mix(vec3(1.42,.98,.66),vec3(1.7,1.02,.70),needle),dead*.8);
 coat=vec4(tone,hue);
 site=vec2(needle,detail);
}
void fragment(){
 vec3 tone=coat.rgb;
 float hue=coat.a,needle=site.x,detail=site.y;
 vec4 leaf=texture(sheet,UV,-.4);
 ALPHA=leaf.a;
 ALPHA_SCISSOR_THRESHOLD=mix(.46,.40,step(.5,needle));
 float open=COLOR.g;
 // Older leaves deep in the crown are duller than those in the light.
 vec3 col=leaf.rgb*tone*mix(.96,1.28,needle)*(1.-rain*.24);
 col=mix(vec3(dot(col,vec3(.30,.59,.11))),col,mix(.80,.95,open));
 ALBEDO=col*mix(.38,1.,open);
 if(detail>0.){
  vec2 bump=texture(sheet_n,UV).rg*2.-1.;
  NORMAL=relief(NORMAL,VERTEX,UV,bump*.62*detail);
 }
 if(snow>0.){
  // Broad leaves hang on, dry and brown, so trees and bushes hide as much as in
  // summer. Snow rests on the outer, upper sides.
  float l=dot(col,vec3(.30,.59,.11));
  vec3 cold=mix(l*mix(vec3(1.62,.98,.50),vec3(1.26,1.02,.72),hue),mix(col,vec3(l),.38)*vec3(.80,.86,.84),needle)*mix(.40,1.,open);
  float up=abs((INV_VIEW_MATRIX*vec4(NORMAL,0.)).y);
  float load=smoothstep(.42,.92,open)*smoothstep(.12,.72,up+.5*(leaf.g-.25))*mix(.40,.70,needle);
  ALBEDO=mix(ALBEDO,mix(cold,snow_tone(.5),load),snow);
 }
 AO=mix(.30,1.,open);
 AO_LIGHT_AFFECT=.4;
 // Leaf surfaces differ, so no crown shines as one sheet.
 ROUGHNESS=mix(.62,.72,needle)+.16*(.4-leaf.g)-rain*.24;
 // Edge-on reflection grows with the square of this value, so a large wet value
 // would paint whole trees with grey sky.
 SPECULAR=.085+rain*.05;
 // Thin leaves glow when the sun is behind them.
 BACKLIGHT=col*mix(vec3(.88,.98,.42),vec3(.40,.47,.28),needle)*mix(.45,1.,open)*(1.-.62*snow);
}
