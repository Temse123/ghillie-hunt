shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://shaders/snow.gdshaderinc"
// Shared by the skin (shell 0) and the fur shells stacked above it.
uniform sampler2D fur:source_color,filter_linear_mipmap_anisotropic;
uniform sampler2D grain:hint_normal,filter_linear_mipmap_anisotropic;
uniform sampler2D sheen:filter_linear_mipmap;
uniform float hue=1.;
uniform float wetness=0.;
uniform float shell=0.;
uniform float pile=.0075;
varying vec3 rest;
varying float belly;
float cell(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float cloud(vec2 p){
 vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);
 return mix(mix(cell(i),cell(i+vec2(1,0)),f.x),mix(cell(i+vec2(0,1)),cell(i+vec2(1,1)),f.x),f.y);
}
void vertex(){
 rest=VERTEX;
 belly=smoothstep(.15,.85,-NORMAL.y);
 // Hair leans back and down as it lengthens. Wet hair lies flat.
 VERTEX+=(NORMAL*(1.-.45*wetness)+vec3(0.,-.40,-.55)*shell)*pile*shell;
}
void fragment(){
 vec3 coat=texture(fur,UV).rgb;
 float l=dot(coat,vec3(.3,.59,.11));
 float red=smoothstep(.03,.16,coat.r-coat.b);
 float patchy=cloud(UV*31.)*.55+cloud(UV*83.)*.45;
 // Winter roe: grey-brown body with russet guard hairs, not flat orange.
 vec3 brown=mix(vec3(.215,.140,.082),vec3(.46,.305,.175),clamp(l*2.6+patchy*.5-.25,0.,1.));
 brown=mix(brown,brown*vec3(1.22,.94,.72),.6*cloud(UV*13.+4.)*hue);
 coat=mix(coat*vec3(.92,.93,.90),brown,red*.86);
 coat=mix(coat,vec3(.52,.42,.30)*(.8+.3*patchy),belly*.55);
 vec2 strand=UV*vec2(620.,560.);
 float hair=cell(floor(strand));
 float dist=length(fract(strand)-.5);
 hair=mix(hair,.5,smoothstep(.5,1.6,max(length(dFdx(strand)),length(dFdy(strand)))));
 if(shell>.001){
  float face=smoothstep(.0,.10,l);
  float length_here=(.35+.65*cloud(UV*47.))*(.55+.45*hair)*mix(.35,1.,face)*mix(.12,1.,red);
  // Strands finer than a pixel only shimmer, so leave the solid skin there.
  float fine=max(length(dFdx(strand)),length(dFdy(strand)));
  ALPHA=step(shell,length_here)*step(dist,mix(.56*(1.-shell*.66),.8,smoothstep(.45,1.1,fine)))*step(fine,2.4);
  ALPHA_SCISSOR_THRESHOLD=.5;
 }
 vec2 tuft=texture(grain,UV).rg*2.-1.;
 float v=texture(sheen,UV).g;
 float bare=smoothstep(.9,2.4,max(length(dFdx(strand)),length(dFdy(strand))));
 float depth=mix(mix(.62,.98,bare),1.18,shell);
 ALBEDO=mix(coat,vec3(dot(coat,vec3(.3,.59,.11)))*vec3(1.06,1.,.94),.52*snow)*(.80+.42*hair)*depth*(1.-wetness*.34);
 NORMAL_MAP=vec3(tuft*.5+.5,1.);
 NORMAL_MAP_DEPTH=.9;
 ROUGHNESS=clamp(.86*v+.12-wetness*.30,.30,.94);
 ANISOTROPY=.55;
 ANISOTROPY_FLOW=normalize(vec2(.88,.32)+tuft*.34);
 SPECULAR=.22;
 AO=mix(mix(.55,1.,bare),1.,shell);
 AO_LIGHT_AFFECT=.3;
 BACKLIGHT=coat*.35*shell;
 RIM=.16*shell;RIM_TINT=.9;
}
