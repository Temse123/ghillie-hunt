shader_type sky;
#include "res://shaders/snow.gdshaderinc"
uniform vec3 sunlight=vec3(.35,.6,-.7);
// How much of the sky the clouds take: 0 clear, 1 one closed grey sheet.
uniform float cover=.3;
uniform float clouds=1.;
uniform vec2 drift=vec2(.0016,.0007);
uniform sampler2D billow:repeat_enable,filter_linear_mipmap;
float hash(vec2 v){return fract(sin(dot(v,vec2(41.13,73.71)))*8431.731);}
float heap(vec2 p){
	float n=texture(billow,p).r*.62+texture(billow,p*2.7+.31).r*.25;
	return n+(clouds>1.5?texture(billow,p*7.3+.17).r*.13:.065);
}
void sky(){
	vec3 ray=EYEDIR;
	float h=max(0.,ray.y);
	float day=smoothstep(-.16,.16,sunlight.y);
	float low=1.-smoothstep(.0,.36,abs(sunlight.y));
	float along=dot(ray,sunlight);
	float sun=max(0.,along);
	float moon=max(0.,-along);
	// Clear air: pale and thick at the horizon, deep overhead, and warm only on
	// the side of a low sun. The far side keeps the cool band of the earth's shadow.
	vec3 horizon=mix(vec3(.034,.046,.070),vec3(.47,.58,.67),day);
	vec3 top=mix(vec3(.009,.015,.031),vec3(.085,.215,.41),day);
	vec3 ember=mix(vec3(.50,.44,.47),vec3(1.02,.53,.27),smoothstep(-.25,.95,along));
	horizon=mix(horizon,ember*mix(.42,1.,day),low*(.40+.45*sun));
	top=mix(top,vec3(dot(top,vec3(.3,.5,.2)))*vec3(.96,1.04,1.16),.40*snow);
	vec3 col=mix(horizon,top,pow(h,.46));
	col+=vec3(1.,.60,.27)*(pow(sun,4.)*.15*low+pow(sun,40.)*.10+pow(sun,1600.)*.40)*day*(1.-.9*cover);
	// Stars hold still and fade into the haze. The moon is a lit disc with seas.
	if(day<.9&&ray.y>0.){
		vec2 grid=ray.xz/(h+.42)*210.;
		vec2 cell=floor(grid);
		float seed=hash(cell);
		float star=smoothstep(.985,1.,seed)*smoothstep(.34,.05,length(fract(grid)-.5));
		col+=star*vec3(.62,.68,.78)*(.35+.65*hash(cell+7.))*(1.-day)*smoothstep(.05,.30,h);
		vec3 side=normalize(cross(sunlight,vec3(0.,1.,.01)));
		vec2 face=vec2(dot(ray,side),dot(ray,cross(side,sunlight)))/.0105;
		float disc=smoothstep(1.06,.94,length(face))*step(0.,-along);
		float seas=texture(billow,face*.11+.4).r;
		col=mix(col,vec3(1.35,1.38,1.42)*mix(.52,1.,smoothstep(.36,.62,seas)),disc*(1.-day));
		col+=vec3(.30,.37,.48)*(pow(moon,900.)*.30+pow(moon,40.)*.045)*(1.-day);
	}
	col+=smoothstep(.99993,.99996,along)*mix(vec3(2.1,1.62,.98),vec3(1.9,1.05,.38),low)*day;
	// Two samples of the same cloud, one a little toward the sun, tell its lit
	// edge from its grey underside.
	vec2 k=ray.xz/(h+.17)*.105+TIME*drift;
	float body=heap(k);
	float ahead=heap(k+sunlight.xz*.020);
	float edge=mix(.60,.20,cover);
	float thick=smoothstep(edge,edge+mix(.20,.34,cover),body);
	thick=mix(thick,1.,smoothstep(.72,1.,cover));
	thick*=mix(smoothstep(.0,.16,h),1.,smoothstep(.6,1.,cover));
	float lit=clamp(.55+(body-ahead)*4.6,0.,1.);
	float deep=smoothstep(edge+.06,edge+.40,body);
	vec3 bright=mix(vec3(.048,.056,.074),vec3(.80,.81,.81),day);
	bright=mix(bright,mix(vec3(.62,.50,.50),vec3(.98,.63,.42),smoothstep(-.1,.9,along))*mix(.16,1.,day),low*.80);
	vec3 dark=mix(vec3(.018,.023,.036),vec3(.47,.51,.56),day);
	vec3 cloud=mix(dark,bright,clamp(lit*(1.-.62*deep)+.12,0.,1.));
	// Under a closed sheet the light is even, a little brighter overhead.
	vec3 sheet=mix(vec3(.022,.028,.040),vec3(.545,.575,.585),day)*(.80+.24*h+.34*(body-.45));
	// and it goes early, because no low sun gets in under it.
	sheet*=mix(1.,mix(1.,.50,low),day);
	cloud=mix(cloud,sheet,smoothstep(.55,1.,cover));
	cloud+=vec3(1.,.8,.58)*pow(sun,24.)*.10*(1.-deep)*day*(1.-cover);
	col=mix(col,cloud,thick*.96);
	col=mix(col,mix(horizon,sheet,smoothstep(.55,1.,cover)),smoothstep(.10,.0,h)*.75);
	// The light that comes back up from the ground: dark earth or bright snow.
	vec3 earth=mix(vec3(.020,.024,.028),mix(vec3(.17,.17,.13),vec3(.50,.54,.60),snow),day);
	COLOR=mix(col,earth,smoothstep(.0,-.12,ray.y));
}
