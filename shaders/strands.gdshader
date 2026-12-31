shader_type spatial;
render_mode cull_disabled,diffuse_burley,specular_schlick_ggx;
#include "res://shaders/breeze.gdshaderinc"
// Loose twisted yarn. The atlas carries light, second dye and cord slope.
uniform sampler2D knots:filter_linear_mipmap_anisotropic,repeat_disable;
uniform vec4 second:source_color=vec4(.2,.24,.05,1.);
uniform float rain=0.;
uniform float motion=1.;
instance uniform vec3 drag=vec3(0.);
varying float down;
void vertex(){
 vec3 w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 float freedom=COLOR.a;
 float wind=field_gust(w.xz,TIME);
 float ripple=sin(dot(VERTEX,vec3(17.,9.,23.))+TIME*2.9);
 vec3 breeze=vec3(.012*wind,.002*ripple,.007*ripple)*motion;
 VERTEX+=freedom*freedom*(transpose(mat3(MODEL_MATRIX))*(breeze+drag))*(1.-rain*.4);
 down=fract(UV.y*1.9999);
}
void fragment(){
 vec4 cord=texture(knots,UV,-.7);
 // Hold the coverage of thin cords as they shrink with distance.
 float lod=max(0.,textureQueryLod(knots,UV).x-.7);
 ALPHA=clamp(cord.a*(1.+lod*.22),0.,1.);
 ALPHA_SCISSOR_THRESHOLD=.42;
 vec3 tint=pow(clamp(COLOR.rgb,vec3(.015),vec3(1.)),vec3(2.2));
 tint=mix(tint,second.rgb,cord.g*.92);
 // Rebuild the round of each cord across its width.
 vec3 dx=dFdx(VERTEX),dy=dFdy(VERTEX);
 vec2 ux=dFdx(UV),uy=dFdy(UV);
 vec3 across=dx*uy.y-dy*ux.y;
 float turn=ux.x*uy.y-uy.x*ux.y;
 across=normalize(across*sign(turn)+vec3(1e-9));
 float round_off=1./(1.+lod*.8);
 vec3 skyward=mat3(VIEW_MATRIX)*vec3(0.,1.,0.);
 NORMAL=normalize(NORMAL+skyward*.30+across*(cord.b-.5)*1.5*round_off);
 float depth=mix(.40,1.08,smoothstep(0.,.55,down));
 ALBEDO=tint*(.10+1.22*cord.r)*depth*(1.-rain*.20);
 ROUGHNESS=.93-rain*.30;
 SPECULAR=.03+.07*rain;
 BACKLIGHT=ALBEDO*.24;
 AO=clamp(depth*(.35+.8*cord.r),0.,1.);
 AO_LIGHT_AFFECT=.45;
}
