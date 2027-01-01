shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/habitat.gdshaderinc"
#include "res://shaders/snow.gdshaderinc"
uniform sampler2D earth:filter_linear_mipmap,repeat_enable;
uniform sampler2D duff_d:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D duff_n:hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D duff_arm:filter_linear_mipmap,repeat_enable;
uniform sampler2D duff_h:filter_linear_mipmap,repeat_enable;
uniform sampler2D litter_d:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D litter_n:hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D litter_arm:filter_linear_mipmap,repeat_enable;
uniform sampler2D litter_h:filter_linear_mipmap,repeat_enable;
uniform sampler2D mud_d:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D mud_n:hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D mud_arm:filter_linear_mipmap,repeat_enable;
uniform sampler2D mud_h:filter_linear_mipmap,repeat_enable;
uniform sampler2D footprints:filter_linear_mipmap,repeat_disable;
uniform float footprint_span=138.;
uniform vec3 buck_a;
uniform vec3 buck_b;
uniform vec3 walker=vec3(0.,-100.,0.);
uniform float detail=1.;
uniform float rain=0.;
uniform vec3 moss:source_color=vec3(.31,.395,.15);
varying vec3 w;
varying float slope;
uniform vec4 pools[6];
uniform bool outer=false;
uniform float rim=128.;
// Map#4: path, building, edge and flowers from its drawn plan.
uniform bool charted=false;
uniform sampler2D chart:filter_linear,repeat_disable;
uniform float chart_span=440.;
// Metres outside the edge of the field.
float beyond_edge(vec2 p){return charted?texture(chart,p/chart_span+.5).b:length(p)-rim;}
// Matches Valley.trail.
float trail(vec2 p){
 if(charted){vec4 plan=texture(chart,p/chart_span+.5);return mix(min(plan.r,max(plan.g+.6,0.)),9.,smoothstep(-1.,3.,plan.b));}
 float best=min(abs(p.x-6.*sin(p.y*.053)-.2*p.y-4.),abs(abs(p.x-.1*p.y-5.*sin(p.y*.06))-54.));
 float open=max(0.,1.-p.x*p.x/13924.);
 vec3 reach=vec3(-66.,5.,68.);
 vec3 z=-.077*p.x+open*(reach+vec3(5.*cos(p.x*.045+1.),9.*cos(p.x*.05),6.*sin(p.x*.041)));
 vec3 fall=.077+p.x*reach*.0001436*step(abs(p.x),118.);
 vec3 gap=abs(p.y-z)*inversesqrt(1.+fall*fall);
 best=min(best,min(gap.x,min(gap.y,gap.z)));
 if(outer){best=min(best,abs(length(p)-164.-9.*sin(3.*atan(p.y,p.x))));}
 return mix(best,9.,smoothstep(rim-1.,rim+3.,length(p)));
}
// Walk down through a height map until the line of sight meets it. Returns how
// high the surface lies there, 0 to 1. Only used within a few metres of the eye.
float march(sampler2D tex,vec2 uv,vec2 dir,vec2 dx,vec2 dy){
 float last=1.,was=0.,at=1.;
 for(int i=0;i<6;i++){
  at=1.-(float(i)+.5)/6.;
  float h=textureGrad(tex,uv+dir*(at-.5),dx,dy).r;
  if(h>=at){float over=h-at;return mix(last,at,clamp(was/max(was+over,.0001),0.,1.));}
  was=at-h;last=at;
 }
 return 0.;
}
float hash(vec2 p){return fract(sin(dot(p,vec2(41.7,289.3)))*43758.5);}
// Rings of falling drops on standing water.
vec2 drops(vec2 p,float t){
 vec2 cell=floor(p);
 float beat=t+hash(cell)*7.;
 float age=fract(beat);
 vec2 d=fract(p)-vec2(hash(cell+floor(beat)*1.7),hash(cell.yx+floor(beat)*2.3))*.5-.25;
 float r=length(d);
 return d/max(r,.001)*sin((r-age*.42)*60.)*smoothstep(.09,0.,abs(r-age*.42))*(1.-age)*smoothstep(0.,.08,.48-r);
}
void vertex(){
 w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 slope=1.-NORMAL.y;
 // Sub-centimetre shared displacement at patch boundaries. Physics uses the original plane.
 VERTEX.y+=(textureLod(duff_h,w.xz*.31,2.).r-.5)*.018*detail;
}
void fragment(){
 vec3 plain=NORMAL;
 float lie=0.;
 float glitter=0.;
 vec2 p=w.xz;
 float woodland=canopy_at(p);
 float dry=dry_patch(p,woodland);
 float patch=texture(earth,p*.0082).r;
 float grain=texture(earth,p*.076).r;
 float path=trail(p);
 float shore_distance=1e3,level=-1.8;
 for(int i=0;i<6;i++){float edge=length(p-pools[i].xy)-pools[i].z;if(edge<shore_distance){shore_distance=edge;level=pools[i].w;}}
 if(p.y>37.&&!charted){float edge=abs(p.x+6.-3.6*sin((p.y-37.)*.094))-1.2;if(edge<shore_distance){shore_distance=edge;level=-1.8;}}
 float bank=(1.-smoothstep(-.04,.8,w.y-level+.06*grain))*(1.-smoothstep(.6,3.7,shore_distance));
 float wet=clamp(.16+rain*.65+bank*.77+(patch-.5)*.42,0.,1.);
 mat2 turn=mat2(vec2(.6,.8),vec2(-.8,.6));
 vec2 a=p*.315+vec2(.08*patch,.05*grain);
 vec2 b=turn*p*.456+vec2(.13*patch,.01);
 vec2 c=vec2(p.y,-p.x)*.354+.04*grain;
 float close_up=1.-smoothstep(5.,21.,distance(CAMERA_POSITION_WORLD,w));
 vec3 view=normalize(CAMERA_POSITION_WORLD-w);
 // Stones, leaves and clods stand up from the soil near the eye: they hide what
 // lies behind them, and their edges shift as the head moves.
 vec3 h;
 vec2 ax=dFdx(a),ay=dFdy(a),bx=dFdx(b),by=dFdy(b),cx=dFdx(c),cy=dFdy(c);
 if(close_up*detail>.01){
  vec2 offset=.024*close_up*min(detail,1.)*view.xz/max(.34,view.y);
  h=vec3(march(duff_h,a,offset,ax,ay),march(litter_h,b,turn*offset,bx,by),march(mud_h,c,vec2(offset.y,-offset.x)*1.25,cx,cy));
  a+=offset*(h.x-.5);
  b+=turn*offset*(h.y-.5);
  c+=vec2(offset.y,-offset.x)*1.25*(h.z-.5);
 }
 h=vec3(textureGrad(duff_h,a,ax,ay).r,textureGrad(litter_h,b,bx,by).r,textureGrad(mud_h,c,cx,cy).r);
 float gravel=1.-smoothstep(.55,1.75,path+(.52-grain)*1.5+(h.x-h.z)*1.1);
 float drift=texture(earth,p*.031+.4).r;
 float leaf=smoothstep(.40,.60,patch*.36+grain*.32+drift*.32+(h.y-h.x)*.62+.05+.16*woodland);
 // Leaves blow across the trail and gather along its edges.
 gravel*=1.-.86*smoothstep(.50,.62,drift*.55+grain*.32+h.y*.24-.10*(1.-smoothstep(.0,.7,path)));
 float rut=smoothstep(.58,.81,grain*.51+patch*.54+slope*.93);
 float bare=max(gravel,max(bank,rut*.86));
 vec3 blend=vec3((1.-leaf)*(1.-bare),leaf*(1.-bare),bare);
 vec3 duff=textureGrad(duff_d,a,ax,ay).rgb,fallen=textureGrad(litter_d,b,bx,by).rgb,soil=textureGrad(mud_d,c,cx,cy).rgb;
 // A second, larger and turned sample hides the repeat with distance.
 float far=smoothstep(3.,17.,distance(CAMERA_POSITION_WORLD,w));
 duff=mix(duff,texture(duff_d,turn*p*.117+.31).rgb,.25+.42*far);
 fallen=mix(fallen,texture(litter_d,p.yx*vec2(.171,-.171)+.63).rgb,.18+.42*far);
 soil=mix(soil,texture(mud_d,turn*p*.129).rgb,.2+.42*far);
 float soil_l=dot(soil,vec3(.3,.59,.11));
 soil=mix(vec3(soil_l),soil,.8)*vec3(1.06,.90,.70);
 // Fallen leaves bleach and rot to brown. Only the freshest keep their orange.
 float leaf_l=dot(fallen,vec3(.3,.59,.11));
 fallen=mix(vec3(leaf_l)*vec3(1.12,1.,.80),fallen,.42+.34*smoothstep(.55,.70,drift));
 float duff_l=dot(duff,vec3(.3,.59,.11));
 duff=mix(vec3(duff_l)*vec3(1.05,1.,.84),duff,.62);
 vec3 col=duff*blend.x+fallen*blend.y+soil*blend.z;
 vec3 arm=textureGrad(duff_arm,a,ax,ay).rgb*blend.x+textureGrad(litter_arm,b,bx,by).rgb*blend.y+textureGrad(mud_arm,c,cx,cy).rgb*blend.z;
 vec2 relief=(textureGrad(duff_n,a,ax,ay).rg*2.-1.)*blend.x+transpose(turn)*(textureGrad(litter_n,b,bx,by).rg*2.-1.)*blend.y;
 vec2 rock=textureGrad(mud_n,c,cx,cy).rg*2.-1.;
 relief+=vec2(-rock.y,rock.x)*blend.z;
 float green=smoothstep(.47,.60,patch*.50+grain*.30+h.x*.26)*(1.-bare);
 vec3 felt=mix(moss,vec3(.058,.078,.024),.5)*(.22+dot(col,vec3(2.2,3.0,.9)));
 col=mix(col,felt,green*(.70+.18*woodland-.30*dry));
 float needles=(1.-bare)*smoothstep(.24,.76,.49*grain+.29*patch+.42*dry);
 col=mix(col,meadow_colour(col,woodland,dry),.20*needles);
 col*=1.-.14*woodland;
 // Damp hollows and dry crowns between the stones, and broad stains of tone.
 float sunk=h.x*blend.x+h.y*blend.y+h.z*blend.z;
 col*=mix(1.,.66+.62*sunk,.85-.45*far);
 // Standing water collects only in the low cells of worn mud.
 // Rain fills them higher, and the wheel ruts and trodden dips with them.
 float pool=smoothstep(.42,.75,wet+.25*(1.-drift))*(1.-smoothstep(.30+.10*rain,.50+.12*rain,h.z+.35*(drift-.5)))*bare*(1.-smoothstep(.10,.24,slope));
 ALBEDO=col*mix(.80,1.16,patch)*(1.-.38*wet-.40*pool);
 // Shallow scours and hummocks between the 1.5 m collision samples.
 vec2 e=vec2(.35,0.);
 vec2 swell=vec2(texture(earth,(p-e)*.076).r-texture(earth,(p+e)*.076).r,texture(earth,(p-e.yx)*.076).r-texture(earth,(p+e.yx)*.076).r);
 relief=relief*(1.15+.35*close_up)*(1.-pool*.93)+swell*1.6*(1.-pool*.93);
 if(rain*pool*close_up>.01){relief+=drops(p*5.5,TIME*1.3)*.16*pool*close_up*rain;}
 NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(relief.x,0.,relief.y)*detail);
  // Steep ground beyond the cliffs shows stone, and forest colour from afar.
 float crag=smoothstep(.20,.40,slope+.10*(patch-.5)+.08*(grain-.5));
 float beyond=smoothstep(1.5,8.,beyond_edge(p));
 vec3 stone=mix(vec3(.112,.112,.106),vec3(.225,.222,.212),texture(earth,vec2(w.y*.05,(p.x+p.y)*.011)).r*.6+grain*.4);
 ALBEDO=mix(ALBEDO,vec3(.034,.052,.018)*(.6+.9*patch),beyond*.9);
 ALBEDO=mix(ALBEDO,stone,crag*max(beyond,.45));
 if(snow>0.){
  // Drifts in the open, bare ground under close crowns, thin on worn paths,
  // steep faces and wet banks.
  float drifts=texture(earth,p*.021+.17).r;
  float open=1.-smoothstep(.52,.94,woodland+.34*(grain-.5)+.40*(.5-drifts));
  lie=max(open*(1.-beyond),beyond*.85)*(1.-smoothstep(.30,.52,slope+.16*(grain-.5)));
  float trod=1.-smoothstep(.35,1.5,path+(drifts-.5)*1.2);
  lie*=(1.-.96*bank)*(1.-trod*(.22+.55*smoothstep(.46,.62,grain)))*snow;
  ALBEDO=mix(ALBEDO*mix(1.,.86,snow),snow_tone(drifts*.7+grain*.3)*(1.-.10*trod),lie);
  vec2 soft=vec2(texture(earth,(p-vec2(.9,0.))*.031).r-texture(earth,(p+vec2(.9,0.))*.031).r,texture(earth,(p-vec2(0.,.9))*.031).r-texture(earth,(p+vec2(0.,.9))*.031).r);
  // Wind packs the open snow into long low ripples that lean one way. They fade
  // with distance, before they could shimmer.
  float near_snow=1.-smoothstep(9.,30.,distance(CAMERA_POSITION_WORLD,w));
  if(near_snow*lie>.01){
   vec2 along=vec2(p.x*.94+p.y*.34,p.y*.94-p.x*.34);
   vec2 q=vec2(along.x*.62,along.y*.17);
   vec2 step_x=vec2(.035,0.);
   float ridge=texture(earth,q-step_x).r-texture(earth,q+step_x).r;
   vec2 crust=vec2(texture(earth,p*1.7).r-texture(earth,p*1.7+vec2(.02,0.)).r,texture(earth,p*1.7).r-texture(earth,p*1.7+vec2(0.,.02)).r);
   soft+=(vec2(.94,.34)*ridge*.75+crust*.17)*near_snow;
   ALBEDO*=mix(1.,.90+.10*smoothstep(-.12,.12,ridge),near_snow*lie);
   // Single crystals catch the light as the eye moves, a few steps away at most.
   vec2 bead=p*170.;
   vec2 seat=floor(bead);
   float seed=hash(seat);
   float flash=step(.988,seed)*smoothstep(.45,.1,length(fract(bead)-.5))*smoothstep(.80,1.,fract(seed*91.+dot(view,vec3(7.,5.,9.))));
   glitter=flash*lie*(1.-smoothstep(2.5,7.,distance(CAMERA_POSITION_WORLD,w)));
   ALBEDO=mix(ALBEDO,vec3(.95),glitter);
  }
  NORMAL=normalize(mix(NORMAL,plain+mat3(VIEW_MATRIX)*vec3(soft.x,0.,soft.y)*1.9,lie*.86));
 }
 float shade=texture(footprints,w.xz/footprint_span+.5).r;
 float foot=1.-smoothstep(.07,.71,length(w-walker));
 float wildlife=min(length(w-buck_a),length(w-buck_b));
 shade=max(shade,.75*(1.-smoothstep(.07,.68,wildlife)));
 AO=clamp(arm.r*.97*mix(1.,.55+.75*sunk,.7*close_up),.16,1.)*(1.-.63*max(shade,foot))*(1.-.42*woodland);
 AO_LIGHT_AFFECT=.59;
 ROUGHNESS=clamp(arm.g*(1.-.35*wet)-.5*pool,.06,.98);
 SPECULAR=.07+.12*wet+.32*pool;
 if(lie>0.){AO=mix(AO,max(AO,.80),lie);ROUGHNESS=mix(ROUGHNESS,.82,lie);SPECULAR=mix(SPECULAR,.16,lie);}
}
