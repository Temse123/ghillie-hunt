shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://shaders/habitat.gdshaderinc"
#include "res://shaders/breeze.gdshaderinc"
#include "res://shaders/relief.gdshaderinc"
#include "res://shaders/snow.gdshaderinc"
uniform sampler2D sheet:source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D sheet_n:hint_normal,filter_linear_mipmap_anisotropic,repeat_disable;
uniform float motion=1.;
uniform float rain=0.;
uniform bool preview=false;
// Lowers the grass along a line of sight. Only the bullet camera uses it.
uniform float lane=0.;
uniform vec3 lane_a=vec3(0.);
uniform vec3 lane_b=vec3(0.);
varying float tint;
varying float warmth;
varying float shade;
varying float lift;
varying flat float solid;
varying flat float detail;
void vertex(){
 // Opaque blades and petals carry alpha 1. Cutout cards stay below one half.
 solid=step(.75,COLOR.a);
 // Measure apparent depth per clump. Magnified grass retains full detail.
 detail=1.-smoothstep(6.,15.,-MODELVIEW_MATRIX[3].z/max(.1,PROJECTION_MATRIX[1][1]));
 vec3 w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 vec3 root=MODEL_MATRIX[3].xyz;
 float gust=field_gust(w.xz,TIME);
 float height=max(VERTEX.y,0.);
 lift=height;
 float bend=height*height;
 float variance=fract(sin(dot(root.xz,vec2(11.39,65.08)))*4321.54);
 // The meadow moves with the breeze, independent of the player's position.
 float quiver=sin(TIME*6.3+dot(w,vec3(9.,4.,7.)))*.16;
 vec3 wind=vec3(.096,.0,.056)*(gust+quiver)*motion;
 vec3 deform=wind*bend;
 VERTEX.xz+=transpose(mat2(MODEL_MATRIX[0].xz,MODEL_MATRIX[2].xz))*deform.xz;
 VERTEX.y+=deform.y-.035*abs(gust)*bend;
 // Broad drifts of colour plus a little change from clump to clump.
 tint=.92+.15*sin(dot(w.xz,vec2(.24,.34)))+.07*sin(w.z*2.5+w.x)+.42*(variance-.5);
 shade=canopy_at(root.xz);
 warmth=clamp(dry_patch(root.xz,shade)+.34*(variance-.5),0.,1.);
 if(preview){VERTEX.y*=mix(.19,1.,smoothstep(2.5,4.4,length(w.xz-vec2(0.,1.2))));}
 if(lane>0.){
  vec2 run=lane_b.xz-lane_a.xz;
  vec2 to=root.xz-lane_a.xz;
  float off=length(to-run*clamp(dot(to,run)/max(dot(run,run),.0001),0.,1.));
  VERTEX.y*=mix(1.,.24,1.-smoothstep(lane*.6,lane*1.25,off));
 }
 NORMAL=normalize(vec3(.72*NORMAL.x,1.,.72*NORMAL.z)+deform*.26);
}
void fragment(){
 vec3 base;
 if(solid>.5){
  float vein=1.-smoothstep(.012,.094,abs(UV.x-.5));
  base=pow(clamp(COLOR.rgb,vec3(.004),vec3(1.)),vec3(2.2))*(.86+vein*.1);
  ALPHA=1.;
 }else{
  vec4 slice=texture(sheet,UV,-.5);
  ALPHA=slice.a;
  base=slice.rgb*COLOR.rgb*2.;
  if(detail>0.){
   NORMAL=relief(NORMAL,VERTEX,UV,(texture(sheet_n,UV).rg*2.-1.)*(.55*detail));
  }
 }
 ALPHA_SCISSOR_THRESHOLD=.42;
 base*=clamp(tint,.5,1.36)*1.22*(1.-rain*.22);
 float upper=smoothstep(.12,.95,lift);
 base=mix(base,meadow_colour(base,shade,warmth),lift>.05?.45+.4*upper:.25);
 // Light fades towards the base of the sward.
 float buried=lift>.02?mix(.36,1.,smoothstep(.0,.62,lift)):.82;
 base*=vec3(1.05,1.0,.88);
 ALBEDO=base*mix(.62,1.,buried);
 if(snow>0.){
  // Dry winter grass, as tall and as close as in summer, with rime on top.
  float l=dot(ALBEDO,vec3(.30,.59,.11));
  vec3 straw=l*mix(vec3(1.10,.80,.46),vec3(.92,.76,.56),shade)*mix(.74,1.22,clamp((tint-.6)*1.3,0.,1.));
  float rime=smoothstep(.10,.90,lift)*clamp(.40+.9*(tint-.92),.12,.70)*(1.-.62*shade);
  ALBEDO=mix(mix(ALBEDO,straw,.86*snow),snow_tone(.4),rime*snow);
 }
 AO=buried*(1.-.36*shade);
 AO_LIGHT_AFFECT=.42;
 ROUGHNESS=.70-.28*rain;
 SPECULAR=.07+.06*rain;
 BACKLIGHT=mix(base*vec3(.80,.88,.34),ALBEDO*.42,snow)*buried;
}
