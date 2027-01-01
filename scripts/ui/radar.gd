class_name Radar
extends Control
const R=preload("res://resources/rules.gd")
const Look=preload("res://scripts/ui/look.gd")
const GROUND=Color("2f352f")
const WOODS=Color("222a23")
const GROVE=Color("41663a")
const GROVE_SNOW=Color("3a5148")
const PATH=Color("8a836c")
const WATER=Color("3d5b68")
const HUT=Color("d8d5c4")
const BLOOM=Color("a8933a")
const LOOKOUT=Color("c8674c")
const BORDER=Color("f0a35c")
var sheet:ImageTexture
var drawn:=0
var game
var extent:float
var center:Vector2
var angle:float
var pixels:float
var edge:float
var offset:Vector2
var refresh:float=0
var brim:=PackedVector2Array()
func bake(g)->void:
	game=g;mouse_filter=MOUSE_FILTER_IGNORE
	extent=g.field.radius
	brim=outline(g.field)
	var land=g.field
	# A rematch on the same field keeps its map.
	if drawn!=land.get_instance_id():
		var image:Image=await draw_plan(land)
		if !is_instance_valid(land) or land!=g.field:return
		sheet=ImageTexture.create_from_image(image);drawn=land.get_instance_id()
	queue_redraw()

# The line where players stop.
static func outline(f)->PackedVector2Array:
	var line:=PackedVector2Array()
	for i in 241:line.append(f.edge(i*TAU/240.,0.))
	return line

# The field from above. The Maps tab has a finer one, with the woods tinted by how
# close the trees stand and the pools under the falls filled in.
static func plan(f,n:int=448,fine:bool=false)->Image:
	var thick:=closeness(f,n) if fine else null
	var bytes:=PackedByteArray()
	for j in n:bytes.append_array(row(f,n,fine,thick,j))
	return finish(f,n,fine,bytes)

# The same on all processor cores. The loading screen keeps moving meanwhile.
static func draw_plan(f,n:int=448)->Image:
	var rows:=[];rows.resize(n)
	await f.share(n,func(j:int)->void:rows[j]=row(f,n,false,null,j),1.,1.)
	var bytes:=PackedByteArray()
	for line in rows:bytes.append_array(line)
	return finish(f,n,false,bytes)

static func row(f,n:int,fine:bool,thick:Image,j:int)->PackedByteArray:
	var reach:float=f.radius
	var half:=n*.5
	var line:=PackedByteArray();line.resize(n*3)
	# Snow maps are drawn paler, still dark enough for the markers.
	var earth:=Color("66747d") if f.winter else GROUND
	var wood:=GROVE_SNOW if f.winter else GROVE
	for i in n:
		var p:=(Vector2(i,j)/half-Vector2.ONE)*reach
		var h:float=f.floor_at(p.x,p.y)
		var col:=earth.lightened(clampf(.03+h*.012,0,.3))
		if fine:col=col.lerp(wood,smoothstep(.25,1.,thick.get_pixel(i,j).r)*.85)
		col=col.lerp(BLOOM,(.3 if f.winter else .62)*f.blossom(p))
		if f.trail(p.x,p.y)<2:col=PATH
		if h<f.pond_y and f.water_distance(p.x,p.y)<1.0:col=WATER
		if fine:
			var bank:Vector2=f.shore(p.x,p.y)
			if bank.x<1. and h<bank.y:col=WATER
		if absf(fmod(h,2))<.06:col=col.darkened(.09)
		if f.water_distance(p.x,p.y)<0.:col=WATER
		if f.beyond(p.x,p.y)>0.:col=Color("121613")
		line[i*3]=col.r8;line[i*3+1]=col.g8;line[i*3+2]=col.b8
	return line

