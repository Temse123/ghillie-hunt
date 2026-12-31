shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never;
varying float fade;
void vertex(){
 vec3 origin=MODEL_MATRIX[3].xyz;
 vec3 right=INV_VIEW_MATRIX[0].xyz;
 vec3 up=INV_VIEW_MATRIX[1].xyz;
 float d=distance(CAMERA_POSITION_WORLD,origin);
 fade=smoothstep(1.1,2.4,d)*(1.-smoothstep(6.,10.,d));
 vec3 p=origin+right*VERTEX.x*length(MODEL_MATRIX[0].xyz)+up*VERTEX.y*length(MODEL_MATRIX[1].xyz);
 POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(p,1.);
}
void fragment(){
 float radial=1.-smoothstep(.04,.5,distance(UV,vec2(.5)));
 ALBEDO=vec3(.73,.59,.37);
 ALPHA=fade*radial*clamp(COLOR.a,0.,1.)*.50;
}
