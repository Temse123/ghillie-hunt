shader_type spatial;
// Clods, splinters, leaves, blades of grass, crumbs of snow and drops of water.
// The same packed flight as puff.gdshader, but each bit tumbles and comes to rest.
// Custom: length, floor below its start, seed, kind: 0 clod, 1 splinter, 2 leaf,
// 3 blade, 4 drop, 5 spark.
render_mode cull_disabled,shadows_disabled,skip_vertex_transform,diffuse_burley;
uniform float now=0.;
varying flat vec4 look;
varying flat vec3 dye;
void vertex(){
 vec3 speed=MODEL_MATRIX[0].xyz,settle=MODEL_MATRIX[1].xyz,times=MODEL_MATRIX[2].xyz;
 float age=now-times.x;
 float t=age/max(times.y,.01);
 float kind=floor(INSTANCE_CUSTOM.w+.5);
 float seed=INSTANCE_CUSTOM.z;
 dye=COLOR.rgb;look=vec4(kind,seed,t,0.);
 vec3 facing=vec3(0.,0.,1.);
 if(age<0.||t>=1.){VERTEX=vec3(0.);}
 else{
  float k=times.z;
  float pull=(1.-exp(-k*age))/k;
  vec3 from=MODEL_MATRIX[3].xyz;
  vec3 at=from+speed*pull+settle*(age-pull);
  float size=INSTANCE_CUSTOM.x*(1.-smoothstep(.86,1.,t));
  float rest=from.y+INSTANCE_CUSTOM.y+size*.12;
  float down=step(at.y,rest);
  at.y=max(at.y,rest);
  vec2 shape=kind==1.?vec2(.13,1.):kind==2.?vec2(.62,1.):kind==3.?vec2(.07,1.):vec2(.85,1.);
  vec3 q;
  if(kind==0.){
   // Lumps look much the same from every side.
   float a=age*(6.+14.*seed)*(1.-down)+seed*30.;
   vec2 p=VERTEX.xy*size*vec2(1.,.72+.28*seed);
   q=vec3(p.x*cos(a)-p.y*sin(a),p.x*sin(a)+p.y*cos(a),0.);
  }else if(kind>=4.){
   // Drops and sparks stretch along their way.
   vec3 way=(VIEW_MATRIX*vec4(speed*exp(-k*age)+settle*(1.-exp(-k*age)),0.)).xyz;
   vec2 line=normalize(way.xy+vec2(1e-4));
   float long=1.+min(length(way.xy)*(kind==5.?.55:.16),kind==5.?6.:2.6);
   vec2 p=VERTEX.xy*size*vec2(1./sqrt(long),long)*(1.-down*.999);
   q=vec3(line.yx*vec2(1.,-1.)*p.x+line*p.y,0.);
  }else{
   float spin=(1.-exp(-age*1.4))*(5.+17.*seed)*(kind==2.?.45:1.)*(1.-down);
   if(kind==2.){at.xz+=vec2(sin(age*3.1+seed*40.),cos(age*2.6+seed*23.))*.10*min(age,1.)*(1.-down);}
   vec3 axis=normalize(vec3(sin(seed*91.),.35,cos(seed*57.)));
   vec3 v=vec3(VERTEX.xy*shape*size,0.);
   if(down>.5){v=vec3(v.x,0.,v.y);spin=0.;axis=vec3(0.,1.,0.);facing=vec3(0.,1.,0.);}
   float a=spin+seed*30.;
   v=v*cos(a)+cross(axis,v)*sin(a)+axis*dot(axis,v)*(1.-cos(a));
   facing=facing*cos(a)+cross(axis,facing)*sin(a)+axis*dot(axis,facing)*(1.-cos(a));
   q=(VIEW_MATRIX*vec4(v,0.)).xyz;
  }
  VERTEX=(VIEW_MATRIX*vec4(at,1.)).xyz+q;
 }
 NORMAL=(VIEW_MATRIX*vec4(normalize(facing+vec3(0.,.55,0.)),0.)).xyz;
}
void fragment(){
 vec2 q=UV*2.-1.;
 float seed=look.y;
 float edge;
 if(look.x==0.){
  // A lump with a few broken corners.
  float a=atan(q.y,q.x);
  edge=length(q)-(.78+.10*sin(a*2.+seed*40.)+.07*sin(a*5.-seed*70.));
 }else if(look.x==2.){edge=abs(q.x)-(1.-q.y*q.y)*.95*(.8+.2*sin(q.y*9.));}
 else if(look.x==3.){edge=abs(q.x)-(1.-.8*abs(q.y));}
 else if(look.x==1.){edge=abs(q.x)-(1.-pow(abs(q.y),3.));}
 else{edge=length(q)-.92;}
 if(edge>0.){discard;}
 ALBEDO=dye*(.78+.34*fract(seed*17.)+.10*q.y);
 if(!FRONT_FACING){NORMAL=-NORMAL;}
 ROUGHNESS=look.x==4.?.12:.92;
 SPECULAR=look.x==4.?.5:.12;
 if(look.x==5.){EMISSION=vec3(3.2,1.35,.32)*pow(max(0.,1.-look.z),2.);}
 if(look.x==2.||look.x==3.){BACKLIGHT=dye*.35;}
}
