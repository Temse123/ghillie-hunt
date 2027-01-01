shader_type canvas_item;
render_mode unshaded;
uniform sampler2D frame:hint_screen_texture,filter_linear;
uniform vec2 blur=vec2(0.);
uniform float edge=.16;
uniform float grain=0.;
uniform float shift=0.;
// 0 by day, 1 at night. Eyes lose colour in the dark, reds first.
uniform float dark=0.;
void fragment(){
	vec2 uv=SCREEN_UV;vec2 d=uv-.5;
	vec3 col=texture(frame,uv).rgb;
	if(dot(blur,blur)>.0000004){
		col=col*.28+(texture(frame,uv+blur).rgb+texture(frame,uv-blur).rgb)*.13+
			(texture(frame,uv+blur*.5).rgb+texture(frame,uv-blur*.5).rgb)*.23;
	}
	if(shift>0.){col.r=texture(frame,uv+shift*d).r;col.b=texture(frame,uv-shift*d).b;}
	float luma=dot(col,vec3(.2126,.7152,.0722));
 // A lens set a touch crisper: fine and middling detail stand out a little. The
 // same on every preset and size of screen, and held short of any bright rim.
 vec2 px=vec2(SCREEN_PIXEL_SIZE.x/SCREEN_PIXEL_SIZE.y,1.)*.00078;
 vec3 near=texture(frame,uv+vec2(px.x,px.y)).rgb+texture(frame,uv+vec2(-px.x,px.y)).rgb+texture(frame,uv+vec2(px.x,-px.y)).rgb+texture(frame,uv-px).rgb;
 vec2 wd=px*5.5;
 vec3 wide=texture(frame,uv+vec2(wd.x,0.)).rgb+texture(frame,uv-vec2(wd.x,0.)).rgb+texture(frame,uv+vec2(0.,wd.y)).rgb+texture(frame,uv-vec2(0.,wd.y)).rgb;
 float fine=luma-dot(near,vec3(.2126,.7152,.0722))*.25;
 float body=luma-dot(wide,vec3(.2126,.7152,.0722))*.25;
 float lift=clamp(fine*.28,-.022,.022)+clamp(body*.16,-.022,.022)*(1.-.7*dark);
 // Middle tones carry the light that the highlights gave up.
 lift+=.27*luma*(1.-luma)*(1.-luma)*(1.-.8*dark);
 col*=clamp(1.+lift/max(luma,.02),.6,1.6);
 luma=max(0.,luma+lift);
 // Shadows a touch cool, lights neutral, and strong greens and yellows held back.
 vec3 grade=mix(vec3(.975,1.,1.030),vec3(1.012,1.003,.985),smoothstep(.19,.85,luma));
 float most=max(col.r,max(col.g,col.b));
 float strong=(most-min(col.r,min(col.g,col.b)))/max(most,.001);
 col=mix(col,vec3(luma),.06+.17*smoothstep(.35,.85,strong))*grade;
 if(dark>0.){
  float rods=dot(col,vec3(.10,.55,.35));
  col=mix(col,rods*vec3(.84,.98,1.14),dark*.52*(1.-smoothstep(.35,.7,luma))*(1.-.8*smoothstep(.02,.16,col.r-col.b)));
 }
 col*=1.-edge*smoothstep(.12,.53,dot(d,d));
	col+=grain*(fract(sin(dot(FRAGCOORD.xy+TIME,vec2(16.561,5.19)))*5141.31)-.5);
	COLOR=vec4(col,1.);
}
