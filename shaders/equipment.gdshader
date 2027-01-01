shader_type spatial;
render_mode cull_disabled,diffuse_burley,specular_schlick_ggx;
uniform sampler2D cloth_d:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D cloth_n:hint_normal,filter_linear_mipmap,repeat_enable;
uniform sampler2D cloth_arm:filter_linear_mipmap,repeat_enable;
uniform sampler2D timber_d:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D timber_n:hint_normal,filter_linear_mipmap,repeat_enable;
uniform sampler2D timber_arm:filter_linear_mipmap,repeat_enable;
uniform sampler2D steel_d:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D steel_n:hint_normal,filter_linear_mipmap,repeat_enable;
uniform sampler2D steel_arm:filter_linear_mipmap,repeat_enable;
uniform float rain=0.;
uniform float motion=1.;
// 1 on the one-colour suits, which take no brown soil or warm cast.
uniform float clean=0.;
#include "res://shaders/snow.gdshaderinc"
// 1 on buildings, posts and bales, where snow may settle.
uniform float settle=0.;
varying vec3 p;
varying vec3 object_normal;
void vertex(){
 p=VERTEX;
 object_normal=NORMAL;
 if(COLOR.a<.24){
  float loose=COLOR.a*5.;
  vec3 v=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
  float breeze=sin(dot(v,vec3(1.34,3.,.78))+TIME*1.95)+.3*sin(TIME*3.57+v.z*9.);
  VERTEX+=vec3(.007,.002,.004)*loose*motion*breeze;
 }
}
float lum(vec3 c){return dot(c,vec3(.25,.62,.13));}
void fragment(){
 vec3 n=abs(object_normal);
 vec2 uv=(n.x>max(n.y,n.z))?p.zy:((n.y>n.z)?p.zx:p.xy);
 float tag=COLOR.a;
 vec3 tone=pow(clamp(COLOR.rgb,vec3(.001),vec3(1.)),vec3(2.2));
 if(!FRONT_FACING){NORMAL=-NORMAL;}
 float facing=clamp(dot(VIEW,NORMAL),0.,1.);
 vec3 albedo=tone;
 float rough=.75;
 float metal=0.;
 float ao=1.;
 float spec=.13;
 vec2 bump=vec2(0.);
 if(tag>.96){
  // Wood grain follows the stock, with a separate scale for the timber siding.
  vec2 st=uv.yx*vec2(.65,.72);
  vec3 wood=texture(timber_d,st).rgb;
  vec3 wear=texture(timber_arm,st).rgb;
  albedo=mix(wood*1.36,tone*clamp(.24+lum(wood)*6.,.22,1.8),.72);
  albedo=mix(albedo,vec3(lum(albedo))*vec3(1.30,.98,.68),.66)*.60;
  bump=(texture(timber_n,st).rg*2.-1.)*.7;
  ao=wear.r; rough=clamp(wear.g,.32,.83);
 }else if(tag>.35 && tag<.45){
  float rim=pow(1.-facing,3.);
  // Muted coatings on the outward-facing goggles and objective lens.
  vec3 reflection=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
  float sky=smoothstep(-.15,.36,reflection.y);
  // Multicoating: deep green straight on, turning violet toward the rim.
  vec3 coat=mix(vec3(.030,.012,.034),vec3(.006,.030,.018),smoothstep(.25,.85,facing));
  albedo=mix(coat*.30,coat,sky);
  metal=.85;spec=.27;rough=.135;
  CLEARCOAT=.11; CLEARCOAT_ROUGHNESS=.17;
  EMISSION=vec3(.005,.009,.008)*(.12+rim);
  if(p.z<-.5){
   float edge=length(p.xy)/max(.001,COLOR.r*.101);
   float iris=1.-smoothstep(.76,.99,edge);
   albedo*=iris;
   EMISSION+=vec3(.009,.025,.021)*iris*sky;
  }
  if(p.z>0.){
   // Rear optic. Recess the glass under the housing and catch the horizon
   // across the curved coating when the player raises the rifle.
   vec2 disk=p.xy/max(.001,COLOR.r*.076);
   float radius=length(disk);
   float aperture=1.-smoothstep(.76,.99,radius);
   vec3 reflected=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
   float horizon=smoothstep(-.08,.32,reflected.y+disk.y*.62);
   float edge=1.-smoothstep(.0,.039,abs(radius-.89));
   float arc=pow(max(0.,dot(normalize(disk+vec2(.001)),vec2(-.60,.80))),6.);
   albedo=mix(vec3(.002,.004,.006),mix(vec3(.040,.018,.050),vec3(.010,.040,.044),smoothstep(.3,.9,facing)),horizon*aperture);
   metal=.87; spec=.30; rough=.116;
   CLEARCOAT=.16; CLEARCOAT_ROUGHNESS=.12;
   EMISSION=vec3(.002,.006,.009)*aperture+edge*arc*vec3(.071,.19,.16);
  }
 }else if(tag>.45 && tag<.51){
  // Field paint, brushed on by hand over steel, alloy or polymer: matt, a little
  // uneven, rubbed through to dark primer and a hint of metal on corners.
  vec2 st=uv*vec2(2.1,3.4);
  vec3 wear=texture(steel_arm,st).rgb;
  float speck=texture(steel_arm,uv*23.).g-.5;
  vec2 marks=texture(steel_n,st*1.7).rg*2.-1.;
  float fine=1.-smoothstep(.0008,.006,length(fwidth(p)));
  float bevel=smoothstep(.10,.75,length(fwidth(object_normal)))*fine;
  float rub=smoothstep(.42,.72,bevel*.75+.50*(wear.g-.3)+.22*length(marks))*fine;
  float bald=smoothstep(.62,.95,rub);
  albedo=tone*(1.+.16*(wear.g-.5)+.14*speck*fine);
  albedo=mix(albedo,tone*.42+vec3(.010,.011,.012),rub*.60);
  albedo=mix(albedo,vec3(.20,.21,.21),bald*.34);
  metal=.55*bald;
  rough=mix(.66+.14*speck,.40,rub*.8);
  spec=.26;ao=.80+.20*wear.r;
  bump=marks*.06*fine+vec2(speck)*.05*fine;
 }else if(tag>.51 && tag<.55){
  // The rifle stock has a continuous longitudinal grain, including the comb.
  vec2 st=vec2(p.z,p.y+p.x*.38+.009*sin(p.z*18.))*vec2(.92,3.25);
  float grain=lum(texture(timber_d,st).rgb);
  vec3 wear=texture(timber_arm,st).rgb;
  albedo=tone*clamp(.32+grain*4.2,.32,1.32);
  bump=(texture(timber_n,st).rg*2.-1.)*.13;
  ao=.64+.36*wear.r;
  rough=.29+.22*wear.g;
  spec=.39;CLEARCOAT=.23;CLEARCOAT_ROUGHNESS=.27;
 }else if(tag>.55 && tag<.66){
  // Machined steel and satin anodized alloy. Fine milling stays in the
  // roughness channel so the finish does not acquire an embossed weave.
  bool anodized=tag>.62;
  vec2 st=uv*vec2(1.4,2.8);
  vec3 wear=texture(steel_arm,st).rgb;
  float brush=texture(steel_arm,uv*vec2(1.7,61.)).g;
  vec2 marks=texture(steel_n,st).rg*2.-1.;
  float nick=smoothstep(.54,.90,length(marks));
  float bevel=clamp(length(fwidth(object_normal))*.44,0.,1.);
  float abrasion=nick*.065+bevel*.095;
  // Phosphate leaves a fine dry grain in the metal, and handling polishes it off.
  float close_up=1.-smoothstep(.0008,.005,length(fwidth(p)));
  float salt=(texture(steel_arm,uv*41.).g-.5)*close_up;
  vec3 base=tone*(.72+.24*wear.g+.30*salt)+vec3(.005,.006,.007);
  albedo=mix(base,vec3(.32,.338,.34),abrasion*(anodized?.46:1.));
  metal=anodized?.62:.84;
  rough=(anodized?.37:.28)+.105*wear.g+.063*brush+.10*salt-.08*bevel;
  spec=.48;ao=.82+.18*wear.r;
  bump=marks*.044;
 }else if(tag>.66 && tag<.86){
  // Moulded parts and rubber use tightly scaled stipple. Leather has
  // larger pores, a softer highlight and a slightly warmer dye.
  bool leather=tag>.79;
  bool shell=tag<.71;
  vec2 st=uv*(leather?11.2:29.4);
  vec3 detail=texture(steel_arm,st).rgb;
  float stipple=detail.g-.5;
  albedo=tone*(1.+stipple*.18);
  if(leather)albedo*=mix(vec3(1.10,1.,.87),vec3(1.),clean);
  bump=(texture(steel_n,st).rg*2.-1.)*(leather?.23:.098);
  rough=(shell?.43:(leather?.60:.71))+.14*stipple;
  if(shell){
   // Field dust in the hollows and a polish where hands and slings rub.
   float grime=texture(steel_arm,uv*1.3+.31).g-.5;
   float fleck=texture(steel_arm,uv*6.1).r-.5;
   float worn=clamp(length(fwidth(object_normal))*.5,0.,1.);
   albedo*=1.+grime*.34+fleck*.16+worn*.22;
   rough+=grime*.16-worn*.08;
  }
  spec=shell?.37:.24;ao=.76+.24*detail.r;
 }else{
  bool strip=tag<.24;
  vec2 st=uv*(strip?8.:5.7)+.23;
  vec3 weave=texture(cloth_d,st).rgb;
  vec3 wear=texture(cloth_arm,st).rgb;
  float threads=clamp(.24+lum(weave)*3.95,.22,1.73);
  vec2 stitch=texture(cloth_n,st).rg*2.-1.;
  float soil=texture(steel_arm,uv*1.8+vec2(.035,.127)).r;
  float fibre=strip?.65:1.;
  if(tag>.92){
   // Reinforcement yarns on the combat uniform fade before they alias.
   vec2 cell=abs(fract(uv*154.)-.5);
   float close_up=1.-smoothstep(.18,.63,length(fwidth(uv)*154.));
   float yarn=smoothstep(.38,.48,max(cell.x,cell.y))*close_up;
   threads=mix(1.,threads,.48)+yarn*.14;
   fibre=.46;
  }
  if(tag>.26 && tag<.34){
   vec2 grid=abs(fract(mat2(vec2(.8,.6),vec2(-.6,.8))*uv*38.)-.5);
   float cord=smoothstep(.39,.465,max(grid.x,grid.y));
   float fine=1.-smoothstep(.11,.43,length(fwidth(uv)*38.));
   threads*=mix(.73,.59+cord*.46,fine);
   stitch+=grid*cord*.31*fine;
  }
  float stain=(1.-soil)*.52+rain*.17;
  albedo=mix(tone,vec3(lum(tone))*vec3(1.06,1.,.84),.34*(1.-clean))*threads*(strip?.79:.62);
  albedo=mix(albedo,albedo*mix(vec3(.56,.44,.32),vec3(.72),clean),stain);
  ao=.4+.6*wear.r;rough=clamp(.45+wear.g*.46,.54,.96);
  bump=stitch*.49*fibre;
  if(strip){
   BACKLIGHT=albedo*.19;
   albedo*=.80+tag*1.72;
  }
 }
 if(settle>0.&&snow>0.&&(tag>.99||(tag>.86&&tag<.96))){
  float rest=(INV_VIEW_MATRIX*vec4(NORMAL,0.)).y;
  float lie=snow*settle*smoothstep(.40,.72,rest+.22*(texture(steel_arm,p.xz*.37).r-.6));
  albedo=mix(albedo,snow_tone(.5),lie);bump*=1.-lie;rough=mix(rough,.85,lie);ao=mix(ao,1.,lie);
 }
 vec3 tangent=dFdx(VERTEX)*dFdy(uv).y-dFdy(VERTEX)*dFdx(uv).y;
 vec3 bitangent=dFdy(VERTEX)*dFdx(uv).x-dFdx(VERTEX)*dFdy(uv).x;
 float s=sign(dFdx(uv).x*dFdy(uv).y-dFdy(uv).x*dFdx(uv).y);
 NORMAL=normalize(NORMAL+s*(normalize(tangent+vec3(1e-9))*bump.x-normalize(bitangent+vec3(1e-9))*bump.y));
 ALBEDO=albedo*(1.-rain*.16);
 ROUGHNESS=max(.05,rough*(1.-rain*.25));
 METALLIC=metal; SPECULAR=spec; AO=ao; AO_LIGHT_AFFECT=.32;
}
