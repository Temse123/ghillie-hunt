// Sample at plant roots to keep neighbouring blades and the humus below
// them in the same colour family. The texture is baked from the actual trees.
uniform sampler2D tree_cover:filter_linear_mipmap,repeat_disable;
uniform float forest_span=138.;
// Keeps open farmland green where the woods would let it dry to straw.
uniform float lush=0.;
float canopy_at(vec2 xz){
 return textureLod(tree_cover,xz/forest_span+.5,1.35).r;
}
float dry_patch(vec2 p,float shade){
 float zone=sin(dot(p,vec2(.43,.28))+.91*sin(p.y*.88));
 float tufts=cos(dot(p,vec2(.79,-.83))+.65*cos(p.x*1.72));
 return smoothstep(.16,.87,.44+.29*zone+.23*tufts-.53*shade)*(1.-lush);
}
vec3 meadow_colour(vec3 base,float shade,float dry){
 vec3 cool=base*vec3(.69,.81,.85);
 vec3 straw=mix(base*vec3(1.13,.91,.88),vec3(.36,.265,.10),.47);
 return mix(mix(base,cool,shade),straw,dry);
}
