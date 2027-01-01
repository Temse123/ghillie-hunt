shader_type spatial;
// Dust, powder snow, smoke and spray. The whole flight of each puff follows from
// numbers set once when it starts, so it costs the processor nothing afterwards.
// Column x: speed. Column y: speed it settles to, from wind and weight. Column z:
// birth, life, drag. Custom: first size, last size, turn, kind (0 dust, 1 spray).
render_mode depth_draw_never,cull_disabled,shadows_disabled,skip_vertex_transform,diffuse_lambert_wrap,specular_disabled;
uniform sampler2D billow:repeat_enable,filter_linear_mipmap;
uniform sampler2D depths:hint_depth_texture,repeat_disable,filter_nearest;
uniform float now=0.;
varying flat vec4 look;
varying flat vec4 dye;
void vertex(){
 vec3 speed=MODEL_MATRIX[0].xyz,settle=MODEL_MATRIX[1].xyz,times=MODEL_MATRIX[2].xyz;
 float age=now-times.x;
 float life=max(times.y,.01);
 float t=age/life;
 dye=COLOR;
 if(age<0.||t>=1.){look=vec4(0.);VERTEX=vec3(0.);}
 else{
  float pull=(1.-exp(-times.z*age))/times.z;
  vec3 at=MODEL_MATRIX[3].xyz+speed*pull+settle*(age-pull);
  // Bursts open fast, then only drift apart.
  float size=mix(INSTANCE_CUSTOM.x,INSTANCE_CUSTOM.y,1.-pow(1.-t,2.6));
  float a=INSTANCE_CUSTOM.z*6.283+age*(fract(INSTANCE_CUSTOM.z*7.)-.5)*.9;
  vec2 q=mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)))*(VERTEX.xy*size);
  look=vec4(t,INSTANCE_CUSTOM.z,INSTANCE_CUSTOM.w,size);
  VERTEX=(VIEW_MATRIX*vec4(at,1.)).xyz+vec3(q,0.);
 }
 // Lit like a cloud: mostly from above, a little round toward the eye.
 NORMAL=normalize((VIEW_MATRIX*vec4(0.,1.,0.,0.)).xyz*1.1+vec3(VERTEX.xy*0.,.7));
}
void fragment(){
 float t=look.x;
 vec2 q=UV*2.-1.;
 float r=length(q);
 float wisp=texture(billow,UV*mix(.55,.75,look.z)+vec2(look.y*5.3,look.y*3.1+t*.05)).r;
 float fine=texture(billow,UV*1.9-look.y*4.1).r;
 float body=wisp*.68+fine*.32;
 // The edge is eaten away first, so a puff thins into rags and not into a disc.
 float hold=1.-smoothstep(mix(.20,.0,look.z),1.,r+(.55-body)*mix(1.5,1.15,look.z)+t*.30);
 float alpha=dye.a*hold*pow(1.-t,1.5)*smoothstep(0.,.035,t+.012);
 vec4 s=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,textureLod(depths,SCREEN_UV,0.).r,1.);
 alpha*=smoothstep(0.,look.w*.45+.02,VERTEX.z-s.z/s.w)*smoothstep(.12,.6,-VERTEX.z);
 if(alpha<.004){discard;}
 ALBEDO=dye.rgb*mix(.72,1.12,body);
 BACKLIGHT=dye.rgb*.22;
 ROUGHNESS=1.;
 ALPHA=clamp(alpha,0.,1.);
}
