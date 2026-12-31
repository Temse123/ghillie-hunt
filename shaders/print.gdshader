shader_type spatial;
render_mode cull_back,depth_draw_never,diffuse_burley,shadows_disabled;
uniform float now=0.;
varying flat vec2 info;
void vertex(){info=INSTANCE_CUSTOM.xy;}
void fragment(){
 vec2 q=UV*2.-1.;
 // A boot sole, or the wide furrow of somebody crawling.
 float sole=length(vec2(q.x*(1.15-.25*q.y),q.y));
 float shape=1.-smoothstep(mix(.62,.35,info.y),1.,sole);
 float age=clamp((now-info.x)/55.,0.,1.);
 ALBEDO=vec3(.085,.105,.14);
 ROUGHNESS=.9;SPECULAR=.05;
 ALPHA=shape*mix(.78,.50,info.y)*(1.-age*age);
}
