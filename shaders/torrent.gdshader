shader_type spatial;
render_mode cull_disabled,depth_draw_never,diffuse_burley,specular_schlick_ggx;
// Falling water. UV is metres across and metres fallen; UV2.x is the whole drop
// and UV2.y tells the main sheet (0) from the loose water in front of it (1).
uniform sampler2D noise:filter_linear_mipmap,repeat_enable;
uniform sampler2D depths:hint_depth_texture,repeat_disable,filter_nearest;
float band(vec2 p){return clamp((texture(noise,p).r-.5)*2.1+.5,0.,1.);}
void fragment(){
 float v=max(UV.y-5.,0.);
 float brook=1.-smoothstep(4.2,5.6,UV.y);
 float low=v/max(UV2.x-5.,1.);
 float loose=UV2.y;
 // Seconds since the brink. Scrolling this makes the water gather speed, and
 // stretches each clump as it falls.
 float fell=sqrt(v*.204+.02)+UV.y*.012;
 float t=TIME+loose*3.7;
 float x=UV.x+.10*(band(vec2(UV.x*.05+loose*.4,fell*.10-t*.07))-.5);
 float threads=band(vec2(x*.60+loose*.31,(fell-t)*.085));
 float strands=band(vec2(x*1.45+.37,(fell-t*1.04)*.17));
 float beads=band(vec2(x*1.9+.11,(fell-t*.97)*.62));
 float surge=band(vec2(x*.11+.6,(fell-t)*.34+.2));
 float mass=threads*.34+strands*.27+beads*.17+surge*.22;
 // Whole near the brink, torn into clumps and fine spray further down.
 float torn=smoothstep(.05,.85,low);
 float cover=smoothstep(mix(.12,.34,torn)+.18*loose,mix(.42,.62,torn)+.18*loose,mass+.10*(1.-smoothstep(0.,1.5,abs(UV.x))));
 float half_width=mix(1.35,1.95,low)+.55*(surge-.5);
 float edge=1.-smoothstep(half_width-.75,half_width+.25,abs(UV.x)+.7*(strands-.5));
 float white=clamp(smoothstep(.28,.70,mass)*mix(.55,1.,torn)+.25*torn,0.,1.);
 vec3 glassy=vec3(.10,.135,.125);
 ALBEDO=mix(glassy,vec3(.50,.545,.55),white*(1.-.75*brook))*mix(.70,1.,beads);
 // Melt into the mist and pool instead of cutting a line across them.
 vec4 s=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,textureLod(depths,SCREEN_UV,0.).r,1.);
 float touch=smoothstep(0.,.35,VERTEX.z-s.z/s.w);
 float alpha=edge*mix(cover*mix(.93,.80,torn),.72,brook)*smoothstep(0.,2.,UV.y)*touch;
 ALPHA=clamp(alpha*mix(1.,.55*smoothstep(.10,.4,low),loose),0.,1.);
 ROUGHNESS=mix(.10,.62,white);
 SPECULAR=.35;
 BACKLIGHT=vec3(.13,.15,.15)*white;
 vec3 side=normalize(cross(NORMAL,VIEW_MATRIX[1].xyz)+vec3(1e-5));
 NORMAL=normalize(NORMAL+side*(strands-threads)*.9+VIEW_MATRIX[1].xyz*(beads-.5)*.5);
}
