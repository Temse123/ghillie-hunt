shader_type spatial;
render_mode cull_disabled,diffuse_burley,specular_schlick_ggx;
#include "res://shaders/snow.gdshaderinc"
uniform sampler2D rock_d:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D rock_n:hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D rock_arm:filter_linear_mipmap,repeat_enable;
uniform sampler2D earth:filter_linear_mipmap,repeat_enable;
uniform float rain=0.;
varying vec3 w;
varying vec3 wn;
void vertex(){
 w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 wn=mat3(MODEL_MATRIX)*NORMAL;
}
void fragment(){
 vec3 n=normalize(wn);
 vec3 k=pow(abs(n),vec3(5.));k/=k.x+k.y+k.z;
 vec2 x=w.zy*vec2(.30,.27),y=w.xz*.31,z=w.xy*vec2(.30,.27);
 vec3 col=texture(rock_d,x).rgb*k.x+texture(rock_d,y).rgb*k.y+texture(rock_d,z).rgb*k.z;
 // A turned, larger sample breaks up the repeat along the wall.
 vec3 broad=texture(rock_d,x.yx*.31+.4).rgb*k.x+texture(rock_d,y.yx*.31).rgb*k.y+texture(rock_d,z.yx*.31+.2).rgb*k.z;
 col=mix(col,broad,.42);
 vec3 arm=texture(rock_arm,x).rgb*k.x+texture(rock_arm,y).rgb*k.y+texture(rock_arm,z).rgb*k.z;
 vec2 bx=texture(rock_n,x).rg*2.-1.,by=texture(rock_n,y).rg*2.-1.,bz=texture(rock_n,z).rg*2.-1.;
 vec3 bump=vec3(0.,bx.y,bx.x)*k.x+vec3(by.x,0.,by.y)*k.y+vec3(bz.x,bz.y,0.)*k.z;
 // A finer turned sample keeps the stone crisp for anyone standing below it.
 float close_up=1.-smoothstep(7.,26.,distance(CAMERA_POSITION_WORLD,w));
 if(close_up>0.){
  vec2 fx=x.yx*3.7+.2,fy=y.yx*3.7,fz=z.yx*3.7+.6;
  vec3 tiny=texture(rock_d,fx).rgb*k.x+texture(rock_d,fy).rgb*k.y+texture(rock_d,fz).rgb*k.z;
  col*=mix(1.,.45+1.6*dot(tiny,vec3(.4)),.65*close_up);
  vec2 tx=texture(rock_n,fx).rg*2.-1.,ty=texture(rock_n,fy).rg*2.-1.,tz=texture(rock_n,fz).rg*2.-1.;
  bump+=(vec3(0.,tx.y,tx.x)*k.x+vec3(ty.x,0.,ty.y)*k.y+vec3(tz.x,tz.y,0.)*k.z)*.55*close_up;
 }
 vec3 nn=normalize(n+bump*1.5);
 float along=atan(w.z,w.x)*length(w.xz);
 float large=texture(earth,vec2(along*.011,w.y*.017)).r;
 float fine=texture(earth,vec2(along*.09,w.y*.07)).r;
 // Tilted beds of slightly different stone, and dark streaks where water seeps.
 float bed=texture(earth,vec2(along*.004,(w.y+3.*large)*.085)).r;
 vec3 face=vec3(dot(col,vec3(.3,.59,.11)));
 face=mix(face,col,.45)*mix(vec3(.80,.78,.74),vec3(1.22,1.14,.98),smoothstep(.38,.62,bed));
 // Joints split the beds into blocks. They stand steep and lean with the wall.
 float crack=texture(earth,vec2(along*.115+w.y*.018,w.y*.021+.3)).r;
 float joint=smoothstep(.045,.0,abs(crack-.5))*(1.-smoothstep(.55,.9,abs(n.y)));
 float shelf=smoothstep(.05,.0,abs(fract((w.y+3.*large)*.42)-.5))*smoothstep(.45,.6,fine);
 face*=1.-.50*max(joint,shelf*.7);
 float seep=smoothstep(.52,.66,texture(earth,vec2(along*.052,w.y*.006)).r)*(1.-smoothstep(.3,.8,n.y));
 float wet=clamp(COLOR.r+.55*seep+rain*.6,0.,1.);
 face*=1.-.46*wet;
 float moss=smoothstep(.50,.76,.50*mix(n.y,nn.y,.55)+.40*large+.34*fine+.10*arm.r+.12*COLOR.r-.02);
 moss*=1.-.35*smoothstep(.2,1.,seep);
 vec3 felt=mix(vec3(.046,.060,.022),vec3(.092,.102,.042),fine)*(.55+1.5*dot(col,vec3(.4)));
 ALBEDO=mix(face,felt,moss*.88);
 NORMAL=normalize((VIEW_MATRIX*vec4(mix(nn,normalize(n+bump*.5),moss),0.)).xyz);
 float ledge=snow*smoothstep(.40,.60,mix(n.y,nn.y,.62)+.34*(large-.5)+.30*(fine-.5)+.10*(arm.r-.5));
 ALBEDO=mix(mix(ALBEDO,vec3(dot(ALBEDO,vec3(.3,.59,.11)))*vec3(1.,1.02,1.06),.45*snow),snow_tone(fine),ledge);
 float cleft=smoothstep(.18,.55,texture(earth,vec2(along*.045,w.y*.06)).r);
 AO=arm.r*(1.-.55*max(joint,shelf*.6))*mix(.55,1.,cleft)*mix(.62,1.,smoothstep(0.,.16,COLOR.g));
 AO_LIGHT_AFFECT=.45;
 ROUGHNESS=mix(clamp(arm.g,.45,1.),.26,wet*(1.-moss));
 SPECULAR=.16+.30*wet*(1.-moss);
}
