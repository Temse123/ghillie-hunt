shader_type canvas_item;
render_mode unshaded;
uniform sampler2D frame:hint_screen_texture,filter_linear;
uniform vec2 blur=vec2(0.);
uniform float edge=.16;
uniform float grain=0.;
uniform float shift=0.;
void fragment(){
	vec2 uv=SCREEN_UV;vec2 d=uv-.5;
	vec3 col=texture(frame,uv).rgb;
	if(dot(blur,blur)>.0000004){
		col=col*.28+(texture(frame,uv+blur).rgb+texture(frame,uv-blur).rgb)*.13+
			(texture(frame,uv+blur*.5).rgb+texture(frame,uv-blur*.5).rgb)*.23;
	}
	if(shift>0.){col.r=texture(frame,uv+shift*d).r;col.b=texture(frame,uv-shift*d).b;}
	float luma=dot(col,vec3(.2126,.7152,.0722));
 vec3 grade=mix(vec3(.965,1.0,1.046),vec3(1.044,1.012,.966),smoothstep(.19,.85,luma));
 col=mix(col,vec3(luma),.046)*grade;
 col*=1.-edge*smoothstep(.12,.53,dot(d,d));
	col+=grain*(fract(sin(dot(FRAGCOORD.xy+TIME,vec2(16.561,5.19)))*5141.31)-.5);
	COLOR=vec4(col,1.);
}
