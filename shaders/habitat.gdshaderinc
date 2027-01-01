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
 float zone=sin(dot(p,vec2(.21,.13))+1.4*sin(p.y*.17));
 float tufts=cos(dot(p,vec2(.61,-.53))+.9*cos(p.x*.67));
 return smoothstep(.20,1.,.44+.31*zone+.19*tufts-.53*shade)*(1.-lush);
}
vec3 meadow_colour(vec3 base,float shade,float dry){
 vec3 cool=base*vec3(.72,.83,.85);
 vec3 straw=mix(base*vec3(1.16,.98,.86),vec3(.27,.218,.118),.42);
 return mix(mix(base,cool,shade),straw,dry);
}
