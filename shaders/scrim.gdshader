shader_type spatial;
render_mode cull_disabled,diffuse_burley,specular_schlick_ggx;
#include "res://shaders/breeze.gdshaderinc"
uniform sampler2D knots:filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D weave:filter_linear_mipmap,repeat_enable;
uniform float rain=0.;
uniform float motion=1.;
// 1 on the one-colour suits, which take no soil, jute or warm cast.
uniform float clean=0.;
instance uniform vec3 drag=vec3(0.);
varying float root_shadow;
varying float plant;
varying vec3 rest;
void vertex(){
 rest=VERTEX;
 vec3 w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 float freedom=COLOR.a;
 float wind=field_gust(w.xz,TIME);
 float ripple=sin(dot(VERTEX,vec3(15.,8.,21.))+TIME*3.45);
 vec3 breeze=vec3(.011*wind,.003*ripple,.005*ripple)*motion;
 vec3 trail=transpose(mat3(MODEL_MATRIX))*(breeze+drag);
 VERTEX+=freedom*freedom*trail*(1.-rain*.32);
 // Flex is lower at the rifle, but identical dyes share the same shading.
 root_shadow=.48+fract(UV.y*4.)*.60;
 plant=step(.5,UV.y)*(1.-step(.875,UV.y));
}
void fragment(){
 vec4 spray=texture(knots,UV,-1.0);
 ALPHA=spray.a;
 ALPHA_SCISSOR_THRESHOLD=.40;
 vec3 tint=pow(clamp(COLOR.rgb,vec3(.015),vec3(1.)),vec3(2.2));
 float thread=texture(weave,UV*8.5).g;
 float nap=mix(.68+thread*.44,1.,plant);
 float shade=clamp(root_shadow,.55,1.12);
 // Allow a little more sky light onto the soft, outward-pointing fibres.
 vec3 skyward=mat3(VIEW_MATRIX)*vec3(0.,1.,0.);
 NORMAL=normalize(NORMAL+skyward*.42);
 // Mute the dyes towards jute, then add soil low down and in the folds.
 float l=dot(tint,vec3(.3,.59,.11));
 tint=mix(vec3(l)*mix(vec3(1.07,1.0,.86),vec3(1.),clean),tint,.81+.17*plant);
 float soil=texture(weave,rest.xy*1.7+rest.zz*.9).r*texture(weave,rest.zy*.61+.4).g;
 float fade=texture(weave,rest.yx*.83+.17).g;
 tint=mix(tint,vec3(.066,.047,.028),clamp((1.-soil)*.31,0.,.29)*(1.-clean));
 tint*=mix(.78,1.24,fade);
 // Undyed jute shows through the cord and burlap tiles.
 float cord=1.-step(.5,UV.y);
 tint=mix(tint,vec3(.205,.178,.100)*(.45+l*3.2),cord*.13*(1.-clean)*smoothstep(.35,.75,fade+.2));
 tint*=mix(vec3(1.0,1.0,.86),vec3(1.),clean);
 vec3 dye=tint*(.12+1.37*spray.r)*nap*shade;
 ALBEDO=dye*(1.-rain*.13);
 ROUGHNESS=.91-plant*.16-rain*.24;
 SPECULAR=.02+.05*plant+.06*rain;
 BACKLIGHT=ALBEDO*(.22+.35*plant);
 AO=clamp(.21+.83*shade,.0,1.);
 AO_LIGHT_AFFECT=.4;
}
