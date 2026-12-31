shader_type spatial;
render_mode unshaded,cull_front,depth_draw_never,shadows_disabled;
// The surface as a hunter lying in the water sees it from just below. It stays
// clear enough to look out through, on every quality preset.
uniform sampler2D scene:hint_screen_texture,repeat_disable,filter_linear;
uniform sampler2D ripple:hint_normal,filter_linear_mipmap,repeat_enable;
varying vec3 w;
void vertex(){w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
 vec2 a=texture(ripple,w.xz*.23+vec2(0.,TIME*.09)).rg*2.-1.;
 vec2 b=texture(ripple,w.xz*.61+vec2(.3,TIME*.17)).rg*2.-1.;
 vec2 g=a*.6+b*.4;
 float dist=length(VERTEX);
 vec2 uv=clamp(SCREEN_UV+g*.022*smoothstep(0.,.5,dist)/(1.+dist*.25),vec2(.001),vec2(.999));
 float slant=1.-abs(dot(normalize(VERTEX),normalize(mat3(VIEW_MATRIX)*vec3(0.,1.,0.))));
 vec3 tint=mix(vec3(.90,.97,.93),vec3(.70,.86,.79),slant*slant);
 ALBEDO=textureLod(scene,uv,0.).rgb*tint*(1.+.10*g.y);
}