static func finish(f,n:int,fine:bool,bytes:PackedByteArray)->Image:
	var reach:float=f.radius
	var half:=n*.5
	var k:=n/448.
	var image:=Image.create_from_data(n,n,false,Image.FORMAT_RGB8,bytes)
	for pt in f.cover:
		var xy:=Vector2(pt.x,pt.z)*half/reach+Vector2.ONE*half
		var sz:=maxi(1,int((1+123/reach)*k)) if pt.y<3 else maxi(1,int(k))
		image.fill_rect(Rect2i(Vector2i(xy),Vector2i.ONE*sz),WOODS if pt.y<4 else Color("6d6d64"))
	for i in f.plan.boxes.size():
		var b:Vector4=f.plan.boxes[i]
		var spot:=Vector2(b.x-b.z,b.y-b.w)*half/reach+Vector2.ONE*half
		image.fill_rect(Rect2i(Vector2i(spot),Vector2i(Vector2(b.z,b.w)*2.*half/reach)),HUT if i<FieldPlan.HOUSES.size() else LOOKOUT)
	if fine:
		for i in 2400:
			var at:Vector2=f.edge(i*TAU/2400.,-.6*reach/half)*half/reach+Vector2.ONE*half
			image.fill_rect(Rect2i(Vector2i(at)-Vector2i.ONE,Vector2i.ONE*3),BORDER)
	# Clamp sampling beyond the playable extent to one border color.
	for i in n:
		for pt in [Vector2i(i,0),Vector2i(i,n-1),Vector2i(0,i),Vector2i(n-1,i)]:image.set_pixelv(pt,Color("101411"))
	return image

static func closeness(f,n:int)->Image:
	var side:=64
	var sums:=PackedFloat32Array();sums.resize(side*side)
	for pt in f.cover:
		if pt.y>2:continue
		var at:Vector2=(Vector2(pt.x,pt.z)/f.radius*.5+Vector2.ONE*.5)*side-Vector2.ONE*.5
		for y in range(floori(at.y)-2,floori(at.y)+4):
			for x in range(floori(at.x)-2,floori(at.x)+4):
				if x>=0 and y>=0 and x<side and y<side:sums[y*side+x]+=exp(-at.distance_squared_to(Vector2(x,y))/3.)
	var ranked:=Array(sums).filter(func(v):return v>.01)
	ranked.sort()
	var full:float=ranked[int(ranked.size()*.85)] if ranked else 1.
	for i in sums.size():sums[i]/=full
	var image:=Image.create_from_data(side,side,false,Image.FORMAT_RF,sums.to_byte_array())
	image.resize(n,n,Image.INTERPOLATE_BILINEAR)
	return image

func _process(dt:float)->void:
	refresh-=dt
	if refresh<0:refresh=.041;queue_redraw()

# Points past the edge of the map stop at its border.
func project(pt:Vector2)->Vector2:
	var p:=((pt-offset)*pixels).rotated(angle)
	var reach:=maxf(absf(p.x),absf(p.y))
	return center+(p if reach<=edge-7 else p*(edge-7)/reach)
func holds(pt:Vector2)->bool:return maxf(absf(pt.x-center.x),absf(pt.y-center.y))<edge
func mark(pt:Vector2,tint:Color,tag:String)->void:
	var c:=project(pt)
	for pair in [[8.5,Color(0,0,0,.6)],[7.,tint]]:
		var r:float=pair[0]
		draw_colored_polygon(PackedVector2Array([c+Vector2(0,-r),c+Vector2(r,0),c+Vector2(0,r),c+Vector2(-r,0)]),pair[1])
	if tag:draw_string(Look.BOLD,c+Vector2(-7,4),tag,HORIZONTAL_ALIGNMENT_CENTER,14,11,Look.INK)
