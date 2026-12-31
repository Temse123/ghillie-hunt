shader_type sky;
#include "res://shaders/snow.gdshaderinc"
uniform vec3 sunlight=vec3(.35,.6,-.7);
uniform float wet=0.;
uniform float clouds=1.;
float hash(vec2 v){return fract(sin(dot(v,vec2(41.13,73.71)))*8431.731);}
float bank(vec2 p){
	vec2 cell=floor(p),q=fract(p);
	q=q*q*(3.-2.*q);
	return mix(mix(hash(cell),hash(cell+vec2(1,0)),q.x),mix(hash(cell+vec2(0,1)),hash(cell+1.),q.x),q.y);
}
void sky(){
	vec3 ray=EYEDIR;
	float h=max(0.,ray.y);
	float day=smoothstep(-.16,.16,sunlight.y);
	float dusk=1.-smoothstep(.0,.32,abs(sunlight.y));
	float sun=max(0.,dot(ray,sunlight));
	float moon=max(0.,dot(ray,-sunlight));
	vec3 horizon=mix(vec3(.019,.034,.071),vec3(.65,.78,.82),day);
	horizon=mix(horizon,vec3(.98,.38,.117),dusk*(.28+.67*sun));
	vec3 top=mix(vec3(.005,.012,.031),vec3(.065,.269,.54),day);
	top=mix(top,vec3(dot(top,vec3(.3,.5,.2)))*vec3(.94,1.05,1.22),.34*snow);
	vec3 col=mix(horizon,top,pow(h,.54));
	vec2 k=ray.xz/(h+.086)*2.66+TIME*.004;
	float f=bank(k)*.59+bank(k*2.3)*.23+bank(k*4.1)*.17;
	if(clouds>1.5){ f+=.07*bank(k*10.); }
	if(clouds>2.5){ f+=.038*bank(k*24.); }
	float over=smoothstep(.48-.13*wet-.07*snow-.12*wet*snow,.74-.105*wet-.05*snow-.14*wet*snow,f)*smoothstep(.018,.26,h);
	vec3 mist=mix(vec3(.04,.051,.089),vec3(.89,.9,.91),day);
	col+=vec3(1.,.64,.29)*(pow(sun,14.)*.20+pow(sun,240.)*1.1)*day;
	col+=smoothstep(.99976,.99981,sun)*vec3(5.,3.8,2.6)*day;
	float stars=hash(floor((ray.xz/(h+.31))*460.));
	col+=(smoothstep(.9987,1.,stars)*.73+smoothstep(.99978,.99982,moon)+pow(moon,330.)*.16)*(1.-day)*smoothstep(.04,.15,h);
	col=mix(col,mist*(1.15-f*.34-wet*.37),over);
	COLOR=col;
}
