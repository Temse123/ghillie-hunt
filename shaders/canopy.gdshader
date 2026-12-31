shader_type spatial;
render_mode cull_disabled,diffuse_burley,specular_schlick_ggx;
#include "res://shaders/relief.gdshaderinc"
#include "res://shaders/snow.gdshaderinc"
uniform sampler2D sheet:source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D sheet_n:hint_normal,filter_linear_mipmap_anisotropic,repeat_disable;
uniform float motion=1.;
uniform float quality=1.;
uniform float rain=0.;
uniform vec3 walker=vec3(0.,-100.,0.);
varying float tree;
varying float needle;
varying flat float detail;
void vertex(){
 detail=quality*(1.-smoothstep(12.,29.,-MODELVIEW_MATRIX[3].z/max(.1,PROJECTION_MATRIX[1][1])));
 needle=step(.5,COLOR.b);
 vec3 w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 // Trunk sway matches bark.gdshader so twigs stay on their branches.
 float gust=sin(TIME*1.28+dot(w.xz,vec2(.23,.25)));
 float wind=clamp(VERTEX.y*.105,0.,1.);
 VERTEX.x+=wind*wind*motion*.085*gust;
 float free=COLOR.a;
 float swell=.55+.45*sin(TIME*.41+dot(w.xz,vec2(.05,.04)));
 float flutter=sin(dot(w,vec3(1.3,2.7,.26))+TIME*2.22)+.42*sin(dot(w,vec3(6.1,3.7,7.3))+TIME*(5.1-1.8*needle));
 VERTEX.xz+=motion*swell*free*vec2(.085*gust,.05*flutter);
 VERTEX.y+=motion*swell*free*.05*flutter;
 vec3 diff=w-walker;
 float bend=(1.-smoothstep(.25,1.33,length(diff)))*free;
 VERTEX+=transpose(mat3(MODEL_MATRIX))*vec3(diff.x,-.22,diff.z)*bend*.59;
 tree=fract(sin(dot(MODEL_MATRIX[3].xz,vec2(12.98,78.23)))*4375.85);
}
void fragment(){
 vec4 leaf=texture(sheet,UV,-.4);
 ALPHA=leaf.a;
 ALPHA_SCISSOR_THRESHOLD=mix(.46,.40,step(.5,needle));
 // Hue drifts per twig and per tree, from cool shade leaves to sun-yellowed ones.
 float hue=clamp(COLOR.r+(tree-.5)*.42,0.,1.);
 vec3 dye=mix(mix(vec3(.84,.92,.66),vec3(1.26,1.08,.56),hue),mix(vec3(.90,.95,.84),vec3(1.22,1.10,.76),hue),needle);
 float open=COLOR.g;
 vec3 col=leaf.rgb*dye*mix(.92,1.30,needle)*(1.-rain*.24);
 ALBEDO=col*mix(.40,1.,open);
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
 ROUGHNESS=mix(.56,.68,needle)-rain*.24;
 // Edge-on reflection grows with the square of this value, so a large wet value
 // would paint whole trees with grey sky.
 SPECULAR=.10+rain*.05;
 // Thin blades glow yellow-green when the sun is behind them.
 BACKLIGHT=col*mix(vec3(1.05,1.20,.38),vec3(.42,.50,.24),needle)*mix(.55,1.,open)*(1.-.62*snow);
}
