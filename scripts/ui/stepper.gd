class_name Stepper
extends Control
# A value with an arrow each side. Click right to go on, left to go back.
const Look=preload("res://scripts/ui/look.gd")
signal item_selected(i:int)
signal touched
var choices:Array=[]
var selected:int=0
var over:bool=false
func setup(items:Array,index:int,width:float=236)->void:
	choices=items
	selected=clampi(index,0,maxi(0,items.size()-1))
	custom_minimum_size=Vector2(width,36)
	size_flags_vertical=Control.SIZE_SHRINK_CENTER
	mouse_filter=Control.MOUSE_FILTER_PASS
	mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	mouse_entered.connect(func():over=true;queue_redraw())
	mouse_exited.connect(func():over=false;queue_redraw())
func select(i:int)->void:
	selected=clampi(i,0,maxi(0,choices.size()-1))
	queue_redraw()
func _gui_input(e:InputEvent)->void:
	if e is InputEventMouseMotion:queue_redraw()
	if !(e is InputEventMouseButton) or !e.pressed or e.button_index!=MOUSE_BUTTON_LEFT or choices.size()<2:return
	accept_event()
	select(posmod(selected+(-1 if e.position.x<size.x*.36 else 1),choices.size()))
	touched.emit()
	item_selected.emit(selected)
func _draw()->void:
	if choices.is_empty():return
	draw_rect(Rect2(Vector2.ZERO,size),Color(1,1,1,.085 if over else .04))
	var mid:=size.y*.5
	var back:=over and get_local_mouse_position().x<size.x*.36
	for side in [-1.,1.]:
		var x:=15. if side<0 else size.x-15.
		var lit:bool=over and back==(side<0)
		draw_polyline(PackedVector2Array([Vector2(x-side*3,mid-5),Vector2(x+side*2.5,mid),Vector2(x-side*3,mid+5)]),Look.ACCENT if lit else Look.DIM,1.7,true)
	var on:bool=choices.size()!=2 or selected==1
	var label:=Look.caps(str(choices[selected]))
	var wide:=minf(size.x-52,Look.HEAD.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x)
	draw_string(Look.HEAD,Look.pixel(self,Vector2((size.x-wide)*.5,mid+6)),label,HORIZONTAL_ALIGNMENT_LEFT,size.x-52,17,Look.TEXT if on else Look.DIM)
	var n:=choices.size()
	var w:=(size.x-2*(n-1))/n
	for i in n:draw_rect(Rect2(i*(w+2),size.y-2,w,2),Look.ACCENT if i==selected and on else Color(1,1,1,.13))
