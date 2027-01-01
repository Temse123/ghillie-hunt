// Included by canopy and bark alike, so leaves, twigs and trunk always agree.
// Three numbers from where a plant stands: the same on every machine.
vec3 chance(vec2 p){
 vec3 q=fract(vec3(p.xyx)*vec3(7.3201,7.3130,6.9083));
 q+=dot(q,q.yxz+33.33);
 return fract((q.xxy+q.yzz)*q.zyx);
}
// Each tree grows its own way: a broad or narrow, high or low, leaning crown.
// Below head height nothing changes and the trunk stays within its collider.
vec3 habit(vec3 v,vec2 root){
 vec3 h=chance(root)-.5;
 float up=max(v.y-2.7,0.);
 float crown=smoothstep(0.,1.2,up)*smoothstep(.38,1.2,length(v.xz));
 v.xz*=1.+crown*clamp(.40*h.x+.055*h.y*(v.y-6.),-.24,.26);
 v.y+=up*.26*h.z;
 v.xz+=h.yx*.0056*up*up;
 return v;
}
// World-space sway of trunk and boughs, for a point of the tree as it was modelled.
vec3 sway(vec3 v,vec2 root){
 float t=clamp(v.y*.105,0.,1.);
 float gust=swell(root);
 float phase=dot(root,vec2(1.7,2.3));
 vec2 side=vec2(-gale.y,gale.x);
 // The trunk gives with the gust and swings back, a little across it as well.
 vec2 bole=t*t*(gale.xy*(.17*gust+.045*sin(2.*flutter+phase))+side*.035*sin(flutter+phase*1.3));
 // Boughs ride up and down, each in its own time, the outer ends most.
 float bough=smoothstep(.45,2.4,length(v.xz))*smoothstep(1.2,3.,v.y);
 float beat=sin(3.*flutter+phase+dot(v,vec3(.9,.8,1.3)));
 bole+=gale.xy*bough*.09*(gust+.5*beat);
 return vec3(bole.x,bough*.075*length(gale.xy)*(beat-.35*gust),bole.y);
}
