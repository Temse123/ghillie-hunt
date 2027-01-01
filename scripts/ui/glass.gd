class_name FieldGlass
extends Control
# Binoculars with a rangefinder, and the spots a team marks for itself. Nothing
# here points anybody out: the reading is the distance to whatever is under the
# mark, and cover stops the beam just as it stops the eye.
const Look=preload("res://scripts/ui/look.gd")
const Scope=preload("res://scripts/ui/scope.gd")
const R=preload("res://resources/rules.gd")
const POWER=8.
const FAR=900.
# Seconds a reading stays on the scope.
const KEEP=25.
const MARK_LIFE=20.
# How far the leaves of each plant reach from its stem, as in `land.cover`.
const LEAVES=[.95,1.9,.8,.8,1.]
var game
var reading:Dictionary={}
var marks:Array=[]
var mask:=ColorRect.new()
var flash:=0.

func setup(g)->void:
	game=g;mouse_filter=MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mask.mouse_filter=MOUSE_FILTER_IGNORE;mask.show_behind_parent=true
	add_child(mask);mask.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var m:=ShaderMaterial.new();m.shader=Shader.new()
	m.shader.code="""shader_type canvas_item;
uniform vec2 extent=vec2(1440.,864.);
uniform vec2 eye=vec2(0.);
float rim(vec2 p,float r){
 // Two barrels, merged the way the eyes merge them.
 float w=min(r*.56,max(0.,extent.x*.5-r)*.8);
 return min(length(p-vec2(w,0.)),length(p+vec2(w,0.)))/r;
}
void fragment(){
 vec2 p=(UV-.5)*extent;
 float r=min(extent.x*.94,extent.y)*.485;
 float d=rim(p,r);
 float slip=rim(p-eye*r,r*1.02);
 float a=smoothstep(.985,1.,d);
 a=max(a,smoothstep(.80,1.02,slip)*.92);
 COLOR=vec4(vec3(.004,.006,.006),a);
}"""
	mask.material=m;mask.hide()

func clear()->void:reading={};marks.clear()

# Metres to whatever the beam meets first. Leaves count, so a hunter behind a
# bush, or lying in the grass, reads as the bush or the ground.
static func measure(land,space:PhysicsDirectSpaceState3D,from:Vector3,line:Vector3,own:RID)->Dictionary:
	var ray:=PhysicsRayQueryParameters3D.create(from,from+line*FAR,3,[own])
	var hit:=space.intersect_ray(ray)
	while !hit.is_empty() and hit.collider is CharacterBody3D and hit.collider.posture>1.4:
		ray.exclude=ray.exclude+[hit.rid]
		hit=space.intersect_ray(ray)
	var best:float=from.distance_to(hit.position) if !hit.is_empty() else FAR
	var flat:=Vector2(line.x,line.z)
	if flat.length()>.05:
		for item in land.cover:
			var kind:=int(item.y)
			var to:=Vector2(item.x-from.x,item.z-from.z)
			var along:=to.dot(flat)/flat.length_squared()
			if along<1.:continue
			var off:=(flat*along-to).length()
			var reach:float=LEAVES[clampi(kind,0,4)]*(.9 if kind==3 else .4)
			if off>reach:continue
			var near:=maxf(1.,along-sqrt(reach*reach-off*off))
			if near>best:continue
			var y:float=from.y+line.y*along-land.floor_at(item.x,item.z)
			if y<0. or y>(1.7 if kind==3 else 1.2):continue
			best=minf(best,near)
	if best>=FAR:return {}
	return {"metres":best,"age":0.,"pos":from+line*best}

func look(p)->Dictionary:
	if !game.field:return {}
	return measure(game.field,p.get_world_3d().direct_space_state,game.cam.global_position,-game.cam.global_basis.z,p.get_rid())
func find_range(p)->void:
	var seen:=look(p)
	flash=.35
	if seen.is_empty():reading={}
	else:reading=seen
	game.sound.ui("range")
func spot(p)->void:
	var seen:=look(p)
	if seen.is_empty():return
	game.session.mark(seen.pos)
func note(a:Array)->void:
	marks=marks.filter(func(m):return m.pid!=a[0])
	marks.append({"pid":a[0],"pos":a[1],"age":0.})

func _process(dt:float)->void:
	if !game:return
	flash-=dt
	if !reading.is_empty():
		reading.age+=dt
		if reading.age>KEEP:reading={}
	for m in marks:m.age+=dt
	marks=marks.filter(func(m):return m.age<MARK_LIFE)
	var up:=showing()
	mask.visible=up
	if up:
		mask.material.set_shader_parameter("extent",size)
		mask.material.set_shader_parameter("eye",game.scope.eye*.8)
	queue_redraw()
func ready_to_draw()->bool:
	return game!=null and game.session.stage=="field" and game.menu.screen=="" and !game.bullet.playing and !game.tactical and !game.hud.wheel and !game.hud.score_visible
func showing()->bool:
	if !ready_to_draw():return false
	var p=game.session.me()
	return p!=null and p.alive() and p.glass and game.cam.scoped

