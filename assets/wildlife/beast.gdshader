shader_type spatial;
render_mode cull_back,diffuse_burley,specular_schlick_ggx;
// Small game and birds. Vertex colour is the coat. Alpha 1 is fur that turns
// white in snow, .9 fur that does not, .8 feather, .5 bare skin.
#include "res://shaders/snow.gdshaderinc"
uniform float shell=0.;
uniform float pile=.011;
varying vec3 rest;
float cell(vec3 p){return fract(sin(dot(p,vec3(127.1,311.7,74.7)))*43758.5453);}
float cloud(vec3 p){
 vec3 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);
 return mix(mix(mix(cell(i),cell(i+vec3(1,0,0)),f.x),mix(cell(i+vec3(0,1,0)),cell(i+vec3(1,1,0)),f.x),f.y),
  mix(mix(cell(i+vec3(0,0,1)),cell(i+vec3(1,0,1)),f.x),mix(cell(i+vec3(0,1,1)),cell(i+vec3(1,1,1)),f.x),f.y),f.z);
}
void vertex(){
 rest=VERTEX;
 VERTEX+=(NORMAL+vec3(0.,-.3,.7)*shell)*pile*shell*step(.86,COLOR.a);
}
void fragment(){
 bool fur=COLOR.a>.86;
 bool plume=COLOR.a>.7&&!fur;
 vec3 tone=pow(clamp(COLOR.rgb,vec3(.002),vec3(1.)),vec3(2.2))*(fur?.56:.62);
 float soft=cloud(rest*vec3(46.,46.,22.));
 // Ticked hairs: each one is dark at the base with a pale band.
 float hair=cell(floor(rest*vec3(420.,420.,95.)));
 float blur_out=smoothstep(.4,1.4,length(fwidth(rest))*300.);
 hair=mix(hair,.5,blur_out);
 vec3 albedo=tone*(.62+.42*soft+.40*hair);
 if(COLOR.a>.95){albedo=mix(albedo,vec3(.50,.52,.55)*(.62+.30*soft+.30*hair),.84*snow);}
 if(shell>.001){
  if(!fur){discard;}
  ALPHA=step(shell,.25+.75*hair)*step(blur_out,.9);
  ALPHA_SCISSOR_THRESHOLD=.5;
  albedo*=1.+.35*shell;
 }
 ROUGHNESS=.86;SPECULAR=.16;
 if(plume){
  // Overlapping feathers: scalloped rows with dark edges and a soft gloss.
  vec2 row=vec2(atan(rest.y-.2,rest.x)*5.5,rest.z*38.);
  row.x+=.5*mod(floor(row.y),2.);
  vec2 f=fract(row)-.5;
  float edge=smoothstep(.30,.52,length(f*vec2(1.,.9)+vec2(0.,.12)));
  float fine=1.-smoothstep(.25,.8,length(fwidth(row)));
  albedo=tone*mix(.86,1.18-.78*edge,fine)*(.8+.4*soft);
  float sheen=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),2.);
  albedo+=tone*vec3(.5,.35,.6)*sheen*.5;
  ROUGHNESS=.48;SPECULAR=.35;
 }
 if(COLOR.a<.6){albedo=tone;ROUGHNESS=.35;SPECULAR=.4;}
 ALBEDO=albedo;
 RIM=fur?.22:.1;RIM_TINT=.9;
}
