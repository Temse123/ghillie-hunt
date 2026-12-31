// A single travelling gust animates the field and the loose ends of the suit.
float field_gust(vec2 p,float time){
 return sin(dot(p,vec2(.71,.38))+time*1.76)+.42*sin(p.y*1.98-time*2.8)+.23*sin(dot(p,vec2(4.1,2.8))+time*3.7);
}
