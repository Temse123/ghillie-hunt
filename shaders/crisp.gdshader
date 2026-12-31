shader_type canvas_item;
// Puts text on whole screen pixels. The interface is designed at 864 lines and
// scaled to the window, which otherwise leaves edges between two pixels.
// Each line moves sideways as one piece, so the letter spacing stays even.
void vertex(){
 mat4 view=CANVAS_MATRIX*MODEL_MATRIX;
 vec2 at=(view*vec4(VERTEX,0.,1.)).xy;
 float left=(view*vec4(0.,0.,0.,1.)).x;
 vec2 move=vec2(floor(left+.49)-left,floor(at.y+.49)-at.y);
 VERTEX+=(inverse(view)*vec4(move,0.,0.)).xy;
}
