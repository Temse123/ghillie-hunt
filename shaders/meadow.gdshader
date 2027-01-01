shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://shaders/habitat.gdshaderinc"
#include "res://shaders/breeze.gdshaderinc"
#include "res://shaders/habit.gdshaderinc"
#include "res://shaders/relief.gdshaderinc"
#include "res://shaders/snow.gdshaderinc"
uniform sampler2D sheet:source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D sheet_n:hint_normal,filter_linear_mipmap_anisotropic,repeat_disable;
// Slow noise over the field: hue, dryness, which plants grow here, height.
uniform sampler2D drifts:filter_linear,repeat_enable;
// Plant communities of five atlas tiles each, four in the open and two in shade.
uniform float sward[30];
uniform vec3 petals[4]:source_color;
uniform float motion=1.;
uniform float rain=0.;
uniform bool preview=false;
// How tall the field stands. Set by measurement, so a crouched hunter is as hard to
// hide as before the cards grew fuller. The same at every quality level.
uniform float stature=1.;
// Lowers the grass along a line of sight. Only the bullet camera uses it.
uniform float lane=0.;
uniform vec3 lane_a=vec3(0.);
uniform vec3 lane_b=vec3(0.);
// Packed tight, since millions of blades pass these on: tint and dryness, then
// shade of the trees, height, kind (0 cutout card, 1 blade, 2 petal) and relief.
varying vec4 coat;
varying vec4 site;
void vertex(){
 // Opaque blades carry alpha 1 and petals a little less. Cards stay below one half.
 float solid=step(.75,COLOR.a)*(1.+step(COLOR.a,.95));
 // Measure apparent depth per clump. Magnified grass retains full detail.
 float detail=1.-smoothstep(6.,15.,-MODELVIEW_MATRIX[3].z/max(.1,PROJECTION_MATRIX[1][1]));
 vec2 root=MODEL_MATRIX[3].xz;
 vec3 h=chance(root);
 vec4 field=textureLod(drifts,root*.0113,0.);
 float shade=canopy_at(root);
 // Clumps of one kind run into the next with ragged edges. Which tile a card shows
 // follows from where it stands; every tile hides as much as the others.
 float crop=0.;
 if(UV.y>1.5){
  float zone=clamp((field.b-.5)*1.5+.5+.42*(h.x-.5),0.,.999);
  int kind=shade+.3*(h.z-.5)>.42?4+int(zone*2.):int(zone*4.);
  vec2 q=vec2(fract(UV.x),UV.y-2.);
  int slot=int(UV.x);
  // Slots from five on are the crop: most of it in bloom, the rest younger, in pod
  // or dry, by plant and by patch.
  float ripe=fract(h.y*3.+float(slot)*.382)+.5*(field.g-.5);
  float tile=slot<5?sward[kind*5+slot]:ripe<.44?16.:ripe<.70?17.:ripe<.88?18.:19.;
  if(fract(h.y*7.+float(slot)*.37)>.5)q.x=1.-q.x;
  UV=(vec2(mod(tile,4.),floor(tile*.25))+q)*vec2(.25,.2);
  crop=slot<5?0.:1.;
 }
 if(COLOR.a>.85&&COLOR.a<.95){
  COLOR.rgb=petals[int(clamp((field.r-.5)*1.7+.5+.5*(h.z-.5),0.,.999)*4.)]*(.55+.5*COLOR.g);
 }
 // A little higher in places.
 float height=max(VERTEX.y,0.);
 VERTEX.y+=height*(stature-1.+.07*smoothstep(.36,.66,field.a)+.02*h.z);
 float bend=height*height;
 // Growth on paths is a tall clump pressed low. Draw it together, or it stands as
 // a hollow ring of dark roots.
 float squat=1.-smoothstep(.22,.62,length(MODEL_MATRIX[1].xyz)/length(MODEL_MATRIX[0].xyz));
 VERTEX.xz*=1.-.5*squat;
 // Each clump leans its own way, and rank patches lie over together. Under snow
 // the tips bow further.
 vec2 lean=(h.xy-.5)*(.24+.14*snow)+(field.rg-.5)*.62*smoothstep(.46,.72,field.b);
 // Gusts cross the field as waves; stems lean with them and quiver.
 vec3 w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 float gust=swell(root);
 float quiver=sin(7.*flutter+dot(w,vec3(9.,4.,7.)));
 vec2 wind=(gale.xy*(.10+.30*gust+.04*quiver)+vec2(-gale.y,gale.x)*.04*quiver)*motion;
 vec2 push=(lean+wind)*bend;
 VERTEX.xz+=transpose(mat2(MODEL_MATRIX[0].xz,MODEL_MATRIX[2].xz))*push;
 VERTEX.y-=.35*dot(wind,wind)*bend;
 float warmth=clamp((.30-.30*shade)*(1.3-lush)+1.15*(field.g-.5)+.30*(h.y-.5),0.,1.);
 // From cool blue-green over olive to russet, in drifts and from clump to clump,
 // and light or dark on top of that.
 float hue=clamp(.5+1.35*(field.r-.5)+.52*(h.z-.5),0.,1.);
 vec3 dye=mix(mix(vec3(.74,.94,.88),vec3(.93,1.03,.76),smoothstep(0.,.5,hue)),vec3(1.16,.99,.76),smoothstep(.55,1.,hue));
 dye*=.90+.40*(field.a-.5)+.34*(h.x-.5);
 // The crop keeps its own greens and yellows, with only a breath of the field's.
 dye=mix(dye,vec3(.97,.98,.94)*(.92+.16*h.x),crop*.72);
 warmth*=1.-.75*crop;
 coat=vec4(dye,warmth);
 // Light reaches the foot of short growth.
 site=vec4(shade,mix(height,.38+.55*height,squat*.85),solid,detail);
 if(preview){VERTEX.y*=mix(.19,1.,smoothstep(2.5,4.4,length(w.xz-vec2(0.,1.2))));}
 if(lane>0.){
  vec2 run=lane_b.xz-lane_a.xz;
  vec2 to=root-lane_a.xz;
  float off=length(to-run*clamp(dot(to,run)/max(dot(run,run),.0001),0.,1.));
  VERTEX.y*=mix(1.,.24,1.-smoothstep(lane*.6,lane*1.25,off));
 }
 // Crests catch the light, which shows the gust running on.
 NORMAL=normalize(vec3(.72*NORMAL.x,1.,.72*NORMAL.z)+vec3(push.x,0.,push.y)*.5);
}
void fragment(){
 vec3 dye=coat.rgb;
 float shade=site.x,lift=site.y,solid=site.z,detail=site.w,warmth=coat.a;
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
 float upper=smoothstep(.12,.95,lift);
 // Light fades towards the base of the sward, and the tips are bleached.
 float buried=lift>.02?mix(.30,1.,smoothstep(.0,.66,lift)):.82;
 if(solid<1.5){
  base*=dye*1.22;
  base=mix(base,meadow_colour(base,shade,warmth),lift>.05?.35+.45*upper:.25);
  base=mix(base,vec3(dot(base,vec3(.34,.56,.10)))*vec3(1.10,1.03,.74),.06+.12*upper);
  base*=mix(.82,1.06,upper);
 }else base*=clamp(.35+.62*dye.g,.6,1.05)*mix(.60,1.10,smoothstep(0.,.8,UV.y))*(1.-.22*(1.-smoothstep(.0,.16,abs(UV.x-.5))));
 base*=1.-rain*.22;
 ALBEDO=base*mix(.50,1.,buried);
 if(snow>0.){
  float rime=.12+1.3*warmth;
  // Dry winter grass, as tall and as close as in summer, with rime on top.
  float l=dot(ALBEDO,vec3(.30,.59,.11));
  vec3 straw=l*mix(vec3(1.14,.84,.52),vec3(.90,.78,.62),clamp(.5*shade+.8*(rime-.4),0.,1.))*mix(vec3(1.),dye,.55);
  float frost=smoothstep(.16,.92,lift)*clamp(.16+.55*rime,.08,.74)*(1.-.62*shade);
  ALBEDO=mix(mix(ALBEDO,straw,.86*snow),snow_tone(.4),frost*snow);
 }
 AO=buried*(1.-.36*shade);
 AO_LIGHT_AFFECT=.42;
 ROUGHNESS=.74-.30*rain;
 SPECULAR=.06+.07*rain;
 // Sun behind a blade shines through its thin upper part.
 BACKLIGHT=ALBEDO*mix(vec3(.82,.86,.46),vec3(.42),snow)*mix(.62,1.05,upper);
}