func _draw()->void:
	if !ready_to_draw():return
	var p=game.session.me()
	if !p or !p.alive():return
	var k:float=game.cfg.values.hud
	if showing():picture(p,k)
	draw_marks(p,k)

func picture(p,k:float)->void:
	var c:=size*.5
	var px:=Scope.mil(size.x,game.cam.fov)
	var tint:=Color(Look.RED,.95) if flash<0. else Color(1.,.75,.6)
	# A small box to put on the object, and a mil scale beside it.
	for q in [Vector2(1,1),Vector2(-1,1),Vector2(1,-1),Vector2(-1,-1)]:
		var tip:Vector2=c+q*Vector2(11,8)*k
		stroke(tip,tip-Vector2(q.x*5.*k,0),tint);stroke(tip,tip-Vector2(0,q.y*4.*k),tint)
	draw_circle(c,1.4*k,tint,true,-1.,true)
	var pair:=Scope.steps(px,k)
	var n:=2
	while n*pair[0]*px<minf(size.x,size.y)*.27:
		var at:float=n*pair[0]
		if at*px>22.*k:
			var big:=is_zero_approx(fposmod(at+.0001,pair[1])-.0001)
			for s in [-1.,1.]:draw_line(c+Vector2(at*px*s,-(6. if big else 3.)*k),c+Vector2(at*px*s,(6. if big else 3.)*k),Color(.03,.04,.03,.85),1.2*k,true)
		n+=1
	var low:=c+Vector2(0,minf(size.x*.94,size.y)*.25)
	var words:="- - -"
	if !reading.is_empty():words="%d m"%roundi(reading.metres)
	ink(low,words,int(34*k),Color(1.,.42,.32),Look.digits)
	if !reading.is_empty():
		var hold:=Scope.Shots.hold(p.gun,game.session.rules,p.zero,reading.metres,p.build)
		ink(low+Vector2(0,24*k),"ZERO %d    HOLD %s%.1f MIL"%[p.zero,"+" if hold>=0. else "−",absf(hold)],int(16*k),Look.TEXT,Look.small_digits)
	var hint:=low+Vector2(0,48*k)
	ink(hint,"%s  RANGE      %s  MARK"%[game.cfg.key_title("fire").to_upper(),game.cfg.key_title("mark").to_upper()],int(14*k),Color(Look.TEXT,.8),Look.HEAD)
	game.scope.breeze(self,c-Vector2(0,minf(size.x*.94,size.y)*.36),k,true)
	if p.steady or p.brace>.4 or p.breath<1.:
		var at:=c+Vector2(0,minf(size.x*.94,size.y)*.405)
		draw_rect(Rect2(at-Vector2(60*k,0),Vector2(120*k,2)),Color(1,1,1,.2))
		draw_rect(Rect2(at-Vector2(60*k,0),Vector2(120*k*clampf(p.breath,0.,1.),2)),Look.TEXT)
		ink(at-Vector2(0,8*k),"STEADY" if p.steady else "RESTED" if p.brace>.4 else "",int(13*k),Look.TEXT,Look.HEAD)
func stroke(a:Vector2,b:Vector2,c:Color)->void:draw_line(a,b,c,1.6,true)

func ink(pos:Vector2,txt:String,px:int=16,col:Color=Look.TEXT,face:Font=Look.HEAD,_align:int=HORIZONTAL_ALIGNMENT_CENTER)->void:
	var x:=Look.pixel(self,pos-Vector2(face.get_string_size(txt,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x*.5,0.))
	draw_string_outline(face,x+Vector2(0,1),txt,HORIZONTAL_ALIGNMENT_LEFT,-1,px,4,Color(0,0,0,.45*col.a))
	draw_string(face,x+Vector2(1,1),txt,HORIZONTAL_ALIGNMENT_LEFT,-1,px,Color(0,0,0,.75*col.a))
	draw_string(face,x,txt,HORIZONTAL_ALIGNMENT_LEFT,-1,px,col)

func draw_marks(p,k:float)->void:
	var cam:Camera3D=game.cam
	var edge:=minf(size.x,size.y)*.42
	for m in marks:
		if cam.is_position_behind(m.pos):continue
		var at:=cam.unproject_position(m.pos)
		if !Rect2(Vector2.ZERO,size).has_point(at) or cam.scoped and at.distance_to(size*.5)>edge:continue
		var a:=clampf((MARK_LIFE-m.age)*.5,0.,1.)*.95
		var tone:=Color(R.COLORS[p.team] if p.team else Look.ACCENT,a)
		var r:=6.*k
		var ring:=PackedVector2Array([at+Vector2(0,-r),at+Vector2(r,0),at+Vector2(0,r),at+Vector2(-r,0),at+Vector2(0,-r)])
		draw_polyline(ring,Color(0,0,0,.5*a),4.*k,true);draw_polyline(ring,tone,1.8*k,true)
		var who=game.session.players.get(m.pid)
		var words:="%d m"%roundi(p.eye_pos().distance_to(m.pos))
		if who and who!=p:words=who.callsign+"   "+words
		ink(at+Vector2(0,-r-6*k),words,int(14*k),Color(Look.TEXT,a),Look.small_digits)
