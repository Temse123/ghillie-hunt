class_name Swatch
extends Button
# A patch of the actual suit colours, laid like leaves.
const K=preload("res://resources/kit.gd")
const Look=preload("res://scripts/ui/look.gd")
var suit:int=0
var chosen:bool=false
func setup(i:int,on:bool)->void:
	suit=i;chosen=on
	clip_contents=true
	focus_mode=Control.FOCUS_NONE
	mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	for state in ["normal","hover","pressed","focus","disabled"]:add_theme_stylebox_override(state,StyleBoxEmpty.new())
	mouse_entered.connect(queue_redraw);mouse_exited.connect(queue_redraw)
func _draw()->void:
	draw_rect(Rect2(Vector2.ZERO,size),K.tint(suit,1).darkened(.35))
	var rng:=RandomNumberGenerator.new()
	rng.seed=suit*71+5
	if K.strand(suit):
		for j in 64:
			var p:=Vector2(rng.randf_range(-6,size.x+6),rng.randf_range(-24,size.y*.72))
			var line:=PackedVector2Array()
			var lean:=rng.randf_range(-.35,.35);var beat:=rng.randf_range(.16,.3);var start:=rng.randf()*TAU
			for q in 9:line.append(p+Vector2(q*4.*lean+sin(q*4.*beat+start)*2.6,q*4.))
			var tone:=Color(K.ACCENT[suit-K.STRANDS]) if j%5==0 else K.tint(suit,rng.randi_range(1,4))
			draw_polyline(line,tone.darkened(.45),3.2,true)
			draw_polyline(line,tone.darkened(.30*(1.-j/64.)),1.8,true)
	else:for j in 150:
		var p:=Vector2(rng.randf()*size.x,rng.randf()*size.y)
		var v:=Vector2.from_angle(rng.randf_range(-.6,.9)+PI*.4)*rng.randf_range(7,15)
		var n:=v.orthogonal().normalized()*rng.randf_range(1.6,3.2)
		draw_colored_polygon(PackedVector2Array([p-v*.5,p+n,p+v*.5,p-n]),K.tint(suit,j).darkened(rng.randf()*.35))
	if !chosen and !is_hovered():draw_rect(Rect2(Vector2.ZERO,size),Color(0,0,0,.28))
	if chosen or is_hovered():draw_rect(Rect2(Vector2.ONE,size-Vector2.ONE*2),Look.ACCENT if chosen else Color(1,1,1,.6),false,2)
