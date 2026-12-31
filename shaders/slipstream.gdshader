shader_type spatial;
// Bends the view slightly behind the slow-motion bullet, like hot air.
render_mode unshaded,cull_disabled,shadows_disabled,depth_draw_never;
uniform sampler2D frame:hint_screen_texture,filter_linear,repeat_disable;
void fragment(){
	float rim=1.-abs(dot(normalize(NORMAL),normalize(VIEW)));
	float back=UV.y;
	float ring=sin(back*46.-TIME*9.)*.5+.5;
	float fade=smoothstep(0.,.05,back)*pow(1.-back,1.6);
	float power=fade*(.35+.65*rim)*(.45+.55*ring);
	vec2 push=NORMAL.xy*.0035*power;
	ALBEDO=texture(frame,SCREEN_UV+push).rgb*(1.+.05*power);
	ALPHA=clamp(fade*3.,0.,1.);
}
