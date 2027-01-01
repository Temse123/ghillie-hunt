// The wind as every plant and suit feels it. foliage.gd feeds it from the wind that
// carries the bullets, so what bends in the field is what will bend a shot.
// xy: heading in the world's x and z, as long as the wind is strong, 0 to 1.
// zw: how far the gusts have travelled, in metres.
uniform vec4 gale=vec4(.24,.10,0.,0.);
// An angle that turns faster in stronger wind. Whole multiples of it never jump.
uniform float flutter=0.;
// Gusts crossing the field as broad, uneven waves, 0 in a lull to 1 at a crest.
float swell(vec2 p){
 vec2 q=p-gale.zw;
 float a=sin(dot(q,vec2(.31,.17))+1.1*sin(dot(q,vec2(-.13,.21))));
 return .5+.30*a+.20*sin(dot(q,vec2(-.34,.59))+1.4*a);
}
// Signed sway for loose ends. `time` stays for the shaders that already pass it.
float field_gust(vec2 p,float time){
 return (2.4*swell(p)-1.+.34*sin(5.*flutter+dot(p,vec2(4.1,2.8))))*length(gale.xy)*2.4;
}
