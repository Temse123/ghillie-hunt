shader_type spatial;
render_mode cull_back,depth_draw_never,diffuse_burley,specular_schlick_ggx;
// River, pond and plunge pools. Everything runs in world space, so pieces that
// overlap at one level draw the same water.
uniform sampler2D scene:hint_screen_texture,repeat_disable,filter_linear;
uniform sampler2D depths:hint_depth_texture,repeat_disable,filter_nearest;
uniform sampler2D ripple:hint_normal,filter_linear_mipmap,repeat_enable;
uniform sampler2D noise:filter_linear_mipmap,repeat_enable;
uniform vec4 pools[6];
#include "res://shaders/snow.gdshaderinc"
// Where each fall lands: x, z, reach of the churned water.
uniform vec3 landings[5];
uniform vec2 pond=vec2(-6.,37.);
uniform float mouth=126.;
uniform float rain=0.;
uniform int steps=14;
varying vec3 w;
void vertex(){w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
float hash(vec2 p){return fract(sin(dot(p,vec2(41.7,289.3)))*43758.5);}
vec2 slope(vec2 uv){return texture(ripple,uv).rg*2.-1.;}
// Expanding rings, one drop for each cell and beat.
vec2 drops(vec2 p,float t){
 vec2 cell=floor(p);
 float beat=t+hash(cell)*7.;
 float age=fract(beat);
 vec2 at=vec2(hash(cell+floor(beat)*1.7),hash(cell.yx+floor(beat)*2.3))*.5+.25;
 vec2 d=fract(p)-at;
 float r=length(d);
 float ring=sin((r-age*.42)*70.)*smoothstep(.07,0.,abs(r-age*.42))*(1.-age)*smoothstep(.0,.08,.48-r);
 return d/max(r,.001)*ring;
}
float scene_z(vec2 uv,mat4 inv){
 // Only these four terms of the inverse projection touch depth.
 float d=textureLod(depths,uv,0.).r;
 return (inv[2].z*d+inv[3].z)/(inv[2].w*d+inv[3].w);
}
void fragment(){
 vec2 p=w.xz;
 float dist=length(VERTEX);
 // The river runs from the fall at its mouth down to the pond. Following the
 // channel keeps ripples straight along the bends.
 float along=p.y-pond.y;
 float bend=pond.x+3.6*sin(along*.094);
 float aside=p.x-bend;
 float river=smoothstep(4.,9.5,along)*(1.-smoothstep(3.2,4.5,abs(aside)));
 float quick=1.-.45*smoothstep(.6,2.6,abs(aside));
 vec2 lane=vec2(aside,p.y);
 float t=TIME;
 vec2 g=vec2(0.);
 if(river>0.){
  vec2 a=slope(vec2(lane.x*.30,(lane.y+t*.95)*.13));
  vec2 b=slope(vec2(lane.x*.62+.3,(lane.y+t*.62)*.34+.02*sin(lane.x*2.)));
  vec2 c=slope(vec2(lane.x*1.3,(lane.y+t*.80)*.95+.4));
  g+=river*(a*.62+b*.42+c*.22)*mix(.55,1.,quick);
 }
 if(river<1.){
  vec2 a=slope(p*.17+t*vec2(.013,.009));
  vec2 b=slope(p.yx*.41-t*vec2(.017,.021));
  g+=(1.-river)*(a*.26+b*.17);
 }
 // Water thrown outward from the foot of each fall.
 float churn=0.;
 vec2 away=vec2(0.);
 float ring=0.;
 for(int i=0;i<5;i++){
  vec2 d=p-landings[i].xy;
  float r=length(d);
  float k=1.-smoothstep(.3,landings[i].z,r);
  if(k>churn){churn=k;away=d/max(r,.05);ring=r;}
 }
 float froth=0.;
 if(churn>0.){
  // Two overlapping phases carry the pattern without ever stretching it far.
  float p1=fract(t*.55),p2=fract(t*.55+.5);
  float mixer=abs(p1*2.-1.);
  vec2 q1=p*.085-away*p1*.075,q2=p*.085-away*p2*.075+.37;
  g+=churn*mix(slope(q1*4.),slope(q2*4.),mixer)*1.1;
  g+=away*sin(ring*5.-t*6.+17.*texture(noise,p*.07).r)*.10*smoothstep(0.,.3,churn)*(1.-smoothstep(.3,.6,churn));
  froth=mix(texture(noise,q1).r*.66+texture(noise,q1*3.3).r*.34,texture(noise,q2).r*.66+texture(noise,q2*3.3).r*.34,mixer);
 }
 if(rain>0.&&dist<26.){
  float near=1.-smoothstep(12.,26.,dist);
  g+=rain*near*(drops(p*2.6,t*1.7)+drops(p*3.7+.5,t*2.1))*.75;
 }
 // Calm the ripples with distance instead of letting them sparkle.
 float calm=1./(1.+dist*.022);
 vec3 up=normalize(vec3(-g.x*calm,2.4,-g.y*calm));
 vec3 n=normalize(mat3(VIEW_MATRIX)*up);
 vec3 view=normalize(-VERTEX);
 // Bed seen through the surface, bent by the ripples.
 float here=scene_z(SCREEN_UV,INV_PROJECTION_MATRIX);
 float thick=VERTEX.z-here;
 vec2 push=g*vec2(1.,-1.)*.030*clamp(thick*1.6,0.,1.)/(1.+dist*.12);
 vec2 uv=clamp(SCREEN_UV+push,vec2(.001),vec2(.999));
 float bent=VERTEX.z-scene_z(uv,INV_PROJECTION_MATRIX);
 if(bent<.0){uv=SCREEN_UV;bent=thick;}
 // Same ray, so slant length scales straight to vertical depth.
 float slant=dist/max(.01,-VERTEX.z);
 float climb=(CAMERA_POSITION_WORLD.y-w.y)/max(dist,.01);
 float path=max(bent,0.)*slant;
 float deep=max(thick,0.)*slant*max(climb,.02);
 float seen=path*mix(.75,1.,climb);
 vec3 clear=exp(-seen*vec3(1.15,.56,.80));
 vec3 bed=textureLod(scene,uv,0.).rgb;
 // Light gathered by the ripples plays over the shallows.
 float glint=1.-abs(texture(noise,lane*vec2(.21,.17)+vec2(0.,t*.035)).r+texture(noise,p*.19-t*.021).r-1.)*7.;
 bed*=.86+.55*max(glint,0.)*exp(-deep*2.6)*smoothstep(.02,.12,deep)*(1.-rain*.8);
 float facing=clamp(dot(n,view),0.,1.);
 float fresnel=.02+.98*pow(1.-facing,5.);
 // March the reflected ray across the picture for banks, trunks and crowns.
 vec3 flat_n=normalize(mat3(VIEW_MATRIX)*normalize(vec3(-g.x*calm*.45,2.4,-g.y*calm*.45)));
 vec3 ray=reflect(-view,flat_n);
 vec3 mirror=vec3(0.);
 float hit=0.;
 float lost=0.;
 float veiled=0.;
 if(fresnel>.04){
  float stretch=pow(170.,1./float(steps));
  float s=.30*(1.+(stretch-1.)*fract(52.98*fract(dot(FRAGCOORD.xy,vec2(.0671,.00584)))));
  float before=0.;
  for(int i=0;i<steps;i++){
   vec3 q=VERTEX+ray*s;
   vec4 c=PROJECTION_MATRIX*vec4(q,1.);
   vec2 at=c.xy/c.w*.5+.5;
   if(c.w<=0.||any(lessThan(at,vec2(0.)))||any(greaterThan(at,vec2(1.)))){lost=1.;break;}
   float behind=scene_z(at,INV_PROJECTION_MATRIX)-q.z;
   if(behind>0.&&behind<(s-before)*1.4+.25){
    float lo=before,hi=s;
    for(int j=0;j<4;j++){
     float mid=(lo+hi)*.5;
     vec3 m=VERTEX+ray*mid;
     vec4 e=PROJECTION_MATRIX*vec4(m,1.);
     vec2 h=e.xy/e.w*.5+.5;
     if(scene_z(h,INV_PROJECTION_MATRIX)>m.z){hi=mid;at=h;}else{lo=mid;}
    }
    vec2 rim=smoothstep(vec2(0.),vec2(.07),at)*smoothstep(vec2(0.),vec2(.07),1.-at);
    hit=rim.x*rim.y;
    lost=1.-hit;
    mirror=min(textureLod(scene,at,0.).rgb,vec3(4.));
    break;
   }
   // Something nearer covers this stretch, so what lies behind is unknown.
   if(behind>0.){veiled=1.;}
   before=s;s*=stretch;
  }
 }
 // Off the picture, low rays would meet the wood rather than open sky.
 float rise=(INV_VIEW_MATRIX*vec4(ray,0.)).y;
 float wood=max(lost,veiled*(1.-hit))*(1.-smoothstep(.25,.75,rise))*.82;
 // Foam: a broken line where the current rubs the bank, streaks below the
 // mouth, and boiling white where a fall lands.
 float grain=texture(noise,vec2(lane.x*.21,(lane.y+t*.75)*.115)).r;
 float fine=texture(noise,vec2(lane.x*.55,(lane.y+t*.75)*.42)+.3).r;
 // Thin webs between patches, the way foam really breaks apart.
 float sway=texture(noise,vec2(lane.x*.085,(lane.y+t*.75)*.040)).r;
 float web=1.-smoothstep(.0,.075,abs(sway*.72+grain*.28-.5));
 float lap=.022+.02*sin(t*1.3+p.x*1.7+p.y*1.1);
 float edge=(1.-smoothstep(lap,lap+.075,deep))*smoothstep(.38,.70,grain*.5+fine*.5)*mix(.16,.42,river);
 float carried=river*smoothstep(mouth-30.,mouth-4.,p.y)*web*smoothstep(.42,.66,fine*.6+grain*.4)*.40;
 float lace=1.-smoothstep(.0,.085,abs(froth-.5));
 float boil=max(smoothstep(.42,1.05,churn+(froth-.5)*1.3)*(.62+.35*fine),lace*smoothstep(.05,.6,churn)*(.2+.5*fine));
 float foam=clamp(max(max(edge,carried),boil),0.,1.);
 float body=1.-fresnel;
 ALBEDO=mix(vec3(.026,.040,.026)*(1.-clear.g)*body,vec3(.37,.41,.405)*(.62+.7*fine),foam);
 EMISSION=(bed*clear*body+mirror*hit*fresnel)*(1.-foam);
 SPECULAR=.36*(1.-hit)*(1.-wood)*(1.-foam*.7);
 ROUGHNESS=mix(.055+.10*(1.-calm)+.06*rain,.75,foam);
 NORMAL=n;
 if(snow>0.){
  // Cold, dark water.
  float still=1.-.75*foam;
  ALBEDO=mix(ALBEDO,ALBEDO*vec3(.45,.42,.62),snow*still);
  EMISSION=mix(EMISSION,mix(EMISSION,vec3(dot(EMISSION,vec3(.3,.59,.11)))*vec3(.86,1.,1.14),.72)*.62,snow*still);
  // Thin ice reaches out from the banks. The middle stays open and dark.
  float crust=texture(noise,p*.21).r*.6+texture(noise,p*.9).r*.4;
  float ice=snow*(1.-smoothstep(.0,.10,deep-(.02+.36*crust)))*(1.-smoothstep(.05,.4,churn));
  float crack=1.-smoothstep(.0,.045,abs(texture(noise,p*.33+.2).r-.5));
  ALBEDO=mix(ALBEDO,vec3(.36,.44,.50)*(.72+.5*crust)+crack*.10,ice*.90);
  EMISSION*=1.-ice*.90;
  NORMAL=normalize(mix(NORMAL,normalize(mat3(VIEW_MATRIX)*vec3(0.,1.,0.)),ice));
  ROUGHNESS=mix(ROUGHNESS,.26,ice);SPECULAR=mix(SPECULAR,.45,ice);
 }
 ALPHA=smoothstep(0.,.045,deep);
}