func _draw()->void:
	if !is_instance_valid(game) or !sheet:return
	var s=game.session
	var actor=game.watched()
	if !actor or !s.match_state or s.rules.radar==0:return
	var v=game.cfg.values
	var big:bool=game.tactical
	edge=minf(size.y*.4,size.x*.4) if big else v.map_size*v.hud*.5
	center=size*.5+Vector2(0,10) if big else Vector2(30+edge,30+edge)
	pixels=edge/extent*(1.0 if big else maxf(1.0,v.zoom*extent/98))
	angle=actor.facing if v.rotate and !big else 0.0
	offset=Vector2.ZERO if big else Vector2(actor.visual.x,actor.visual.z)
	if big:draw_rect(Rect2(Vector2.ZERO,size),Color(.02,.027,.023,.72))
	var frame:=Rect2(center-Vector2.ONE*edge,Vector2.ONE*edge*2)
	draw_rect(frame,Color(.03,.04,.035,.55 if !big else 1.))
	var poly:=PackedVector2Array()
	var uvs:=PackedVector2Array()
	for corner in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
		var ray:Vector2=corner*edge
		poly.append(center+ray)
		uvs.append((offset+ray.rotated(-angle)/pixels)/(extent*2)+Vector2.ONE*.5)
	draw_colored_polygon(poly,Color(1,1,1,v.opacity if !big else 1),uvs,sheet)
	if big:
		for i in range(1,4):
			for side in [Vector2.RIGHT,Vector2.DOWN]:
				var o:Vector2=center+side*edge*(i-2)*.5
				draw_line(o-side.orthogonal()*edge,o+side.orthogonal()*edge,Color(1,1,1,.07),1)
	var mode:int=s.rules.mode if !s.warm else -1
	if s.warm:
		for item in s.plates:
			if item[1]==0:mark(Vector2(item[0].x,item[0].z),Color("ff9f63"),"T")
	var zone:float=s.match_state.zone if mode==5 else extent
	var old:Vector2
	# The border is a solid line. A shrinking circle is drawn over it in blue.
	for i in brim.size():
		var pt:=center+((brim[i]-offset)*pixels).rotated(angle)
		if i and holds(old) and holds(pt):draw_line(old,pt,BORDER,2.,true)
		old=pt
	if mode==5:for i in 121:
		var pt:=center+(Vector2.from_angle(i*TAU/120)*zone*pixels-offset*pixels).rotated(angle)
		if i and holds(old) and holds(pt):draw_line(old,pt,Color("8bdaea"),2.2,true)
		old=pt
	draw_rect(frame,Color(1,1,1,.2),false,1)
	if mode==1:
		var tint:Color=R.COLORS[s.match_state.owner] if s.match_state.owner>0 else Color("f5d76b")
		mark(s.match_state.hill,tint,"")
		var c:=project(s.match_state.hill)
		if maxf(absf(c.x-center.x),absf(c.y-center.y))+11*pixels<edge:draw_arc(c,11*pixels,0,TAU,40,tint,1.5,true)
	if mode==3:
		for t in [1,2]:
			var base:=project(R.bases(s.rules)[t])
			draw_rect(Rect2(base-Vector2(5,5),Vector2(10,10)),R.COLORS[t],false,1.6)
			var flag:Dictionary=s.match_state.flags[t]
			if flag.by==0 or t!=actor.team:mark(flag.pos,R.COLORS[t],"F")
	if s.rules.radar>=2 and actor.team!=0:
		for p in s.players.values():
			if p!=actor and p.alive() and p.team==actor.team:
				var at:=project(Vector2(p.visual.x,p.visual.z))
				draw_circle(at,5,Color(0,0,0,.55));draw_circle(at,3.6,R.COLORS[p.team])
	var c:=project(Vector2(actor.visual.x,actor.visual.z))
	var a:float=angle-actor.facing
	if !big:
		# The slice of ground in view.
		var wedge:=PackedVector2Array([c])
		for i in 9:wedge.append(c+Vector2.UP.rotated(a+(i-4)*.17)*edge*.62)
		draw_colored_polygon(wedge,Color(1,1,1,.085))
	for pair in [[1.35,Color(0,0,0,.6)],[1.,Look.ACCENT]]:
		var points:=PackedVector2Array()
		for point in [Vector2(0,-9),Vector2(6.4,7),Vector2(0,3.6),Vector2(-6.4,7)]:points.append(c+(point*pair[0]).rotated(a))
		draw_colored_polygon(points,pair[1])
	if big:
		draw_string(Look.BOLD,frame.position+Vector2(0,-16),R.place(s.rules),HORIZONTAL_ALIGNMENT_LEFT,-1,34,Look.TEXT)
		draw_string(Look.HEAD,frame.position+Vector2(edge*2-300,-16),"%d m across"%int(extent*2),HORIZONTAL_ALIGNMENT_RIGHT,300,18,Look.DIM)
	var north:=Vector2.UP.rotated(angle)
	var spot:=center+north*(edge-12)/maxf(absf(north.x),absf(north.y))
	draw_string(Look.BOLD,spot+Vector2(-8,5),"N",HORIZONTAL_ALIGNMENT_CENTER,16,14,Look.TEXT)
