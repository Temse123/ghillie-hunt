shader_type spatial;
render_mode cull_disabled,diffuse_burley,specular_schlick_ggx;
#include "res://shaders/habitat.gdshaderinc"
#include "res://shaders/breeze.gdshaderinc"
#include "res://shaders/snow.gdshaderinc"
uniform sampler2D cuttings:filter_linear_mipmap_anisotropic,repeat_disable;
uniform float rain=0.;
uniform float motion=1.;
uniform vec3 walker=vec3(0.,-100.,0.);
uniform bool preview=false;
varying vec3 tint;
void vertex(){
 vec3 root=MODEL_MATRIX[3].xyz;
 vec3 w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 float shade=canopy_at(root.xz);
 float warm=dry_patch(root.xz,shade);
 vec3 pigment=pow(clamp(COLOR.rgb,vec3(.002),vec3(1.)),vec3(2.2));
 tint=meadow_colour(pigment,shade,warm)*mix(.54,1.13,COLOR.a);
 float gust=field_gust(w.xz,TIME);
 vec3 d=w-walker;
 float push=(1.-smoothstep(.16,1.16,dot(d,d)))*COLOR.a;
 vec3 offset=vec3(.042,-.009,.022)*gust*motion*COLOR.a*VERTEX.y+vec3(d.x,-.27,d.z)*push;
 VERTEX+=transpose(mat3(MODEL_MATRIX))*offset;
 if(preview){VERTEX.y*=mix(.19,1.,smoothstep(2.5,4.4,length(w.xz-vec2(0.,1.2))));}
}
void fragment(){
 vec4 slice=texture(cuttings,UV);
 ALPHA=slice.a;
 ALPHA_SCISSOR_THRESHOLD=.35;
 ALBEDO=tint*(.19+1.28*slice.r)*(1.-rain*.2);
 if(snow>0.){
  float l=dot(ALBEDO,vec3(.30,.59,.11));
  ALBEDO=mix(ALBEDO,mix(l*vec3(1.30,.98,.66),snow_tone(.4),.26*smoothstep(.45,.9,slice.r)),snow);
 }
 ROUGHNESS=.81-.33*rain;
 SPECULAR=.14+.03*rain;
 BACKLIGHT=ALBEDO*vec3(.33,.42,.26);
}
