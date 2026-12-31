// One switch for the whole map: 0 in summer, 1 in snow. Suits and rifles never read it.
global uniform float snow;
// Bright, but below the point where noon would burn it out.
vec3 snow_tone(float grain){return vec3(.40,.445,.51)*(.80+.34*grain);}
